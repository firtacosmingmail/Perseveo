import type { Cta, FaqItem } from "@/lib/content/types";

/*
  Comparison pages, rendered by app/compare/[slug]/page.tsx. Today there is
  one: /compare/perseveo-vs-ticktick-vs-timealign (copy by Cosmin, 27 Dec 2026).

  Rules for the copy:
  - Every competitor fact and price comes from a source linked on the page
    (pricing.sources) and listed in docs/web/compare-sources.md. Never state
    a figure no source shows.
  - Describe Perseveo's features by what main builds today (README.md), and
    its plans as decided by Cosmin in issue #61: Free (one project, with
    banner ads) and Perseveo Plus ($2.99 / €2.99 a month or $29.99 / €29.99
    a year, 2-week free trial). Never "free forever", no AI, no "Pro" for
    Perseveo, no launch or founding price.
  - Fair and plain: say where the others are the better choice. No disparaging.
*/

export type SourceLink = { label: string; url: string };

/** One of Perseveo's plans on the comparison page (issue #61). */
export type PlanCard = {
  name: string;
  /** Price lines in bold, one per line, e.g. "$2.99 / €2.99 a month". */
  prices: string[];
  /** What the plan includes, one item per line. */
  includes: string[];
  /** Small print under the list. */
  note?: string;
};

export type ComparePage = {
  /** URL segment: /compare/<slug>. */
  slug: string;
  /** Short name for links ("Perseveo vs TickTick vs TimeAlign"). */
  label: string;
  /** The whole <title>, ≤ 60 characters. Used as is: no " · Perseveo" suffix. */
  title: string;
  /** Meta description, ≤ 155 characters. */
  description: string;
  /** YYYY-MM-DD, for the sitemap. Bump it when the copy changes. */
  lastModified: string;
  /**
   * Label, H1, lead, store badges, then `note` under the badges. `highlight`
   * is a word in the lead shown in the brand colour (the first match only).
   */
  hero: { eyebrow: string; heading: string; lead: string; highlight?: string; note: string };
  /** "Which one is for you?": one line per product, in `products` order. */
  choose: { heading: string; items: { product: string; text: string }[] };
  /** What Perseveo does, as numbered points. */
  perseveo: { heading: string; points: { title: string; body: string }[] };
  /** The missed-session story, with a button to the stores. */
  recovery: { heading: string; paragraphs: string[]; button: string };
  /** Column headings of the feature table, Perseveo first (its column is highlighted). */
  products: readonly [string, string, string];
  features: {
    heading: string;
    /** One row per feature; `values` lines up with `products`. */
    rows: { feature: string; values: readonly [string, string, string] }[];
    /** Shown under the table; explains the "*" marks. */
    footnote: string;
  };
  pricing: {
    heading: string;
    /** Perseveo's plans, shown as cards before the paragraphs. */
    plans: PlanCard[];
    paragraphs: string[];
    /* The date the figures were checked is kept in docs/web/compare-sources.md, not on the page. */
    sources: SourceLink[];
  };
  /** Where another app is the better choice. */
  alternatives: { heading: string; paragraphs: string[] };
  faq: FaqItem[];
  cta: Cta;
};

/* Source URLs, also listed in docs/web/compare-sources.md. */
const TICKTICK_APP_STORE = "https://apps.apple.com/us/app/ticktick-to-do-list-calendar/id626144601";
const TICKTICK_PRICING = "https://ticktick.com/about/upgrade";
const TIMEALIGN_APP_STORE = "https://apps.apple.com/us/app/timealign-plan-track-align/id6448807385";
const TIMEALIGN_PRICING = "https://www.timealignapp.com/pricing";

