import {
  AuthApiError,
  AuthPKCECodeVerifierMissingError,
  AuthRetryableFetchError,
  type SupabaseClient,
} from "@supabase/supabase-js";
import { beforeEach, describe, expect, it, vi } from "vitest";
import {
  classifyExchangeError,
  exchangeCode,
  readCallbackParams,
  resetExchangeCache,
} from "@/lib/callback";
import { readSupabaseConfig } from "@/lib/config";
import { deleteAccount, isDeleteConfirmed } from "@/lib/deleteAccount";
import { isPlausibleEmail, requestDeleteLink } from "@/lib/requestLink";

describe("readSupabaseConfig", () => {
  it("reads both values and strips a trailing slash", () => {
    vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", "https://x.supabase.co/");
    expect(readSupabaseConfig()).toEqual({ url: "https://x.supabase.co", anonKey: "test-anon-key" });
    vi.unstubAllEnvs();
  });

  it("returns null when a value is missing", () => {
    vi.stubEnv("NEXT_PUBLIC_SUPABASE_ANON_KEY", "");
    expect(readSupabaseConfig()).toBeNull();
    vi.unstubAllEnvs();
  });
});

describe("isDeleteConfirmed", () => {
  it("accepts exactly DELETE, trimmed, like the app", () => {
    expect(isDeleteConfirmed("DELETE")).toBe(true);
    expect(isDeleteConfirmed("  DELETE ")).toBe(true);
    expect(isDeleteConfirmed("delete")).toBe(false);
    expect(isDeleteConfirmed("DELET")).toBe(false);
    expect(isDeleteConfirmed("")).toBe(false);
  });
});

describe("isPlausibleEmail", () => {
  it("checks the rough shape only", () => {
    expect(isPlausibleEmail("a@b.co")).toBe(true);
    expect(isPlausibleEmail(" a@b.co ")).toBe(true);
    expect(isPlausibleEmail("a@b")).toBe(false);
    expect(isPlausibleEmail("nope")).toBe(false);
  });
});

describe("requestDeleteLink", () => {
  const client = (impl: () => Promise<unknown>) =>
    ({ auth: { signInWithOtp: vi.fn(impl) } }) as unknown as SupabaseClient & {
      auth: { signInWithOtp: ReturnType<typeof vi.fn> };
    };

  it("never creates users and returns to the callback", async () => {
    const c = client(async () => ({ data: {}, error: null }));
    await expect(requestDeleteLink(c, " a@b.co ", "https://s/delete-account/callback")).resolves.toBe("sent");
    expect(c.auth.signInWithOtp).toHaveBeenCalledWith({
      email: "a@b.co",
      options: { shouldCreateUser: false, emailRedirectTo: "https://s/delete-account/callback" },
    });
  });

  it.each([
    ["unknown user", new AuthApiError("Signups not allowed for otp", 422, "otp_disabled")],
    ["rate limit", new AuthApiError("Email rate limit exceeded", 429, "over_email_send_rate_limit")],
    ["bad request", new AuthApiError("Bad", 400, "validation_failed")],
  ])("hides %s behind the neutral answer", async (_label, error) => {
    const c = client(async () => ({ data: {}, error }));
    await expect(requestDeleteLink(c, "a@b.co", "x")).resolves.toBe("sent");
  });

  it("reports a server that can't be reached", async () => {
    const c = client(async () => ({ data: {}, error: new AuthRetryableFetchError("Failed to fetch", 0) }));
    await expect(requestDeleteLink(c, "a@b.co", "x")).resolves.toBe("network_error");
  });

  it("reports a thrown fetch", async () => {
    const c = client(async () => {
      throw new TypeError("Failed to fetch");
    });
    await expect(requestDeleteLink(c, "a@b.co", "x")).resolves.toBe("network_error");
  });
});

