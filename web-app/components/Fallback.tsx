import { SUPPORT_EMAIL, SUPPORT_MAILTO } from "@/lib/config";

/** The no-link route: the same promise as privacy policy section 10. */
export function Fallback() {
  return (
    <p className="fallback" data-testid="fallback">
      Didn&apos;t get the link? This can happen if you signed in with Apple and
      chose &ldquo;Hide My Email&rdquo;. Email{" "}
      <a href={SUPPORT_MAILTO}>{SUPPORT_EMAIL}</a> from your account&apos;s
      email address and ask us to delete your account. We&apos;ll do it within
      30 days.
    </p>
  );
}
