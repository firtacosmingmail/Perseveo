import type { Metadata } from "next";
import Link from "next/link";
import { DeletionList } from "@/components/DeletionList";
import { Fallback } from "@/components/Fallback";
import { RequestLinkForm } from "@/components/RequestLinkForm";
import { pageMetadata } from "@/lib/site";

export const metadata: Metadata = pageMetadata({
  title: "Delete your account",
  description:
    "Delete your Perseveo account and all its data: sign in with a link sent to your email, then confirm.",
  path: "/delete-account",
});

export default function DeleteAccountPage() {
  return (
    <div className="shell">
      <main id="main" className="card wide danger-card">
        <div className="mascot" aria-hidden="true">🦉</div>
        <h1>Delete your account</h1>
        <p>
          This deletes your Perseveo account and <strong>all its data</strong>,
          exactly like <strong>Profile → Delete account</strong> in the app:
        </p>
        <DeletionList />
        <p>
          First, confirm it&apos;s you: enter your account&apos;s email and
          we&apos;ll send you a sign-in link. Nothing is deleted until you
          confirm on the next page.
        </p>
        <RequestLinkForm />
        <Fallback />
        <div className="brand">
          <Link href="/">Perseveo</Link> · <Link href="/privacy#delete-account">Privacy policy</Link> ·{" "}
          <Link href="/terms">Terms of Service</Link>
        </div>
      </main>
    </div>
  );
}
