import {
  AuthApiError,
  AuthPKCECodeVerifierMissingError,
  AuthRetryableFetchError,
} from "@supabase/supabase-js";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { StrictMode } from "react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { DeleteCallback } from "@/components/DeleteCallback";
import { resetExchangeCache } from "@/lib/callback";

const auth = {
  exchangeCodeForSession: vi.fn(),
  getSession: vi.fn(),
  getUser: vi.fn(),
  signOut: vi.fn(),
};

vi.mock("@/lib/supabase", () => ({
  getSupabase: () => ({ auth }),
}));

const fetchMock = vi.fn();

const session = { access_token: "access-123", user: { email: "me@example.com" } };

function at(url: string) {
  window.history.replaceState(null, "", url);
}

function exchangeOk() {
  auth.exchangeCodeForSession.mockResolvedValue({
    data: { session, user: session.user },
    error: null,
  });
}

async function renderConfirmed() {
  at("/delete-account/callback?code=good");
  exchangeOk();
  const user = userEvent.setup();
  render(<DeleteCallback />);
  await screen.findByTestId("confirm");
  return user;
}

async function confirmAndDelete(user: ReturnType<typeof userEvent.setup>) {
  await user.type(screen.getByLabelText(/type delete to confirm/i), "DELETE");
  await user.click(screen.getByRole("button", { name: /delete my account/i }));
}

beforeEach(() => {
  resetExchangeCache();
  for (const fn of Object.values(auth)) fn.mockReset();
  auth.getSession.mockResolvedValue({ data: { session }, error: null });
  auth.signOut.mockResolvedValue({ error: null });
  fetchMock.mockReset();
  vi.stubGlobal("fetch", fetchMock);
});

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("DeleteCallback: the link", () => {
  it("exchanges the code once, strips it from the URL and shows the account", async () => {
    at("/delete-account/callback?code=good");
    exchangeOk();
    render(
      <StrictMode>
        <DeleteCallback />
      </StrictMode>,
    );
    expect(screen.getByText(/checking your link/i)).toBeInTheDocument();
    expect(await screen.findByTestId("signed-in-email")).toHaveTextContent("me@example.com");
    expect(auth.exchangeCodeForSession).toHaveBeenCalledTimes(1);
    expect(auth.exchangeCodeForSession).toHaveBeenCalledWith("good");
    expect(window.location.search).toBe("");
    expect(screen.getByTestId("deletion-list")).toHaveTextContent(/habits and check-ins/i);
    expect(screen.getByTestId("deletion-list")).toHaveTextContent(/focus sessions/i);
    expect(screen.getByTestId("deletion-list")).toHaveTextContent(/profile and your login/i);
  });

  it("explains an expired link from the redirect", async () => {
    at("/delete-account/callback?error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid+or+has+expired");
    render(<DeleteCallback />);
    expect(await screen.findByTestId("problem-expired")).toBeInTheDocument();
    expect(screen.getByRole("link", { name: /ask for a new link/i })).toHaveAttribute("href", "/delete-account");
    expect(screen.getByTestId("fallback")).toHaveTextContent("vvsoftware2022@gmail.com");
    expect(auth.exchangeCodeForSession).not.toHaveBeenCalled();
  });

  it("explains a used or invalid code", async () => {
    at("/delete-account/callback?code=used");
    auth.exchangeCodeForSession.mockResolvedValue({
      data: { session: null, user: null },
      error: new AuthApiError("invalid flow state", 404, "flow_state_not_found"),
    });
    render(<DeleteCallback />);
    expect(await screen.findByTestId("problem-invalid")).toHaveTextContent(/already deleted your account/i);
  });

  it("asks to use the same browser when the PKCE verifier is missing", async () => {
    at("/delete-account/callback?code=elsewhere");
    auth.exchangeCodeForSession.mockResolvedValue({
      data: { session: null, user: null },
      error: new AuthPKCECodeVerifierMissingError(),
    });
    render(<DeleteCallback />);
    expect(await screen.findByTestId("problem-other_browser")).toHaveTextContent(/same browser/i);
  });

  it("retries the exchange after a network error", async () => {
    at("/delete-account/callback?code=good");
    auth.exchangeCodeForSession
      .mockResolvedValueOnce({ data: { session: null, user: null }, error: new AuthRetryableFetchError("Failed to fetch", 0) })
      .mockResolvedValueOnce({ data: { session, user: session.user }, error: null });
    const user = userEvent.setup();
    render(<DeleteCallback />);
    await screen.findByTestId("problem-network");
    expect(window.location.search).toBe("?code=good");
    await user.click(screen.getByRole("button", { name: /try again/i }));
    expect(await screen.findByTestId("confirm")).toBeInTheDocument();
    expect(auth.exchangeCodeForSession).toHaveBeenCalledTimes(2);
  });

  it("asks for a link when there is neither a code nor a session", async () => {
    at("/delete-account/callback");
    auth.getSession.mockResolvedValue({ data: { session: null }, error: null });
    render(<DeleteCallback />);
    expect(await screen.findByTestId("problem-no_link")).toBeInTheDocument();
  });

  it("keeps the session after a reload", async () => {
    at("/delete-account/callback");
    render(<DeleteCallback />);
    expect(await screen.findByTestId("signed-in-email")).toHaveTextContent("me@example.com");
    expect(auth.exchangeCodeForSession).not.toHaveBeenCalled();
  });
});

