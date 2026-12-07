import {
  isAuthApiError,
  isAuthRetryableFetchError,
  type AuthError,
  type SupabaseClient,
} from "@supabase/supabase-js";

/** Why the sign-in link could not be used. */
export type LinkProblem =
  | "expired" // the link is too old
  | "invalid" // used already, tampered with, or the account is gone
  | "other_browser" // PKCE: opened in a browser that did not ask for it
  | "network"; // could not reach the server; retrying may work

export type CallbackParams =
  | { kind: "code"; code: string }
  | { kind: "error"; problem: LinkProblem }
  | { kind: "none" };

/**
 * Reads what Supabase put on the redirect: `?code=` on success, or
 * `error` / `error_code` (query for PKCE, sometimes the hash) on failure.
 */
export function readCallbackParams(search: string, hash: string): CallbackParams {
  const query = new URLSearchParams(search);
  const fragment = new URLSearchParams(hash.replace(/^#/, ""));
  const errorCode = query.get("error_code") ?? fragment.get("error_code");
  const error = query.get("error") ?? fragment.get("error");
  if (errorCode || error) {
    const text = `${errorCode ?? ""} ${query.get("error_description") ?? fragment.get("error_description") ?? ""}`;
    return { kind: "error", problem: /expired/i.test(text) ? "expired" : "invalid" };
  }
  const code = query.get("code");
  if (code) return { kind: "code", code };
  return { kind: "none" };
}

/** Maps an exchangeCodeForSession error to what we tell the user. */
export function classifyExchangeError(error: AuthError | Error): LinkProblem {
  if (error.name === "AuthPKCECodeVerifierMissingError") return "other_browser";
  if (isAuthRetryableFetchError(error)) return "network";
  if (isAuthApiError(error)) {
    if (error.code === "flow_state_expired" || error.code === "otp_expired") return "expired";
    return "invalid";
  }
  // A fetch that threw before reaching Supabase.
  if (error instanceof TypeError) return "network";
  return "invalid";
}

export type ExchangeResult =
  | { ok: true; email: string }
  | { ok: false; problem: LinkProblem };

// One exchange per code, even if React mounts the page twice (StrictMode) or
// the effect re-runs: a code can only be exchanged once.
const inflight = new Map<string, Promise<ExchangeResult>>();

export function exchangeCode(supabase: SupabaseClient, code: string): Promise<ExchangeResult> {
  const existing = inflight.get(code);
  if (existing) return existing;
  const run = (async (): Promise<ExchangeResult> => {
    try {
      const { data, error } = await supabase.auth.exchangeCodeForSession(code);
      if (error) return { ok: false, problem: classifyExchangeError(error) };
      const email = data.session?.user?.email ?? data.user?.email;
      if (!email) return { ok: false, problem: "invalid" };
      return { ok: true, email };
    } catch (e) {
      return { ok: false, problem: classifyExchangeError(e as Error) };
    }
  })();
  inflight.set(code, run);
  // A network failure may be retried with the same code.
  void run.then((r) => {
    if (!r.ok && r.problem === "network") inflight.delete(code);
  });
  return run;
}

/** Test hook: forget remembered exchanges. */
export function resetExchangeCache() {
  inflight.clear();
}
