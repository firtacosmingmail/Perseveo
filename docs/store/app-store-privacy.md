# App Store: App Privacy ("nutrition label") answers

App Store Connect → the app → *App Privacy* → *Get Started*. Based on the code
at local main d94aea2 (Release A: no purchases, no AI; the free version
still shows AdMob ads, so the AdMob rows stay). The AdMob part follows Google's guide,
<https://developers.google.com/admob/ios/privacy/data-disclosure>; **re-check
it when you fill the form**.

**Do you or your third-party partners collect data from this app?** → **Yes**.

"Linked" = linked to the user's identity. "Tracking" = used to track the user
across other companies' apps/sites (needs the ATT prompt, which the app shows).

| Data type | Purposes | Linked to user? | Used for tracking? | Source |
|---|---|---|---|---|
| Contact Info → **Email Address** | App Functionality | **Yes** | No | Account (email, Google, Apple; may be an Apple private relay address) |
| Contact Info → **Name** | App Functionality | **Yes** | No | Display name (Profile), from sign-up / Google / Apple |
| User Content → **Other User Content** | App Functionality | **Yes** | No | Projects, goals, plan tasks, time blocks and habits (incl. the linked goal) synced to the account; **goal setup answers** (personal: kind of goal, chosen obstacles and helps, optional free-text note) from the guided setup, deleted with the goal and the account |
| Identifiers → **User ID** | App Functionality | **Yes** | No | Supabase account id |
| Identifiers → **Device ID** | Third-Party Advertising, Analytics | No | **Yes** | IDFA (only if the user allows tracking) / IDFV, AdMob SDK |
| Usage Data → **Product Interaction** | App Functionality (our sync); **Analytics (PostHog)**; Third-Party Advertising, Analytics (AdMob) | **Yes** for our data and PostHog; No for AdMob | No for our data and PostHog; **Yes** for AdMob | Check-ins, attended marks, **focus sessions** (start, planned end, pauses, work / break lengths, skipped breaks, end, outcome), **session overrides** (moved / 10 minutes / let go), **bad-day kit memory** (suggestions already shown, the check-in answer, fresh-start days; `plan_prompts`), internal game state (not shown in Release A), quote loves (ours); **app interactions sent to PostHog EU** (screens viewed, product events such as sign-in, project/goal/habit created, focus started/finished, plan exported; linked to the Supabase user id, no free text, no email; docs/ANALYTICS.md); app launches/taps (AdMob) |
| Usage Data → **Advertising Data** | Third-Party Advertising | No | **Yes** | Ads seen / tapped, AdMob SDK |
| Location → **Coarse Location** | Third-Party Advertising, Analytics | No | **Yes** | Derived from IP by AdMob |
| Purchases → **Purchase History** | App Functionality | **Yes** | No | **Perseveo Plus** (docs/PLUS.md): RevenueCat (our processor) receives the App Store subscription receipts / transactions and keeps the subscription status, linked to the RevenueCat app user id = the Supabase user id. No email, no name, no payment card data (Apple handles payment). Active only in builds with the `REVENUECAT_IOS_KEY` secret |
| Diagnostics → **Crash Data**, **Performance Data**, **Other Diagnostic Data** | Analytics, Third-Party Advertising (AdMob); **App Functionality, Analytics (PostHog)** | No for AdMob; **Yes** for PostHog | No | AdMob SDK; **PostHog error tracking** (Flutter/Dart errors and native crashes, app version, device model/OS), linked to the user id |

App Store Connect asks per data type; when one type has both "ours" and
"AdMob" uses (Product Interaction), tick the union: purposes App
Functionality + Third-Party Advertising + Analytics, **linked: Yes**,
**tracking: Yes**. Over-declaring is safe; under-declaring gets rejected.

**PostHog (product analytics, EU)** arrives with the analytics PR and is
active only in builds made with the `POSTHOG_API_KEY` secret. It is our own
analytics (processor), **not used for tracking** (no data combined with other
companies' data, no ads), and is **linked to the user** (Supabase user id).
Users can turn it off in Settings → Privacy, and in the EEA/UK it is off
until they agree. With it, Diagnostics (Crash Data, Other Diagnostic Data)
moves to *Linked: Yes* (purposes App Functionality + Analytics, the union
with AdMob's). **Update the App Privacy answers in App Store Connect by hand
when the first build with the key ships.**

**Not collected**: health & fitness, financial info, precise location,
sensitive info, contacts, emails or text messages, photos/videos, audio,
gameplay content, customer support, browsing/search history. Reminders and the focus timer's
"Block done" notification (local notifications), widgets (App Group
storage), the onboarding draft and *Export my plan* (built on the device,
handed to the share sheet) stay on the device.

**Calendar** (checked for issue #60, 2026-12-16): the app has no calendar
access at all: no EventKit, no `NSCalendarsUsageDescription` /
`NSCalendarsFullAccessUsageDescription` in `Info.plist`, nothing read,
written or synced. The Week tab and the `perseveo://calendar/...` widget
links are the app's own plan view, not the device calendar. Nothing to
declare. Calendar write (issue #62) is not built; when it ships, re-check
this page (events written to the user's own calendar stay on the device,
but the new permission string and the policy must be updated first).

The goal setup answers are fixed choices about planning ("Not enough
time", "Phone and distractions", "Shorter sessions", …) plus an optional
note. The kind of goal can be "Health or fitness", which is a category the
user picks, not health data: keep **Health & Fitness** and **Sensitive
Info** as not collected (the same answer is used on Play). If the optional
note ever becomes more than a free-text planning note, revisit this.

The new Release A tables (`focus_sessions`, `session_overrides`,
`goal_profiles`) are code only until the backend deploy; declare them now,
the app syncs them once it is live.

The resulting label will show three sections: **Data Used to Track You**
(Device ID, Advertising Data, Coarse Location, Product Interaction),
**Data Linked to You** (Contact Info, User Content, Identifiers, Usage Data,
and Diagnostics once PostHog ships), **Data Not Linked to You**
(Diagnostics, only until PostHog ships; then this section disappears).

**Perseveo Plus (RevenueCat)** arrives with the Plus PR (#61) and is active
only in builds made with the `REVENUECAT_IOS_KEY` secret. Before the first
such build ships, add **Purchases → Purchase History** (App Functionality,
linked: Yes, tracking: No) in App Store Connect. RevenueCat is configured to
collect device identifiers only when set by hand (`manualOnly`; the app sets
none), and never receives an email or a name. RevenueCat ships its own
privacy manifest. The label then gains *Purchases* under **Data Linked to
You**.

## Related Info.plist / privacy manifest facts

- `NSUserTrackingUsageDescription` is set (ATT prompt after Google UMP).
- Google Mobile Ads ships its own `PrivacyInfo.xcprivacy`; the app's
  required-reason APIs come from Flutter plugins' manifests. Xcode's
  *Product → Archive → Generate Privacy Report* summarises them; App Store
  Connect warns on upload if something is missing.
