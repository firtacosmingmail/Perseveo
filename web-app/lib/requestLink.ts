import { isAuthRetryableFetchError, type SupabaseClient } from "@supabase/supabase-js";

export type RequestLinkResult = "sent" | "network_error";

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export const isPlausibleEmail = (email: string) => EMAIL_RE.test(email.trim());

/**
 * Asks Supabase to email a sign-in link. Never creates an account
 * (shouldCreateUser: false).
 *
 * Every answer from the server maps to "sent", including "no such user",
 * "signups not allowed" and rate limits: those only happen for some emails,
 * so showing them would tell a stranger which addresses have an account.
 * Only a failure to reach the server at all (which says nothing about the
 * email) is reported, so the user can retry.
 */
export async function requestDeleteLink(
  supabase: SupabaseClient,
  email: string,
  redirectTo: string,
): Promise<RequestLinkResult> {
  try {
    const { error } = await supabase.auth.signInWithOtp({
      email: email.trim(),
      options: { shouldCreateUser: false, emailRedirectTo: redirectTo },
    });
    if (error && isAuthRetryableFetchError(error)) return "network_error";
    return "sent";
  } catch {
    return "network_error";
  }
}