describe("readCallbackParams", () => {
  it("reads the PKCE code", () => {
    expect(readCallbackParams("?code=abc", "")).toEqual({ kind: "code", code: "abc" });
  });

  it("reads an expired link from the query", () => {
    expect(
      readCallbackParams("?error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid+or+has+expired", ""),
    ).toEqual({ kind: "error", problem: "expired" });
  });

  it("reads an error from the hash", () => {
    expect(readCallbackParams("", "#error=access_denied&error_code=bad_jwt")).toEqual({
      kind: "error",
      problem: "invalid",
    });
  });

  it("returns none without a code", () => {
    expect(readCallbackParams("", "")).toEqual({ kind: "none" });
  });
});

describe("classifyExchangeError", () => {
  it("maps each failure", () => {
    expect(classifyExchangeError(new AuthPKCECodeVerifierMissingError())).toBe("other_browser");
    expect(classifyExchangeError(new AuthRetryableFetchError("down", 503))).toBe("network");
    expect(classifyExchangeError(new AuthApiError("old", 403, "flow_state_expired"))).toBe("expired");
    expect(classifyExchangeError(new AuthApiError("gone", 404, "flow_state_not_found"))).toBe("invalid");
    expect(classifyExchangeError(new TypeError("Failed to fetch"))).toBe("network");
    expect(classifyExchangeError(new Error("weird"))).toBe("invalid");
  });
});

describe("exchangeCode", () => {
  beforeEach(() => resetExchangeCache());

  it("exchanges a code only once", async () => {
    const exchange = vi.fn(async () => ({
      data: { session: { user: { email: "a@b.co" } }, user: { email: "a@b.co" } },
      error: null,
    }));
    const c = { auth: { exchangeCodeForSession: exchange } } as unknown as SupabaseClient;
    const [a, b] = await Promise.all([exchangeCode(c, "k"), exchangeCode(c, "k")]);
    expect(a).toEqual({ ok: true, email: "a@b.co" });
    expect(b).toBe(a);
    expect(exchange).toHaveBeenCalledTimes(1);
  });

  it("allows a retry after a network failure", async () => {
    const exchange = vi
      .fn()
      .mockResolvedValueOnce({ data: { session: null, user: null }, error: new AuthRetryableFetchError("down", 0) })
      .mockResolvedValueOnce({ data: { session: { user: { email: "a@b.co" } }, user: null }, error: null });
    const c = { auth: { exchangeCodeForSession: exchange } } as unknown as SupabaseClient;
    await expect(exchangeCode(c, "k")).resolves.toEqual({ ok: false, problem: "network" });
    await new Promise((r) => setTimeout(r, 0));
    await expect(exchangeCode(c, "k")).resolves.toEqual({ ok: true, email: "a@b.co" });
  });
});

describe("deleteAccount", () => {
  const input = { supabaseUrl: "https://x.supabase.co", anonKey: "anon", accessToken: "tok" };

  it("calls account-delete exactly like the app", async () => {
    const fetchImpl = vi.fn(async () => new Response(null, { status: 204 }));
    await expect(deleteAccount({ ...input, fetchImpl })).resolves.toEqual({ ok: true });
    expect(fetchImpl).toHaveBeenCalledWith("https://x.supabase.co/functions/v1/account-delete", {
      method: "POST",
      headers: { apikey: "anon", Authorization: "Bearer tok", "Content-Type": "application/json" },
      body: JSON.stringify({ confirm: "DELETE" }),
    });
  });

  it.each([
    [401, "unauthorized"],
    [400, "server"],
    [500, "server"],
  ] as const)("maps %i to %s", async (status, reason) => {
    const fetchImpl = vi.fn(async () => new Response("{}", { status }));
    await expect(deleteAccount({ ...input, fetchImpl })).resolves.toEqual({ ok: false, reason });
  });

  it("maps a thrown fetch to network", async () => {
    const fetchImpl = vi.fn(async () => {
      throw new TypeError("Failed to fetch");
    });
    await expect(deleteAccount({ ...input, fetchImpl })).resolves.toEqual({ ok: false, reason: "network" });
  });
});