export const COMPARE_PAGES: ComparePage[] = [
  {
    slug: "perseveo-vs-ticktick-vs-timealign",
    label: "Perseveo vs TickTick vs TimeAlign",
    title: "Perseveo vs TickTick vs TimeAlign: Which Fits Your Goal?",
    description:
      "Got something to finish by a date? See how Perseveo, TickTick and TimeAlign compare on planning, reminders, missed sessions and price.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Comparison",
      heading: "Perseveo vs TickTick vs TimeAlign: which one helps you finish?",
      lead: "TickTick organises your tasks. TimeAlign compares your plans with your days. Perseveo takes the goal you keep putting off, books time for it this week and helps you start when that time comes.",
      highlight: "Perseveo",
      note: "Free to start on iPhone, iPad and Android. Setup takes a few minutes.",
    },
    choose: {
      heading: "Which one is for you?",
      items: [
        { product: "Perseveo", text: "if you have an exam, a launch or a project with a date, and starting is the hard part." },
        { product: "TickTick", text: "if you want one place for to-dos, habits, a calendar and a focus timer." },
        { product: "TimeAlign", text: "if you want to see each day's planned hours next to the hours you logged." },
      ],
    },
    perseveo: {
      heading: "What Perseveo does when it's time to work",
      points: [
        {
          title: "Your week gets booked.",
          body: "Say what you want to finish, by when, and when you're free. You leave setup with your first week planned.",
        },
        {
          title: "You get help starting.",
          body: "One reminder comes 15 minutes before, so you can wrap up. Another comes at the start, with a Start focus button that opens the timer.",
        },
        {
          title: "You can see the finish line.",
          body: "“37 days left. 9 of 24 sessions done.” A missed day resets none of it. It all works offline, too.",
        },
      ],
    },
    recovery: {
      heading: "Missed Wednesday's session? Your plan survives.",
      paragraphs: [
        "Perseveo asks what would help: move it to a free slot this week, do 10 minutes now, or let it go. If two sessions in a row slip, it offers a lighter plan.",
      ],
      button: "Book my first week free",
    },
    products: ["Perseveo", "TickTick", "TimeAlign"],
    features: {
      heading: "Side by side",
      rows: [
        { feature: "Built around", values: ["A goal with a date", "Tasks and lists", "Weekly goals across areas of your life"] },
        {
          feature: "Weekly time for your goal",
          values: ["Booked during setup, with clash warnings", "Calendar view, basic unless you pay", "Blocks you schedule per goal"],
        },
        {
          feature: "Help starting",
          values: ["Reminders 15 minutes before and at the start", "Up to 2 reminders on each task for free", "Block reminders not listed*"],
        },
        { feature: "Focus timer", values: ["Built into every block", "Pomo timer", "In-app tracking timer"] },
        {
          feature: "When you miss a session",
          values: ["Move it, do 10 minutes, or let it go", "Not listed*", "Pro's AI coach proposes changes"],
        },
        { feature: "Progress", values: ["Days left and sessions done", "Habit tracking", "Alignment Score, daily and weekly"] },
        {
          feature: "Works on",
          values: [
            "iPhone, iPad, Android; works offline",
            "iPhone, iPad, Apple Watch, Android, web, desktop",
            "iPhone; Android in beta sign-up",
          ],
        },
        {
          feature: "Paid plan",
          values: ["Plus: $29.99 a year or $2.99 a month (2-week free trial)", "$49.99 a year or $4.99 a month", "Pro: $59.99 a year or $7.99 a month"],
        },
      ],
      footnote: "*Not mentioned on the app's store or pricing page when we checked.",
    },
    pricing: {
      heading: "What it costs",
      plans: [
        {
          name: "Free",
          prices: ["$0"],
          includes: [
            "One project, with its goal and date",
            "Guided setup and booked weekly blocks",
            "Reminders 15 minutes before and at the start",
            "The focus timer and missed-session help",
            "Days left and sessions done",
            "Works offline",
          ],
          note: "Shows small banner ads, never on the focus timer.",
        },
        {
          name: "Perseveo Plus",
          prices: ["$2.99 / €2.99 a month", "or $29.99 / €29.99 a year"],
          includes: [
            "Everything in Free",
            "Unlimited projects",
            "No ads",
            "All home-screen widgets, including the Pomodoro widget",
            "2-week free trial on both plans",
          ],
          note: "Other countries pay a price in their local currency, set by the App Store and Google Play.",
        },
      ],
      paragraphs: [
        "TickTick and TimeAlign have free plans too. TickTick's covers 9 lists and 5 habits. TimeAlign's covers three active goals and a single calendar.",
      ],
      sources: [
        { label: "TickTick on the App Store", url: TICKTICK_APP_STORE },
        { label: "TickTick Premium page", url: TICKTICK_PRICING },
        { label: "TimeAlign on the App Store", url: TIMEALIGN_APP_STORE },
        { label: "TimeAlign pricing page", url: TIMEALIGN_PRICING },
      ],
    },
    alternatives: {
      heading: "When another app is the better choice",
      paragraphs: [
        "TickTick covers more ground if your days are full of small, unrelated tasks. It's also rated 4.9 on the US App Store, across about 48,000 ratings.",
        "TimeAlign is the better fit if you want an AI coach, Apple Watch tracking on Pro, or a record of where your hours went.",
        "But if you have something to finish by a date and starting is the hard part, Perseveo is the one for you. It books your weekly blocks, reminds you 15 minutes before and as each one starts, opens the focus timer, helps you recover a missed session and shows the days left and the sessions done.",
      ],
    },
    faq: [
      {
        q: "Can I keep using TickTick?",
        a: "Yes. Keep your everyday tasks there and use Perseveo for the goal that needs protected time.",
      },
      {
        q: "Is Perseveo a good TimeAlign alternative?",
        a: "Yes, if you're working towards a date and want help starting each session. If you mainly want to analyse your time, choose TimeAlign.",
      },
      {
        q: "What if I always give up on planners?",
        a: "Start with one goal and one week. When you miss a session, you can move it, do 10 minutes or let it go. There's no streak to lose.",
      },
      {
        q: "Can I plan more than one goal?",
        a: "Yes, with Perseveo Plus. Each project gets its own date and weekly blocks, and Perseveo checks them for clashes. The free plan covers one project.",
      },
      {
        q: "Is it really free?",
        a: "There's a free plan with one project and the full set of features, with small banner ads. Perseveo Plus removes the ads and unlocks unlimited projects and the home-screen widgets. It costs $2.99 a month or $29.99 a year, with a 2-week free trial.",
      },
      {
        q: "Does Perseveo use AI?",
        a: "No. Your plan comes from your own answers during setup.",
      },
    ],
    cta: {
      heading: "Pick one goal. Book your first week tonight.",
      body: "Free to start on iPhone, iPad and Android.",
    },
  },
];

export function getComparePage(slug: string): ComparePage | undefined {
  return COMPARE_PAGES.find((p) => p.slug === slug);
}

export function comparePath(slug: string): string {
  return `/compare/${slug}`;
}
