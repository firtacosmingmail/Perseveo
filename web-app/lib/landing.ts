/*
  Landing page copy, from the design "Perseveo landing page.html"
  (Drive: Work/projects/Perseveo/web). The FAQ feeds both the visible
  page and the FAQPage JSON-LD, so the two never drift apart.
  Facts (Cosmin, set qs-c0a91329): two plans. Free = one project, the full
  loop, small ads (never on the focus timer). Perseveo Plus = unlimited
  projects, no ads, all home-screen widgets and the Pomodoro widget, a
  subscription from $2.99 / €2.99 a month or $29.99 / €29.99 a year (store
  prices vary by country), a 2-week free trial on both Plus plans. No AI,
  no ratings or quotes we don't have.
*/

/** `short` is the phone board's copy, shown below 768px instead of `body`. */
export const STEPS = [
  {
    title: "Set up in a few minutes",
    short: "Your goal, your deadline, your free hours — first week booked.",
    body: "Say what you want to finish and by when, what usually gets in the way, and when you can work on it. Leave with your first week booked.",
  },
  {
    title: "Get nudged, then focus",
    short: "A reminder 15 min before, Start focus when it begins.",
    body: "A reminder 15 minutes before each block and a Start focus button when it begins. The timer keeps running even if you close the app.",
  },
  {
    title: "Bend, don’t break",
    short: "Missed a block? Move it, do 10 minutes, or let it go.",
    body: "Missed a block? Move it, do 10 minutes now, or let it go. No streak to lose, no guilt — just the next step.",
  },
] as const;

export type Feature = {
  id: string;
  eyebrow: string;
  title: string;
  body: string;
  image: { src: string; alt: string };
};

export const FEATURES: Feature[] = [
  {
    id: "focus-timer",
    eyebrow: "Focus timer",
    title: "Work and breaks, built into every block",
    body: "50 minutes on, 10 off — or set your own rhythm. Pause, skip a break or finish early. Your session survives the app being closed, and with Plus a home-screen widget shows the countdown.",
    image: { src: "/screens/focus.webp", alt: "Focus timer counting down a work phase, cycle 2 of 3" },
  },
  {
    id: "time-blocking",
    eyebrow: "Time blocking",
    title: "Your week, booked for what matters",
    body: "Perseveo finds slots that don’t clash with anything else and turns your goal into blocks on real days. See every block of your week at a glance.",
    image: { src: "/screens/week.webp", alt: "Week view with booked work blocks for each day" },
  },
  {
    id: "plans-change",
    eyebrow: "Plans change",
    title: "A kind way back when life happens",
    body: "When a block goes by without you, Perseveo doesn’t call it failed. It asks what would help: move it to a free slot this week, do 10 minutes now, or let it go.",
    image: { src: "/screens/plans-change.webp", alt: "Plans change sheet offering Move it, Do 10 minutes now and Let it go" },
  },
  {
    id: "habits",
    eyebrow: "Habits for your goal",
    title: "Small habits that move the big goal",
    body: "Link daily habits to the goal they serve and check them off on Today. When the goal is done, its habits are archived with it. Export your plan any time.",
    image: { src: "/screens/habits.webp", alt: "Goal plan with tasks and the habits linked to it" },
  },
];

export const TRUST = [
  { title: "Offline-first", body: "Everything lives on your device and works without a connection." },
  { title: "Synced to your account", body: "Your plan survives a reinstall or a new phone." },
  { title: "Honest ads", body: "A few small, labelled banners on the Free plan, never on the timer. You choose how ads use your data." },
] as const;

/*
  The two plans. Prices are the US and euro store prices; other countries
  get their own price from Apple and Google, so the copy always says "from"
  and points to the store. Keep in sync with the app's paywall (docs/PLUS.md).
*/
export const PRICES = {
  monthly: { usd: "2.99", eur: "2.99" },
  yearly: { usd: "29.99", eur: "29.99" },
} as const;

export const TRIAL_LINE = "Both Plus plans start with a 2-week free trial. Cancel any time in the App Store or Google Play.";
export const PRICE_NOTE =
  "Prices may vary by country or region; the store shows your price before you subscribe. Plus renews automatically until you cancel.";

export type Plan = {
  id: "free" | "plus";
  name: string;
  price: string;
  priceNote: string;
  summary: string;
  features: string[];
};

export const PLANS: Plan[] = [
  {
    id: "free",
    name: "Free",
    price: "$0",
    priceNote: "free, for as long as you like",
    summary: "One project and the full loop.",
    features: [
      "One project",
      "Guided setup and a booked week",
      "Reminders and the focus timer",
      "Week view and habits",
      "A few small ads, never on the timer",
    ],
  },
  {
    id: "plus",
    name: "Perseveo Plus",
    price: `from $${PRICES.monthly.usd} / €${PRICES.monthly.eur} a month`,
    priceNote: `or $${PRICES.yearly.usd} / €${PRICES.yearly.eur} a year`,
    summary: "Everything in Free, for every goal you have.",
    features: [
      "Unlimited projects",
      "No ads",
      "All home-screen widgets",
      "The new Pomodoro widget",
    ],
  },
];

export const FAQ = [
  {
    q: "Is Perseveo free?",
    a: "Yes. The Free plan gives you one project and the whole loop: guided setup, reminders, the focus timer, the week view and habits, with a few small, labelled ads (never on the timer). Perseveo Plus adds unlimited projects, no ads and the home-screen widgets.",
  },
  {
    q: "How much is Perseveo Plus?",
    a: `From $${PRICES.monthly.usd} / €${PRICES.monthly.eur} a month or $${PRICES.yearly.usd} / €${PRICES.yearly.eur} a year. Prices may vary by country or region; the store shows your price. Both plans start with a 2-week free trial, and you can cancel any time in the App Store or Google Play.`,
  },
  {
    q: "How is it different from a to-do list or habit tracker?",
    a: "A to-do list holds tasks; Perseveo books the time to do them, reminds you, runs the focus session and helps you reschedule when a block is missed.",
  },
  {
    q: "What happens if I miss a block?",
    a: "Next time you open the app, it offers to move the block, do 10 minutes now or let it go. There’s no streak to break.",
  },
  {
    q: "Does it work offline?",
    a: "Yes. Everything works without a connection and syncs in the background when you’re back online.",
  },
  {
    q: "Which devices does it run on?",
    a: "iPhone, iPad and Android phones, with home-screen widgets on Plus. Sign in with email, Google or Apple.",
  },
] as const;

/** Screenshot size (the store set, 640×1390). */
export const SCREEN = { width: 640, height: 1390 } as const;
