import type { Metadata } from "next";
import Link from "next/link";
import { pageMetadata, SUPPORT_EMAIL, TERMS_EFFECTIVE_DATE } from "@/lib/site";

export const metadata: Metadata = pageMetadata({
  title: "Terms of Service",
  socialTitle: "Perseveo Terms of Service",
  description:
    "The terms for using Perseveo, the goal, focus and habit app by VV Software: accounts, plans and subscriptions, ads, your data and your rights.",
  path: "/terms",
});

const MAIL = `mailto:${SUPPORT_EMAIL}`;

/*
  A template written for Perseveo, not legal advice: have it reviewed.
  Keep it consistent with app/privacy/page.tsx (age, data, deletion).
*/
export default function TermsPage() {
  return (
    <div className="shell doc-page">
      <main className="card doc">
        <div className="mascot" aria-hidden="true">🦉</div>
        <h1>Terms of Service</h1>
        <p className="updated">Perseveo · effective {TERMS_EFFECTIVE_DATE}</p>

        <p>
          These terms are the agreement between you and{" "}
          <strong>VV Software</strong>, Romania (“we”, “us”), for using
          Perseveo (“the app”) on iOS, Android and the web, and this website.
          We kept them short and plain. How we handle your data is explained
          in the <Link href="/privacy">privacy policy</Link>. Questions:{" "}
          <a href={MAIL}>{SUPPORT_EMAIL}</a>.
        </p>

        <h2 id="acceptance">1. Accepting these terms, and who can use Perseveo</h2>
        <p>
          By creating an account or using the app you accept these terms. If
          you don&apos;t agree, please don&apos;t use the app.
        </p>
        <p>
          You must be at least <strong>13 years old</strong>, or older if your
          country sets a higher minimum age for agreeing to online services and
          the processing of your data (the “digital consent” age, up to 16 in
          some EU countries). If you are under 18, or under the age of majority
          where you live, make sure a parent or guardian agrees to these terms
          with you. Perseveo is not directed at children below these ages (see
          the privacy policy&apos;s section on children).
        </p>

        <h2 id="service">2. The service, and changes to it</h2>
        <p>
          Perseveo helps you finish a goal: you plan it, book time blocks for
          it, get reminders on your device, focus with a timer and keep the
          habits that serve it. Your plan is saved on your device and, while
          you are signed in and online, synced to your account so it is
          available on your other devices.
        </p>
        <p>
          The app has a <strong>Free</strong> plan and a paid subscription,{" "}
          <strong>Perseveo Plus</strong> (section 6). We improve it over time, so
          features may be added, changed or removed. We try to keep the app
          available and your data safe, but we can&apos;t promise it will
          always be available, uninterrupted or free of errors (for example
          during maintenance or an outage of a provider we rely on). If we
          remove something that matters to you, you can always export your
          plan or delete your account.
        </p>

        <h2 id="accounts">3. Your account</h2>
        <p>
          You need an account to use Perseveo. You can sign up with{" "}
          <strong>email and password</strong>, <strong>Sign in with
          Google</strong> or <strong>Sign in with Apple</strong>. Please:
        </p>
        <ul>
          <li>give us a real email address you can access, and keep it up to date;</li>
          <li>
            keep your password (and your Google or Apple account) secure, and
            don&apos;t share your account with anyone;
          </li>
          <li>
            tell us at <a href={MAIL}>{SUPPORT_EMAIL}</a> if you think someone
            else has used your account.
          </li>
        </ul>
        <p>
          You are responsible for what happens in your account, unless it
          happened because of something we did wrong. One account is for one
          person.
        </p>

        <h2 id="acceptable-use">4. Acceptable use</h2>
        <p>When you use Perseveo, don&apos;t:</p>
        <ul>
          <li>break the law or use the app to harm others;</li>
          <li>
            try to access other people&apos;s accounts or data, or parts of
            our systems you are not meant to reach;
          </li>
          <li>
            attack, overload, probe or disrupt the app or our backend (for
            example with automated requests, scraping or malicious code);
          </li>
          <li>
            copy, resell, reverse engineer or decompile the app, except where
            the law allows it even though these terms say otherwise;
          </li>
          <li>
            interfere with the ads, or click on them in a fake or automated
            way;
          </li>
          <li>store content in the app that is illegal.</li>
        </ul>

        <h2 id="your-content">5. Your content and your data</h2>
        <p>
          Your goals, plans, tasks, time blocks, focus sessions, habits, notes
          and answers are <strong>yours</strong>. You give us only the
          permission we need to store, sync, back up and show them to you, so
          that we can run the app for you. We don&apos;t sell your data and we
          don&apos;t share your plan with advertisers. Details are in the{" "}
          <Link href="/privacy">privacy policy</Link>.
        </p>
        <p>
          You can take your data with you at any time with{" "}
          <strong>Export my plan</strong> (Profile → Settings → Your data),
          which builds a JSON file and a readable Markdown file on your device.
          Keep your own copy of anything important: we back up our backend,
          but we can&apos;t guarantee that data can never be lost.
        </p>

        <h2 id="subscriptions">6. Plans, ads and subscriptions</h2>
        <h3 id="plans">The Free plan and Perseveo Plus</h3>
        <p>
          The <strong>Free</strong> plan includes one active project and the
          app&apos;s core features (guided setup, reminders, the focus timer,
          the week view and habits). On iOS and Android it shows a few small
          banner ads from <strong>Google AdMob</strong>, never on the focus
          timer; the web version has no ads. Where the law requires it, you
          choose how ads may use your data before any ad is shown. Ads come
          from Google and its partners; we don&apos;t control or endorse what
          an ad offers.
        </p>
        <p>
          <strong>Perseveo Plus</strong> is an auto-renewing subscription,
          monthly or yearly, sold in the iOS and Android apps. It adds
          unlimited projects, no ads, all home-screen widgets and the Pomodoro
          widget. The app and the store show the price in your currency and
          what you get before you buy; prices vary by country or region.
        </p>
        <h3 id="billing">Billing, renewal and the free trial</h3>
        <ul>
          <li>
            Plus is sold and billed by the <strong>App Store</strong> or{" "}
            <strong>Google Play</strong>, under their terms. Payment is
            charged to your Apple ID or Google account when you confirm the
            purchase, or when a free trial ends. We never see your payment
            card details.
          </li>
          <li>
            <strong>Auto-renewal:</strong> the subscription renews
            automatically for the same period (a month or a year) at the then
            current price, unless you cancel at least 24 hours before the end
            of the current period. The store charges the renewal within the 24
            hours before the period ends.
          </li>
          <li>
            <strong>Free trial:</strong> both Plus plans may start with a
            2-week free trial, where your store account is eligible (usually
            once). The trial converts into the paid plan you chose unless you
            cancel at least <strong>24 hours before the trial ends</strong>.
            If you buy a subscription during a trial, any unused part of the
            trial ends.
          </li>
          <li>
            <strong>Cancelling and managing:</strong> you can cancel or change
            your plan any time in your store account (iOS: Settings → your name
            → Subscriptions; Android: Play Store → Payments &amp; subscriptions
            → Subscriptions). After you cancel, Plus stays active until the end
            of the period you paid for. Deleting your Perseveo account or the
            app does <strong>not</strong> cancel a subscription.
          </li>
          <li>
            <strong>Refunds:</strong> refunds are handled by Apple or Google
            under their refund policies; we can&apos;t issue them ourselves.
            Your legal rights as a consumer (see section 14) are not affected.
          </li>
          <li>
            <strong>Price changes:</strong> we may change the price of Plus.
            A new price applies from your next renewal, never to a period you
            have already paid for. Apple or Google tell you in advance, and
            where their rules or the law require it, ask you to agree; if you
            don&apos;t want to pay the new price, you can cancel before it
            applies.
          </li>
        </ul>
        <h3 id="plus-ends">When Plus ends</h3>
        <p>
          If your subscription ends, you go back to the Free plan. Nothing is
          deleted or hidden: you keep all your projects and can still view
          and edit them, but you can&apos;t add a new project beyond one, ads
          return, and the home-screen widgets show a locked preview. Restore
          a subscription on a new device with <strong>Restore
          purchases</strong> in the app.
        </p>

        <h2 id="apple">7. Additional terms for the iOS app (Apple)</h2>
        <p>
          If you downloaded Perseveo from Apple&apos;s App Store, these terms
          also apply:
        </p>
        <ul>
          <li>
            These terms are between you and VV Software only, not with Apple
            Inc. (“Apple”). VV Software, not Apple, is solely responsible for
            the app and its content.
          </li>
          <li>
            Your licence to use the app is limited to using it on Apple-branded
            devices that you own or control, as allowed by the Usage Rules in
            Apple&apos;s Media Services Terms and Conditions (the app may also
            be used by other accounts linked to you through Family Sharing or
            volume purchasing, where available).
          </li>
          <li>
            Apple has no obligation to provide any maintenance or support for
            the app. Support is provided by us: <a href={MAIL}>{SUPPORT_EMAIL}</a>.
          </li>
          <li>
            If the app fails to conform to any applicable warranty, you may
            notify Apple, and Apple will refund the purchase price (if any) for
            the app. To the maximum extent permitted by law, Apple has no other
            warranty obligation with respect to the app. Any other claims,
            losses, liabilities, damages, costs or expenses caused by a failure
            to conform to a warranty are our responsibility, to the extent
            these terms and the law make anyone responsible.
          </li>
          <li>
            We, not Apple, are responsible for addressing any claims by you or
            a third party relating to the app or your possession or use of it,
            including (a) product liability claims, (b) any claim that the app
            fails to conform to any applicable legal or regulatory requirement,
            and (c) claims arising under consumer protection, privacy or
            similar laws.
          </li>
          <li>
            If a third party claims that the app or your possession and use of
            it infringes their intellectual property rights, we, not Apple, are
            solely responsible for the investigation, defence, settlement and
            discharge of that claim.
          </li>
          <li>
            You confirm that you are not located in a country subject to a
            U.S. Government embargo or designated by the U.S. Government as a
            “terrorist supporting” country, and that you are not on any U.S.
            Government list of prohibited or restricted parties.
          </li>
          <li>
            Questions, complaints or claims about the app go to VV Software,
            Romania, at <a href={MAIL}>{SUPPORT_EMAIL}</a>.
          </li>
          <li>
            You must also follow any third-party terms that apply when you use
            the app (for example your mobile carrier&apos;s terms).
          </li>
          <li>
            Apple and Apple&apos;s subsidiaries are third-party beneficiaries
            of these terms. Once you accept them, Apple has the right (and is
            deemed to have accepted the right) to enforce these terms against
            you as a third-party beneficiary.
          </li>
        </ul>

        <h2 id="ip">8. The app is ours: your licence to use it</h2>
        <p>
          The app, its design, text, graphics, logo, the name “Perseveo” and
          its code belong to VV Software or its licensors. We give you a
          personal, non-exclusive, non-transferable, revocable licence to
          install and use the app for your own, non-commercial use, under
          these terms (and, for the iOS app, Apple&apos;s rules in section 7).
          Open-source parts of the app are licensed under their own licences.
          Anything not expressly given to you here stays with us.
        </p>
        <p>
          If you send us ideas or feedback, we may use them to improve
          Perseveo, without owing you anything for it.
        </p>

        <h2 id="third-parties">9. Third-party services</h2>
        <p>
          Perseveo relies on other companies&apos; services, which have their
          own terms and privacy policies:
        </p>
        <ul>
          <li>
            <strong>Supabase</strong> hosts our backend (your account,
            sign-in and synced data);
          </li>
          <li>
            <strong>Google</strong> provides Sign in with Google, Google Play
            and the <strong>Google AdMob</strong> ads and consent form;
          </li>
          <li>
            <strong>Apple</strong> provides Sign in with Apple and the App
            Store;
          </li>
          <li>
            <strong>RevenueCat</strong> checks the status of your Perseveo
            Plus purchase for us (it doesn&apos;t handle payment).
          </li>
        </ul>
        <p>
          When you use Google or Apple sign-in, or download the app from a
          store, their terms apply to that part too. We are not responsible
          for those services, but we choose them carefully.
        </p>

        <h2 id="no-advice">10. No medical or professional advice</h2>
        <p>
          Perseveo is a planning, habit and focus tool. It does not give
          medical, psychological, therapeutic, financial or other professional
          advice, and it is not a substitute for it. Suggestions in the app
          (for example shorter sessions or first steps) are general ideas you
          are free to ignore. If you are dealing with a health or mental
          health concern, please talk to a qualified professional.
        </p>

        <h2 id="liability">11. Disclaimers and limitation of liability</h2>
        <p>
          We build Perseveo with care, but we provide it <strong>“as
          is”</strong> and “as available”. To the extent the law allows, we
          don&apos;t give promises about the app beyond those in these terms;
          for example, we can&apos;t promise that a reminder will always
          arrive on time (that also depends on your device&apos;s settings) or
          that the app will help you reach a particular goal.
        </p>
        <p>
          To the extent the law allows, we are not liable for indirect or
          unforeseeable losses, or for loss of profit or business. Our total
          liability to you for any claim about the app is limited to the
          higher of the amount you paid for Perseveo Plus in the 12 months
          before the claim (if any) and EUR 50.
        </p>
        <p>
          <strong>Nothing in these terms limits or excludes</strong> our
          liability for death or personal injury caused by our negligence, for
          fraud, for damage we cause intentionally or through gross
          negligence, or any other liability that cannot be limited or
          excluded by law. If you are a consumer, nothing in these terms
          affects your statutory rights, including the legal guarantee of
          conformity for digital content and services under EU and Romanian
          law.
        </p>

        <h2 id="ending">12. Ending the service, suspension and deleting your account</h2>
        <p>
          <strong>You</strong> can stop using Perseveo and delete your account
          at any time:
        </p>
        <ul>
          <li>
            <strong>in the app:</strong> Profile → Danger zone →{" "}
            <strong>Delete account</strong>; or
          </li>
          <li>
            <strong>on the web:</strong>{" "}
            <Link href="/delete-account">perseveo.csmf.ro/delete-account</Link>.
          </li>
        </ul>
        <p>
          Deleting your account permanently deletes your account and synced
          data from our backend, as described in the{" "}
          <Link href="/privacy#delete-account">privacy policy</Link>. Export
          your plan first if you want to keep it. If you have Perseveo Plus,
          cancel it in the App Store or Google Play as well (section 6).
        </p>
        <p>
          <strong>We</strong> may suspend or close an account that seriously
          or repeatedly breaks these terms, or when the law requires it. Unless
          the law or security reasons prevent it, we will tell you first and
          explain why, and you can reply to us. We may also stop offering
          Perseveo altogether; if we do, we will give you reasonable notice
          (at least 30 days where possible) so you can export your plan, and
          we will then delete the accounts and data as the privacy policy
          describes.
        </p>
        <p>
          Sections that by their nature should continue after the end (for
          example 8, 11, 13 and 14) continue to apply.
        </p>

        <h2 id="changes">13. Changes to these terms</h2>
        <p>
          We may update these terms, for example when the app or the law
          changes. We will publish the new version on this page with a new
          effective date. For significant changes we will also tell you in the
          app or by email before they apply. If you keep using Perseveo after
          a change takes effect, the new terms apply; if you don&apos;t accept
          them, you can delete your account at any time.
        </p>

        <h2 id="law">14. Governing law and disputes</h2>
        <p>
          These terms are governed by the laws of <strong>Romania</strong>,
          and disputes go to the competent courts of Romania. However, if you
          are a consumer living in the EU (or another country with mandatory
          consumer protection rules), you keep the protection of the mandatory
          laws of your country of residence, and you may also bring a claim in
          the courts of that country.
        </p>
        <p>
          If something goes wrong, please write to us first: most problems
          are easier to fix by talking. You can also contact your national
          consumer protection authority or an approved alternative dispute
          resolution body.
        </p>
        <p>
          If part of these terms is found invalid, the rest still applies.
          If we don&apos;t enforce a right straight away, we don&apos;t give
          it up.
        </p>

        <h2 id="contact">15. Contact</h2>
        <p>
          VV Software, Romania.
          <br />
          Contact: <a href={MAIL}>{SUPPORT_EMAIL}</a>
        </p>

        <div className="brand">
          <Link href="/">Perseveo</Link> · <Link href="/privacy">Privacy policy</Link>
        </div>
      </main>
    </div>
  );
}
