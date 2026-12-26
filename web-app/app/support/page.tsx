import type { Metadata } from "next";
import Link from "next/link";
import { StoreBadges } from "@/components/StoreCta";
import { PRICES } from "@/lib/landing";
import { pageMetadata, SUPPORT_EMAIL } from "@/lib/site";

const TITLE = "Support";
const DESCRIPTION =
  "Get help with Perseveo: contact us, signing in, reminders, Perseveo Plus and your subscription, exporting your plan and deleting your account.";

export const metadata: Metadata = pageMetadata({
  title: TITLE,
  socialTitle: "Perseveo support",
  description: DESCRIPTION,
  path: "/support",
});

const MAIL = `mailto:${SUPPORT_EMAIL}?subject=Perseveo%20support`;

export default function SupportPage() {
  return (
    <div className="shell doc-page">
      <main id="main" className="card doc">
        <div className="mascot" aria-hidden="true">🦉</div>
        <h1>Perseveo support</h1>
        <p className="updated">Questions, problems or ideas: we&apos;re happy to help.</p>

        <h2 id="contact">Contact us</h2>
        <p>
          Email <a href={MAIL}>{SUPPORT_EMAIL}</a>. We usually reply{" "}
          <strong>within a few days</strong>. If something doesn&apos;t work,
          tell us your phone model, what you did and what you saw; a screenshot
          helps.
        </p>
        <div className="actions">
          <a className="pill" href={MAIL}>Email support</a>
        </div>

        <h2 id="get-the-app">Get the app</h2>
        <p>
          Perseveo is on iPhone, iPad and Android, with a free plan and{" "}
          <Link href="/#plans">Perseveo Plus</Link>. Install it from your
          phone&apos;s store:
        </p>
        <div className="support-stores" data-analytics-placement="support">
          <StoreBadges />
        </div>

        <h2 id="faq">Frequently asked questions</h2>

        <h3 id="sign-in">How do I sign in?</h3>
        <p>
          On the login screen, sign in with <strong>email and password</strong>,{" "}
          <strong>Google</strong> or <strong>Apple</strong>. With email, confirm
          your address from the email we send before your first sign-in. Use
          the same method on every device and your plan syncs between them.
        </p>

        <h3 id="reminders">How do reminders work, and why is one late?</h3>
        <p>
          Perseveo reminds you <strong>15 minutes before</strong> each time
          block and again <strong>when it starts</strong>, with a{" "}
          <strong>Start focus</strong> button that opens the timer. Reminders
          are scheduled on your phone, so they work offline.
        </p>
        <p>
          On Android, reminders arrive on time only if Perseveo may use exact
          alarms. If they come late, allow Perseveo under{" "}
          <strong>Alarms &amp; reminders</strong> in Android Settings (Apps →
          Perseveo, or Apps → Special app access, depending on your phone). Also check that notifications are on for Perseveo and
          that battery saving isn&apos;t restricting the app. You can switch each
          kind of reminder on or off in the app&apos;s Settings.
        </p>

        <h3 id="plus">What does Perseveo Plus include?</h3>
        <p>
          The <strong>Free</strong> plan gives you one project and the whole
          loop: guided setup, reminders, the focus timer, the week view and
          habits, with a few small ads (never on the focus timer).{" "}
          <strong>Perseveo Plus</strong> adds <strong>unlimited
          projects</strong>, <strong>no ads</strong>, <strong>all home-screen
          widgets</strong> and the new <strong>Pomodoro widget</strong>.
        </p>
        <p>
          Plus is a subscription: from <strong>${PRICES.monthly.usd} / €
          {PRICES.monthly.eur} a month</strong> or{" "}
          <strong>${PRICES.yearly.usd} / €{PRICES.yearly.eur} a year</strong>.
          Prices may vary by country or region; the store shows your price
          before you subscribe. In the app, open{" "}
          <strong>Settings → Perseveo Plus</strong>.
        </p>

        <h3 id="trial">How does the free trial work?</h3>
        <p>
          Both Plus plans, monthly and yearly, start with a{" "}
          <strong>2-week free trial</strong> (if your App Store or Google Play
          account hasn&apos;t had one before). You won&apos;t be charged
          during the trial. Unless you cancel at least{" "}
          <strong>24 hours before the trial ends</strong>, it turns into the
          paid plan you chose and renews automatically. You can cancel any time
          in the App Store or Google Play.
        </p>

        <h3 id="manage-subscription">How do I cancel or manage my subscription?</h3>
        <p>
          Subscriptions are billed and managed by the store you bought from,
          so cancel or switch plans there:
        </p>
        <ul>
          <li>
            <strong>iPhone or iPad:</strong> Settings → your name →{" "}
            <strong>Subscriptions</strong> → Perseveo.
          </li>
          <li>
            <strong>Android:</strong> Play Store → profile picture →{" "}
            <strong>Payments &amp; subscriptions → Subscriptions</strong> →
            Perseveo.
          </li>
        </ul>
        <p>
          In the app, <strong>Settings → Perseveo Plus → Manage
          subscription</strong> takes you to the same page. After you cancel,
          Plus stays on until the end of the period you paid for. Refunds are
          handled by Apple or Google under their refund policies.{" "}
          <strong>Deleting your Perseveo account doesn&apos;t cancel the
          subscription</strong>: cancel it in the store too.
        </p>

        <h3 id="restore">I have a new phone. How do I get Plus back?</h3>
        <p>
          Install Perseveo, sign in with the same Perseveo account, and use the
          same Apple ID or Google account you subscribed with. Plus is linked
          to your account, so it usually turns on by itself. If it doesn&apos;t,
          open <strong>Settings → Perseveo Plus → Restore purchases</strong>.
          You never pay twice.
        </p>

        <h3 id="plus-ends">What happens to my projects if Plus ends?</h3>
        <p>
          Nothing is deleted or hidden. All your projects stay, and you can
          still open and edit them. On the Free plan you just can&apos;t add a
          new project beyond one, ads come back, and the home-screen widgets
          show a locked preview. Subscribe again any time and everything is
          unlocked.
        </p>

        <h3 id="export">How do I export my plan?</h3>
        <p>
          Open <strong>Profile → Settings → Your data → Export my plan</strong>.
          The app builds a JSON file and a readable Markdown file on your device
          and opens the share sheet, so you choose where they go. Nothing is
          sent to us.
        </p>

        <h3 id="delete">How do I delete my account?</h3>
        <ul>
          <li>
            <strong>In the app:</strong> Profile → Danger zone →{" "}
            <strong>Delete account</strong> (you need to be online).
          </li>
          <li>
            <strong>On the web:</strong>{" "}
            <Link href="/delete-account">perseveo.csmf.ro/delete-account</Link>.
            Enter your account&apos;s email, open the sign-in link we send you,
            and type DELETE to confirm.
          </li>
        </ul>
        <p>
          Either way, your account and all its data are permanently deleted
          from our servers. If you have Perseveo Plus, also cancel the
          subscription in the App Store or Google Play (see above); deleting
          the account doesn&apos;t stop the store from billing you.
        </p>

        <h3 id="hide-my-email">I use Apple&apos;s “Hide My Email”</h3>
        <p>
          If you signed in with Apple and chose Hide My Email, your account uses
          a private relay address, and the web page&apos;s sign-in link may not
          reach you. Delete your account in the app instead, or email{" "}
          <a href={`mailto:${SUPPORT_EMAIL}?subject=Perseveo%20account%20deletion`}>
            {SUPPORT_EMAIL}
          </a>{" "}
          and we&apos;ll delete it for you.
        </p>

        <h3 id="data">Which of my data is synced?</h3>
        <p>
          Your account (email and display name) and your plan: projects, goals,
          tasks, time blocks, focus sessions, habits and check-ins, so they
          survive a reinstall or a new phone. Reminders and widgets stay on your
          device. The full list is in the{" "}
          <Link href="/privacy">privacy policy</Link>. The rules for using the
          app are in the <Link href="/terms">Terms of Service</Link>.
        </p>

        <div className="brand">
          <Link href="/">Perseveo</Link>
        </div>
      </main>
    </div>
  );
}