describe("DeleteCallback: the DELETE gate", () => {
  it("keeps the button disabled until DELETE is typed exactly", async () => {
    const user = await renderConfirmed();
    const button = screen.getByRole("button", { name: /delete my account/i });
    const field = screen.getByLabelText(/type delete to confirm/i);
    expect(button).toBeDisabled();
    await user.type(field, "delete");
    expect(button).toBeDisabled();
    await user.clear(field);
    await user.type(field, "DELET");
    expect(button).toBeDisabled();
    await user.type(field, "E");
    expect(button).toBeEnabled();
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("does not delete when Enter is pressed before DELETE is typed", async () => {
    const user = await renderConfirmed();
    await user.type(screen.getByLabelText(/type delete to confirm/i), "DEL{Enter}");
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("cancel signs out and deletes nothing", async () => {
    const user = await renderConfirmed();
    await user.click(screen.getByRole("button", { name: /cancel/i }));
    expect(await screen.findByTestId("cancelled")).toBeInTheDocument();
    expect(auth.signOut).toHaveBeenCalledWith({ scope: "local" });
    expect(fetchMock).not.toHaveBeenCalled();
  });
});

describe("DeleteCallback: the delete call", () => {
  it("calls account-delete with the session token, signs out and shows done", async () => {
    fetchMock.mockResolvedValue(new Response(null, { status: 204 }));
    const user = await renderConfirmed();
    await confirmAndDelete(user);
    expect(await screen.findByTestId("done")).toHaveTextContent(/your account is deleted/i);
    expect(fetchMock).toHaveBeenCalledTimes(1);
    expect(fetchMock).toHaveBeenCalledWith("https://example.supabase.co/functions/v1/account-delete", {
      method: "POST",
      headers: {
        apikey: "test-anon-key",
        Authorization: "Bearer access-123",
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ confirm: "DELETE" }),
    });
    expect(auth.signOut).toHaveBeenCalledWith({ scope: "local" });
  });

  it("shows a retryable message on a network error", async () => {
    fetchMock.mockRejectedValueOnce(new TypeError("Failed to fetch"));
    fetchMock.mockResolvedValueOnce(new Response(null, { status: 204 }));
    const user = await renderConfirmed();
    await confirmAndDelete(user);
    expect(await screen.findByRole("alert")).toHaveTextContent(/couldn't reach the server/i);
    expect(screen.getByTestId("confirm")).toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: /delete my account/i }));
    expect(await screen.findByTestId("done")).toBeInTheDocument();
  });

  it("shows the app's message on a server error", async () => {
    fetchMock.mockResolvedValue(new Response("{}", { status: 500 }));
    const user = await renderConfirmed();
    await confirmAndDelete(user);
    expect(await screen.findByRole("alert")).toHaveTextContent(/couldn't delete your account/i);
    expect(auth.signOut).not.toHaveBeenCalled();
  });

  it("says the account is already deleted when the user no longer exists", async () => {
    fetchMock.mockResolvedValue(new Response("{}", { status: 401 }));
    auth.getUser.mockResolvedValue({
      data: { user: null },
      error: new AuthApiError("User from sub claim in JWT does not exist", 403, "user_not_found"),
    });
    const user = await renderConfirmed();
    await confirmAndDelete(user);
    expect(await screen.findByTestId("problem-already_deleted")).toBeInTheDocument();
    expect(auth.signOut).toHaveBeenCalledWith({ scope: "local" });
  });

  it("says the sign-in expired on another 401", async () => {
    fetchMock.mockResolvedValue(new Response("{}", { status: 401 }));
    auth.getUser.mockResolvedValue({
      data: { user: null },
      error: new AuthApiError("invalid JWT", 401, "bad_jwt"),
    });
    const user = await renderConfirmed();
    await confirmAndDelete(user);
    expect(await screen.findByTestId("problem-session_expired")).toHaveTextContent(/nothing was deleted/i);
  });

  it("says the sign-in expired when the session is gone before deleting", async () => {
    const user = await renderConfirmed();
    auth.getSession.mockResolvedValue({ data: { session: null }, error: null });
    await confirmAndDelete(user);
    expect(await screen.findByTestId("problem-session_expired")).toBeInTheDocument();
    expect(fetchMock).not.toHaveBeenCalled();
  });
});
