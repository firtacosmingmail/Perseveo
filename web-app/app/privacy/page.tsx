import type { Metadata } from "next";
import Link from "next/link";
import { pageMetadata } from "@/lib/site";

export const metadata: Metadata = pageMetadata({
  title: "Privacy policy",
  description: "How Perseveo handles your data: your account and plan, what ads track and how to turn it off, analytics, your calendar, and deleting your account.",
  path: "/privacy",
});

const MAIL = "mailto:vvsoftware2022@gmail.com";
const DELETION_MAIL = "mailto:vvsoftware2022@gmail.com?subject=Perseveo%20account%20deletion";

/*
  Ported from confirm-pages/privacy.html (live at csmf.ro/perseveo/privacy;
  a copy lives in the csmf.ro repo: apps/web/public/perseveo/privacy.html).
  Same text, except section 11, which adds the web deletion page, and the
  website analytics section. Edit all copies together until csmf.ro redirects here.
*/
export default function PrivacyPage() {
  return (
    <div className="shell doc-page">
      <main id="main" className="card doc">
        <div className="mascot" aria-hidden="true">🦉</div>
        <h1>Privacy policy</h1>
        <p className="updated">Perseveo · effective 26 December 2026</p>

        <p>
          Perseveo (“the app”) helps you finish a goal: you plan it, book time
          for it, get reminded, focus with a timer and keep the habits that
          serve it. It runs on iOS, Android and the web and is made by{" "}
          <strong>VV Software</strong> (“we”, “us”). This policy explains what
          data the app handles, why, who else receives it, and the choices you
          have. If you have a question, write to{" "}
          <a href={MAIL}>vvsoftware2022@gmail.com</a>.
        </p>

        <h2>The short version</h2>
        <ul>
          <li>
            You need an account. We keep your <strong>email, display name and
            your plan</strong> (goals, tasks, time blocks, focus sessions,
            habits and the answers you give in the guided setup) on our backend
            so it syncs between your devices.
          </li>
          <li>
            We <strong>do not sell</strong> your data and we do not share your
            plan or your answers with anyone, advertisers included.
          </li>
          <li>
            The Free plan of the iOS and Android apps shows{" "}
            <strong>Google AdMob</strong> banners. Google may use device
            identifiers for ads, <strong>only as your consent choices
            allow</strong>; you can turn ad tracking off (section 4). Perseveo
            Plus and the web version have no ads.
          </li>
          <li>
            If you subscribe to <strong>Perseveo Plus</strong>, the App Store
            or Google Play handles the payment. <strong>RevenueCat</strong>{" "}
            keeps the status of your purchase, linked to your account id; we
            never receive your payment card details (section 6).
          </li>
          <li>
            Perseveo <strong>does not access your calendar</strong>: it does
            not read, write or store your calendar events.
          </li>
          <li>
            The app sends <strong>usage analytics and crash reports</strong> to{" "}
            <strong>PostHog</strong> (EU) to help us improve it: which screens
            and features you use, linked to your account id, never your email,
            name or anything you type. In the EEA and UK it stays off unless
            you agree; everywhere you can turn it off in Settings. This
            website also uses PostHog (EU), with a cookie only after you click
            Accept in its cookie banner.
          </li>
          <li>
            Reminders, the focus timer&apos;s notification and home-screen
            widgets work <strong>on your device only</strong>.
          </li>
          <li>
            You can <strong>export your plan</strong> (Settings → Your data →
            Export my plan) and <strong>delete your account and all its
            data</strong> (Profile → Delete account) from the app at any time.
          </li>
        </ul>

        <h2>1. Your account</h2>
        <p>To use the app you sign in with one of:</p>
        <ul>
          <li>
            <strong>Email and password.</strong> We store your email address,
            your display name (if you give one) and a securely hashed password.
            We send you an email to confirm your address.
          </li>
          <li>
            <strong>Sign in with Google.</strong> Google tells us your email
            address and name, and confirms your identity. We do not receive
            your Google password or access your other Google data.
          </li>
          <li>
            <strong>Sign in with Apple.</strong> Apple tells us your email
            address (or a private relay address if you choose “Hide My Email”)
            and, the first time, your name. We do not receive your Apple ID
            password.
          </li>
        </ul>
        <p>
          We also keep the date you joined and which sign-in method you use.
          The Profile screen shows this information, and you can change your
          display name and (for email accounts) your password there.
        </p>
        <p>
          Your sign-in session is stored on your device in the system&apos;s
          secure storage (Keychain on iOS, Keystore-backed storage on Android).
        </p>

        <h2>2. Your plan, habits and progress</h2>
        <p>
          The app works offline first: everything is saved on your device.
          When you are signed in and online, it also syncs to your account so
          your data survives a reinstall or a new phone:
        </p>
        <ul>
          <li>
            <strong>Projects and goals</strong>: project names, goal titles,
            deadlines and status, the plan&apos;s tasks (title, optional
            delivery date, done or not), and older goals&apos; text notes
            (“consistent actions”).
          </li>
          <li>
            <strong>Time blocks</strong>: the times you book for a project
            (label, days, start and end time, start and end date), and which
            sessions you marked as attended.
          </li>
          <li>
            <strong>Focus sessions</strong>: each time you run the focus timer
            on a block, which block and day it was for, when it started, when
            it was planned to end, its pauses, its work and break lengths (for
            example 50 / 10 minutes), when you skipped a break, when it ended
            and whether you finished it or stopped it. Your default work and
            break lengths in Settings stay on your device.
          </li>
          <li>
            <strong>Session changes</strong>: when a block passes without you
            and you choose what to do with it, which session it was and your
            choice (moved to another day and time, done as a short 10-minute
            session, or let go).
          </li>
          <li>
            <strong>Plan check-ins</strong>: which of the app&apos;s gentle
            suggestions you were already shown (make the plan lighter, the
            two-week check-in, a fresh start), your check-in answer (lighter
            or keep going) and the days you chose a fresh start, so you see
            each suggestion only once on all your devices.
          </li>
          <li>
            <strong>Goal setup answers</strong> (personal): when you set up a
            goal with the guided setup, the kind of goal, what you said usually
            gets in the way and what would help (chosen from fixed lists), and
            the optional note you typed. Only you can see them. We use them to
            set up your plan (for example shorter sessions) and, later, to
            tailor your reviews. They are deleted with the goal and with your
            account. Your answers before you finish the setup stay on your
            device.
          </li>
          <li>
            <strong>Habits</strong>: name, emoji, colour, schedule, start date,
            reminder time, whether a habit is archived, and the goal it serves
            (if you linked one).
          </li>
          <li>
            <strong>Check-ins</strong>: which habit you completed on which day.
          </li>
          <li>
            <strong>Progress counters</strong>: the app keeps an internal tally
            (points, streak stats and milestones) for your account. It is not
            shown in this version.
          </li>
          <li>
            <strong>Saved quotes</strong>: which quotes you marked with ♥, if
            any.
          </li>
        </ul>
        <p>
          We use this data only to run the app for you (show, sync and restore
          your plan and habits, schedule your reminders). We do not use it for
          advertising and do not share it with advertisers.
        </p>
        <p>
          <strong>Export my plan</strong> (Settings → Your data) builds a JSON
          file and a Markdown file of your plan <strong>on your device</strong>{" "}
          and hands them to your phone&apos;s share sheet (on the web, your
          browser downloads them). Nothing is sent to us; where the files go is
          up to you.
        </p>

        <h2>3. Where your data is stored</h2>
        <p>
          Our backend runs on <strong>Supabase</strong> (database,
          authentication and server functions), which acts as our data
          processor. All traffic between the app and the backend is encrypted
          (HTTPS). Each account can only read and change its own data. Like
          most online services, Supabase may keep short-lived technical logs
          (such as IP addresses and request times) for security and to operate
          the service.
        </p>
        <p>
          Your data may be processed outside your country. Where the law
          requires it, transfers rely on appropriate safeguards such as the
          European Commission&apos;s Standard Contractual Clauses.
        </p>

        <h2 id="ads">4. Ads (iOS and Android): what they track and how to turn it off</h2>
        <p>
          The Free plan of Perseveo shows a few small banner ads from{" "}
          <strong>Google AdMob</strong>; Perseveo Plus shows none. Ads appear only between the habits on
          the Today screen and on a habit&apos;s detail screen; never in the
          guided setup, the focus timer, your goals or your week. The web
          version has no ads.
        </p>
        <h3>What the ads may track</h3>
        <p>
          To show and measure ads, and to prevent ad fraud, the Google Mobile
          Ads SDK may collect:
        </p>
        <ul>
          <li>
            your device&apos;s <strong>advertising identifier</strong> (Android
            Advertising ID, or on iOS the IDFA if you allow tracking);
          </li>
          <li>
            your <strong>IP address</strong>, from which an approximate
            location (country / city level) may be derived;
          </li>
          <li>
            information about the device and app (model, OS version, app
            version) and your <strong>interactions with ads</strong> (views and
            taps);
          </li>
          <li>diagnostics about ad loading and performance.</li>
        </ul>
        <h3>Personalised and non-personalised ads</h3>
        <ul>
          <li>
            <strong>Personalised ads</strong> use your advertising identifier
            and activity to pick ads that match your interests. In the EEA, the
            UK and Switzerland they need your consent, and on iPhone they also
            need you to allow tracking.
          </li>
          <li>
            <strong>Non-personalised ads</strong> are chosen from the context
            (the app) and an approximate location only, not from a profile of
            you. Google may still use identifiers to count views and clicks,
            cap how often an ad is shown and fight fraud. You get these if you
            do not consent in Google&apos;s form, or on iPhone if you do not
            allow tracking.
          </li>
        </ul>
        <h3>How to turn ad tracking off</h3>
        <ul>
          <li>
            <strong>Consent (EEA, UK, Switzerland and other regions that
            require it).</strong> Before any ad is requested, the app shows
            Google&apos;s consent form (Google User Messaging Platform). If you
            do not consent to personalised ads, you get limited or
            non-personalised ads. If the consent tool says no ads may be
            requested, none are. To change your answer later, open{" "}
            <strong>Settings → Privacy → Ad privacy choices</strong> in the app
            (it appears where the law requires it, including US states with
            privacy laws, where it also lets you opt out of the “sale” or
            “sharing” of your data).
          </li>
          <li>
            <strong>iPhone.</strong> After the consent step, iOS asks whether
            Perseveo may track you (App Tracking Transparency). If you decline,
            ads are non-personalised and the IDFA is not shared. You can change
            this any time in iOS Settings → Privacy &amp; Security → Tracking
            (for Perseveo, or turn off “Allow Apps to Request to Track”).
          </li>
          <li>
            <strong>Android.</strong> Delete or reset your advertising ID in
            Android Settings → Privacy → Ads (on some phones Google → Ads, or
            Security &amp; privacy → More privacy settings → Ads). Once it is
            deleted, apps get no advertising ID and ads are not personalised
            with it.
          </li>
        </ul>
        <p>
          The app&apos;s <strong>Settings → Privacy → Your privacy</strong>{" "}
          screen sums this up in a few lines.
        </p>
        <p>
          Google&apos;s use of this data is governed by Google&apos;s own
          policy:{" "}
          <a href="https://policies.google.com/technologies/partner-sites">
            How Google uses information from apps that use its services
          </a>
          . Ads are never shown with your plan&apos;s content, and we never
          send your goals, habits, focus sessions or setup answers to Google.
        </p>

        <h2>5. Usage analytics and crash reports (PostHog)</h2>
        <p>
          To understand which parts of the app help and to fix crashes, the
          app (iOS, Android and web) sends usage analytics and error reports to{" "}
          <strong>PostHog</strong>, which acts as our data processor and stores
          the data in the <strong>EU</strong> (PostHog EU cloud). It receives:
        </p>
        <ul>
          <li>
            the <strong>screens</strong> you open (by type, such as “Today” or
            “a project”, never their content);
          </li>
          <li>
            <strong>product events</strong>: signing up, in or out (and with
            which method), finishing the guided setup, creating a project,
            goal, time block or habit, starting, finishing or stopping a focus
            session (with its length and whether it counted as attended), your
            choice when a block passes without you, exporting your plan,
            seeing the Perseveo Plus offer and starting, finishing, cancelling
            or restoring a purchase (with the plan and whether it is a trial,
            never the price), and deleting your account, with a few fixed
            details such as counts and lengths;
          </li>
          <li>
            <strong>crash and error reports</strong> (the error, where in the
            app it happened);
          </li>
          <li>
            the app version, your platform and device type, and your IP
            address, from which PostHog may derive an approximate location.
          </li>
        </ul>
        <p>
          These are linked to your <strong>account id</strong> (a random
          identifier), never to your email address or name, and never include
          your project names, goal titles, habits, notes or anything else you
          type. We use them only to improve the app; they are not used for
          advertising, not sold and not combined with data from other
          companies.
        </p>
        <p>
          Your choice: in the <strong>EEA, the UK</strong> and other regions
          that require consent (and on the web), analytics stays{" "}
          <strong>off</strong> until you agree in a short question shown after
          the ad consent form. Elsewhere it is on by default. You can switch it
          off or on at any time in{" "}
          <strong>Settings → Privacy → Share anonymous usage analytics</strong>;
          when it is off, nothing is sent.
        </p>

        <h2 id="purchases">6. Perseveo Plus purchases (RevenueCat)</h2>
        <p>
          Perseveo Plus is a subscription bought through the{" "}
          <strong>App Store</strong> or <strong>Google Play</strong>. The store
          handles the payment: we never receive or store your payment card
          details, and Apple and Google process your purchase under their own
          privacy policies.
        </p>
        <p>
          To know whether your account has Plus (on every device you sign in
          to), the app uses <strong>RevenueCat</strong>, which acts as our
          data processor. It receives:
        </p>
        <ul>
          <li>
            your <strong>account id</strong> (the same random identifier as
            above), never your email address or name;
          </li>
          <li>
            the store&apos;s <strong>purchase records</strong> for Perseveo:
            which plan, when it was bought, renewed, cancelled or refunded,
            whether it is in a free trial, when it expires, the store country
            and the price and currency charged;
          </li>
          <li>
            technical details such as the app version, your platform and your
            IP address, used to run the service.
          </li>
        </ul>
        <p>
          We use this only to unlock Plus for you, restore it on a new phone
          and understand how many people subscribe. It is not used for
          advertising and not sold. If you never subscribe, the app only asks
          RevenueCat whether your account has Plus. Legal basis: providing the
          service you bought (contract). RevenueCat&apos;s privacy policy:{" "}
          <a href="https://www.revenuecat.com/privacy">revenuecat.com/privacy</a>.
        </p>

        <h2>7. Reminders and notifications</h2>
        <p>
          All reminders are <strong>local notifications</strong> scheduled on
          your device: 15 minutes before a time block and at its start (with a
          “Start focus” button), when a focus break starts or work picks up
          again, when a focus session ends, before a goal&apos;s deadline, the
          day before a plan task is due, and at your habits&apos; reminder
          times. They are not sent through our servers or any push service. On
          Android the app uses exact alarms (“Alarms &amp; reminders”, if you
          allow it) so block reminders arrive on time. You can switch each kind
          off in Settings, or turn notifications off in your device settings.
        </p>

        <h2>8. Home-screen widgets</h2>
        <p>
          The widgets show today&apos;s habits, your week&apos;s time blocks
          and the focus timer (the running session or your next block). The
          app shares this snapshot with the widgets through your device&apos;s
          local storage only (an App Group on iOS, app preferences on Android).
          Checking off a habit on a widget is applied by the app like any other
          check-in. Nothing extra leaves your device because of the widgets.
        </p>

        {/* Website analytics (PostHog EU): kept as its own section so the
            app's analytics text (section 5) can change independently. */}
        <h2 id="website">This website (perseveo.csmf.ro) and its analytics</h2>
        <p>
          This website also uses <strong>PostHog</strong> (PostHog Cloud EU, data
          stored in the European Union), acting as our processor, to count
          visits and see which pages help. It records the pages you view, the
          page you came from, your browser and device type, an approximate
          location (country / city) derived from your IP address, and a few
          clicks: a store link, the support email link, and whether someone
          asked for or completed an account deletion on the web. These events
          never contain your email address or anything you type, and the
          address of the account-deletion link is recorded without its sign-in
          code. There is no session recording and no advertising on the
          website.
        </p>
        <ul>
          <li>
            <strong>Before you choose</strong> in the cookie banner, PostHog
            keeps nothing on your device (no cookie, no local storage): each
            page load counts as a new, anonymous visit.
          </li>
          <li>
            <strong>Accept:</strong> PostHog stores a random identifier in a
            first-party cookie and in local storage (names starting with{" "}
            <code>ph_</code>, kept for up to one year) so repeat visits are
            recognised. Legal basis: your consent.
          </li>
          <li>
            <strong>Decline:</strong> analytics are switched off, nothing more
            is sent, and PostHog&apos;s cookie and stored data are removed.
          </li>
          <li>
            Your choice is kept in your browser&apos;s local storage so we
            don&apos;t ask again. Change it any time with{" "}
            <strong>Cookie settings</strong> at the bottom of every page.
          </li>
        </ul>
        <p>
          Before you choose, the anonymous page counts rely on our legitimate
          interest in knowing whether the website is useful. PostHog&apos;s
          privacy policy:{" "}
          <a href="https://posthog.com/privacy">posthog.com/privacy</a>.
        </p>

        <h2 id="calendar">9. Your calendar</h2>
        <p>
          Perseveo <strong>does not access your device calendar</strong> (or
          any online calendar). It does not ask for calendar permission and
          does not read, write or store your calendar events. The Week view in
          the app shows only the plan and habits you create in Perseveo.
        </p>
        <p>
          Not available yet: calendar sync is planned as an option. If we add
          it, it will be off until you turn it on, you will choose what is
          written, and we will update this policy first.
        </p>

        <h2>10. What we don&apos;t do</h2>
        <ul>
          <li>We don&apos;t sell or rent your personal data.</li>
          <li>
            We don&apos;t use session recording, in the app or on this
            website, and our analytics (section 5 and the website section
            above) never contains what you type.
          </li>
          <li>
            We don&apos;t access your calendar, contacts, photos, microphone,
            camera or precise location.
          </li>
        </ul>

        <h2 id="delete-account">11. How long we keep data, and deleting your account</h2>
        <p>
          We keep your account and synced data for as long as you have an
          account. You can delete your account at any time:
        </p>
        <ul>
          <li>
            <strong>In the app:</strong> <strong>Profile → Danger zone → Delete
            account</strong> (you need to be online). This also wipes the
            app&apos;s data and scheduled reminders from that device.
          </li>
          <li>
            <strong>On the web:</strong>{" "}
            <Link href="/delete-account">perseveo.csmf.ro/delete-account</Link>
            . Enter your account&apos;s email, open the sign-in link we send
            you, and type DELETE to confirm. Afterwards, uninstall the app from
            your devices to remove the copy saved on them.
          </li>
        </ul>
        <p>
          Either way, this permanently deletes your projects, goals, plan
          tasks, time blocks, attended marks, focus sessions, session changes,
          plan check-ins, goal setup answers, habits, check-ins, progress counters, saved
          quotes, profile and login from our backend. Deleting a single goal in
          the app also deletes its setup answers. Analytics events already sent
          to PostHog are kept for a limited time (at most the retention of our
          PostHog plan) and are no longer linked to a live account; ask us by
          email to delete them sooner. Purchase records at RevenueCat are no
          longer linked to a live account either; ask us by email and we will
          delete them there too. Apple and Google keep their own purchase
          history under their policies. Deleting your account does not cancel
          a Perseveo Plus subscription: cancel it in the App Store or Google
          Play.
        </p>
        <p>
          If you can&apos;t use the app or the web page (for example, the
          sign-in link doesn&apos;t reach a “Hide My Email” address), email{" "}
          <a href={DELETION_MAIL}>vvsoftware2022@gmail.com</a> from the address
          of your account and ask us to delete it; we will do so within 30
          days. Backups of the backend roll over and are gone within a short
          period after deletion.
        </p>

        <h2>12. Your rights</h2>
        <p>
          Depending on where you live (for example under the GDPR in the EU/UK
          or US state laws such as the CCPA), you may have the right to access,
          correct, export or delete your personal data, and to object to or
          restrict some processing. Most of this you can do in the app (edit
          your name or your plan, export your plan, delete your account). For
          anything else, write to{" "}
          <a href={MAIL}>vvsoftware2022@gmail.com</a>. You may also complain to
          your local data protection authority.
        </p>
        <p>
          Legal bases (GDPR): running the app and syncing your account is
          necessary to provide the service you asked for (contract), and so
          is checking your Perseveo Plus purchase with RevenueCat; personalised ads rely on your consent, which you can withdraw; usage
          analytics and crash reports rely on your consent in the EEA and UK
          (withdraw it in Settings) and elsewhere on our legitimate interest in
          improving the app, which you can object to with the same switch;
          security logs rely on our legitimate interest in keeping the service
          safe.
        </p>

        <h2>13. Children</h2>
        <p>
          Perseveo is not directed at children under 13 (or the minimum age in
          your country), and we do not knowingly collect their data. If you
          believe a child has created an account, contact us and we will delete
          it.
        </p>

        <h2>14. Changes to this policy</h2>
        <p>
          If we change this policy, we will update this page and its effective
          date. For significant changes we will also tell you in the app.
        </p>

        <h2>15. Who we are</h2>
        <p>
          VV Software, Romania.
          <br />
          Contact: <a href={MAIL}>vvsoftware2022@gmail.com</a>
        </p>

        <div className="brand">
          <Link href="/">Perseveo</Link>
        </div>
      </main>
    </div>
  );
}
