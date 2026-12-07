import { AuthApiError, AuthRetryableFetchError } from "@supabase/supabase-js";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { RequestLinkForm } from "@/components/RequestLinkForm";

const signInWithOtp = vi.fn();

vi.mock("@/lib/supabase", () => ({
  getSupabase: () => ({ auth: { signInWithOtp } }),
}));

async function submit(email: string) {
  const user = userEvent.setup();
  render(<RequestLinkForm />);
  if (email) await user.type(screen.getByLabelText(/your account's email/i), email);
  await user.click(screen.getByRole("button", { name: /email me a sign-in link/i }));
  return user;
}

describe("RequestLinkForm", () => {
  beforeEach(() => {
    signInWithOtp.mockReset();
  });

  it("asks for a valid email before sending anything", async () => {
    await submit("not-an-email");
    expect(screen.getByText(/enter a valid email address/i)).toBeInTheDocument();
    expect(signInWithOtp).not.toHaveBeenCalled();
  });

  it("sends a PKCE link that never creates users, then shows the neutral message", async () => {
    signInWithOtp.mockResolvedValue({ data: {}, error: null });
    await submit("me@example.com");
    expect(signInWithOtp).toHaveBeenCalledWith({
      email: "me@example.com",
      options: {
        shouldCreateUser: false,
        emailRedirectTo: `${window.location.origin}/delete-account/callback`,
      },
    });
    const sent = await screen.findByTestId("link-sent");
    expect(sent).toHaveTextContent(/if an account exists for me@example.com, we sent a sign-in link/i);
  });

  it("shows the same message when no account exists", async () => {
    signInWithOtp.mockResolvedValue({
      data: {},
      error: new AuthApiError("Signups not allowed for otp", 422, "otp_disabled"),
    });
    await submit("nobody@example.com");
    expect(await screen.findByTestId("link-sent")).toHaveTextContent(/if an account exists/i);
    expect(screen.queryByRole("alert")).not.toBeInTheDocument();
  });

  it("shows the same message on a rate limit", async () => {
    signInWithOtp.mockResolvedValue({
      data: {},
      error: new AuthApiError("Email rate limit exceeded", 429, "over_email_send_rate_limit"),
    });
    await submit("me@example.com");
    expect(await screen.findByTestId("link-sent")).toBeInTheDocument();
  });

  it("disables the button while sending", async () => {
    let finish: (v: unknown) => void = () => {};
    signInWithOtp.mockReturnValue(new Promise((r) => (finish = r)));
    await submit("me@example.com");
    expect(screen.getByRole("button", { name: /sending/i })).toBeDisabled();
    finish({ data: {}, error: null });
    expect(await screen.findByTestId("link-sent")).toBeInTheDocument();
  });

  it("lets the user retry after a network error", async () => {
    signInWithOtp
      .mockResolvedValueOnce({ data: {}, error: new AuthRetryableFetchError("Failed to fetch", 0) })
      .mockResolvedValueOnce({ data: {}, error: null });
    const user = await submit("me@example.com");
    expect(await screen.findByRole("alert")).toHaveTextContent(/couldn't reach the server/i);
    await user.click(screen.getByRole("button", { name: /email me a sign-in link/i }));
    expect(await screen.findByTestId("link-sent")).toBeInTheDocument();
    expect(signInWithOtp).toHaveBeenCalledTimes(2);
  });

  it("can start over with another email", async () => {
    signInWithOtp.mockResolvedValue({ data: {}, error: null });
    const user = await submit("me@example.com");
    await user.click(await screen.findByRole("button", { name: /use a different email/i }));
    expect(screen.getByLabelText(/your account's email/i)).toBeInTheDocument();
  });
});

describe("RequestLinkForm without config", () => {
  it("says the page is not configured", () => {
    vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", "");
    render(<RequestLinkForm />);
    expect(screen.getByRole("alert")).toHaveTextContent(/not configured/i);
    vi.unstubAllEnvs();
  });
});
