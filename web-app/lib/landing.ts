/*
  Landing page copy, from the design "Perseveo landing page.html"
  (Drive: Work/projects/Perseveo/web). The FAQ feeds both the visible
  page and the FAQPage JSON-LD, so the two never drift apart.
  Facts must match docs/store/play-listing.md, and the plans issue #61
  (Cosmin): Free with small ads and one project; Perseveo Plus at $2.99 a
  month or $29.99 a year with a 2-week free trial, for unlimited projects,
  no ads and the home-screen widgets. No AI, no "Pro", no ratings or quotes
  we don't have.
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
    body: "50 minutes on, 10 off — or set your own rhythm. Pause, skip a break or finish early. Your session survives the app being closed, and with Perseveo Plus a home-screen widget shows the countdown.",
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
  { title: "Honest ads", body: "A few small, labelled banners. You choose how ads use your data." },
] as const;

export const FAQ = [
  {
    q: "Is Perseveo free?",
    a: "Yes, there's a free plan. It covers one project with everything you need, and shows a few small, clearly labelled ads. Perseveo Plus removes the ads and unlocks unlimited projects and the home-screen widgets. It costs $2.99 a month or $29.99 a year, with a 2-week free trial.",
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
    a: "iPhone, iPad and Android phones. Home-screen widgets come with Perseveo Plus. Sign in with email, Google or Apple.",
  },
] as const;

/** Screenshot size (the store set, 640×1390). */
export const SCREEN = { width: 640, height: 1390 } as const;
