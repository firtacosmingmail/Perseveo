import type { Cta, FaqItem } from "@/lib/content/types";

/*
  Comparison pages, rendered by app/compare/[slug]/page.tsx. Today there is
  one: /compare/perseveo-vs-ticktick-vs-timealign.

  Rules for the copy:
  - Every competitor fact and price comes from a source linked on the page
    (pricing.rows[].sources) and listed in docs/web/compare-sources.md.
    Never state a figure no source shows.
  - Describe Perseveo only by what main builds today (README.md): free with
    ads, no paid plan, no AI.
  - Be fair and plain: say where each one is stronger. No disparaging.
*/

export type SourceLink = { label: string; url: string };

export type ComparePage = {
  /** URL segment: /compare/<slug>. */
  slug: string;
  /** Short name for links ("Perseveo vs TickTick vs TimeAlign"). */
  label: string;
  /** <title> before the " · Perseveo" suffix: ≤ 49 characters, so the whole title is ≤ 60. */
  title: string;
  /** Meta description, ≤ 155 characters. */
  description: string;
  /** YYYY-MM-DD, for the sitemap. Bump it when the copy changes. */
  lastModified: string;
  hero: { eyebrow: string; heading: string; lead: string };
  /** One line on who each app suits best. */
  whoFor: string;
  /** Column headings of the feature table, Perseveo first. */
  products: readonly [string, string, string];
  /** One row per feature; `values` lines up with `products`. */
  features: { feature: string; values: readonly [string, string, string] }[];
  /** Where each one is stronger, one block per product, in `products` order. */
  strengths: { product: string; heading: string; points: string[] }[];
  pricing: {
    /** Shown as "Last checked: <date>", e.g. "27 December 2026". */
    lastChecked: string;
    intro?: string;
    rows: { product: string; price: string; note?: string; sources: SourceLink[] }[];
  };
  faq: FaqItem[];
  cta: Cta;
};

/* Source URLs, shared by the price cards and docs/web/compare-sources.md. */
const TICKTICK_APP_STORE = "https://apps.apple.com/us/app/ticktick-to-do-list-calendar/id626144601";
const TICKTICK_PRICING = "https://ticktick.com/about/upgrade";
const TIMEALIGN_APP_STORE = "https://apps.apple.com/us/app/timealign-plan-track-align/id6448807385";

export const COMPARE_PAGES: ComparePage[] = [
  {
    slug: "perseveo-vs-ticktick-vs-timealign",
    label: "Perseveo vs TickTick vs TimeAlign",
    title: "Perseveo vs TickTick vs TimeAlign: goal planners",
    description:
      "Perseveo, TickTick or TimeAlign? Three goal planner apps with time blocking compared: booked blocks, reminders, focus timers, habits and prices, sourced.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Comparison",
      heading: "Perseveo vs TickTick vs TimeAlign: which goal planner fits you?",
      lead: "Looking for a TickTick alternative or a TimeAlign alternative? All three help you put time behind what matters, but they start from different ideas. Here is what each one does today, where each is stronger, and what it costs, with a source for every figure.",
    },
    whoFor:
      "TickTick suits people who want tasks, a calendar, a focus timer and habits in one app. TimeAlign suits people who want their goals and life areas turned into calendar time, with an AI coach. Perseveo suits people with one goal and a deadline who want the whole loop, from booked weekly blocks to getting started and getting back on track.",
    products: ["Perseveo", "TickTick", "TimeAlign"],
    features: [
      {
        feature: "Goal with a deadline",
        values: [
          "Yes: a short guided setup asks what you want to finish and by when",
          "Built around tasks and lists with reminders, plus countdowns; not around one goal",
          "Goals and life areas; a deadline is not described in its listing",
        ],
      },
      {
        feature: "Booked weekly blocks",
        values: [
          "Yes: setup books weekly time blocks for the goal and warns about clashes",
          "Calendar view (basic on the free plan); booking a goal into weekly blocks is not described",
          "Yes: goals connect to calendar time, with Apple and Google Calendar in one timeline",
        ],
      },
      {
        feature: "Reminder before and at the start",
        values: [
          "Yes: 15 minutes before each block and at its start, with a Start focus button (iOS and Android)",
          "Task reminders on the free plan; email reminders on Premium",
          "Block reminders are not described in its listing",
        ],
      },
      {
        feature: "Focus timer",
        values: [
          "Yes: runs on the block, 50 minutes work and 10 minutes break by default",
          "Yes: Pomo timer, on the free plan",
          "A tracking timer, widgets and Live Activities; a focus or Pomodoro timer is not described",
        ],
      },
      {
        feature: "Recovery when a block slips",
        values: [
          "Yes: move it, do 10 minutes now, or let it go; after two slipped blocks in a row it offers a lighter plan",
          "Not described on its listing or pricing page",
          "The AI Clarity Coach (Pro) can suggest schedule adjustments",
        ],
      },
      {
        feature: "Habits",
        values: [
          "Yes, linked to the goal they serve",
          "Yes: 5 habits free, 299 on Premium",
          "Not described in its listing",
        ],
      },
      {
        feature: "Platforms",
        values: [
          "iOS, Android and web",
          "iPhone, iPad, Apple Watch, Android, web and desktop",
          "iPhone and iPad (Apple Watch on Pro)",
        ],
      },
      {
        feature: "Price",
        values: [
          "Free (small ads in the iOS and Android apps)",
          "Free plan; Premium $49.99/yr or $4.99/mo",
          "Free plan (1 calendar, 3 goals); $47.99/yr or $7.99/mo, Pro $59.99/yr",
        ],
      },
    ],
    strengths: [
      {
        product: "Perseveo",
        heading: "Where Perseveo is stronger",
        points: [
          "The whole loop for one goal with a deadline, in one app: guided setup, booked weekly blocks, a reminder 15 minutes before and at the start, the focus timer, and recovery when a block slips.",
          "When a block goes by, it asks what would help (move it, do 10 minutes now, or let it go) instead of counting it as failed.",
          "After two slipped blocks in a row, it offers to make the plan lighter rather than send more reminders.",
          "It runs on iOS, Android and the web, and it is free.",
        ],
      },
      {
        product: "TickTick",
        heading: "Where TickTick is stronger",
        points: [
          "Breadth: tasks, a calendar, a Pomo timer and habits, all on the free plan.",
          "It runs almost everywhere: iPhone, iPad, Apple Watch, Android, the web and desktop.",
          "Well rated by a lot of people: 4.9 stars from about 48,000 ratings on the US App Store.",
          "If your days are full of many small tasks rather than one big goal, it covers more ground.",
        ],
      },
      {
        product: "TimeAlign",
        heading: "Where TimeAlign is stronger",
        points: [
          "It also turns goals into booked calendar time, and brings Apple Calendar and Google Calendar into one timeline.",
          "It compares planned time with lived time, with an Alignment Score and weekly feedback.",
          "An AI Clarity Coach (Pro) answers questions about your goals and calendar and can suggest next steps and schedule adjustments.",
          "Apple Watch and Apple Health support on Pro, and a student price.",
        ],
      },
    ],
    pricing: {
      lastChecked: "27 December 2026",
      intro:
        "US prices as shown on each app’s public App Store listing or pricing page on the date below. Store prices vary by country and change often, so check the source before you buy.",
      rows: [
        {
          product: "Perseveo",
          price: "Free",
          note: "Small ads in the iOS and Android apps, none on the web. No paid plan today.",
          sources: [
            { label: "Perseveo on the App Store", url: "https://apps.apple.com/app/perseveo/id6840350118" },
            { label: "Perseveo on Google Play", url: "https://play.google.com/store/apps/details?id=ro.csm.perseveo" },
          ],
        },
        {
          product: "TickTick",
          price: "Free plan; Premium $49.99 a year or $4.99 a month",
          note: "The free plan includes the Pomo timer and up to 5 habits. Premium adds more lists, calendar views and task duration.",
          sources: [
            { label: "TickTick on the App Store", url: TICKTICK_APP_STORE },
            { label: "TickTick Premium page", url: TICKTICK_PRICING },
          ],
        },
        {
          product: "TimeAlign",
          price: "Free plan; $47.99 a year or $7.99 a month; Pro $59.99 a year",
          note: "Pro Student is $34.99 a year. The free plan covers one calendar and up to three active goals.",
          sources: [{ label: "TimeAlign on the App Store", url: TIMEALIGN_APP_STORE }],
        },
      ],
    },
    faq: [
      {
        q: "Is Perseveo a TickTick alternative?",
        a: "For one goal with a deadline, yes: Perseveo books weekly time for it, reminds you before and at the start of each block, runs the focus timer and helps you recover when a block slips. For a broad list of everyday tasks, TickTick covers more, and its free plan already includes a Pomo timer and habits.",
      },
      {
        q: "Is Perseveo a TimeAlign alternative?",
        a: "Both turn goals into booked calendar time. TimeAlign adds planned-vs-lived tracking and an AI coach on Pro. Perseveo adds a reminder 15 minutes before and at the start of each block, a focus timer and a kind way back when a block slips, and it runs on iOS, Android and the web.",
      },
      {
        q: "Which is the best goal planner app with time blocking?",
        a: "It depends on the goal. If you want one app for all your tasks, TickTick is the broader choice. If you want your life areas reflected in your calendar with coaching, look at TimeAlign. If you have one thing to finish by a date and want help actually starting each session, try Perseveo.",
      },
      {
        q: "How much does Perseveo cost?",
        a: "Perseveo is free on iOS, Android and the web. The iOS and Android apps show small ads; the web app has none. There is no paid plan today.",
      },
      {
        q: "Does Perseveo use AI?",
        a: "No. Perseveo plans your weeks from your own answers in the guided setup. There are no AI features today.",
      },
      {
        q: "Where do these facts come from?",
        a: "From TickTick’s App Store listing and Premium page, TimeAlign’s App Store listing and our own competitor research, last checked on 27 December 2026. The sources are linked in the Prices section. If something has changed since then, the source is the place to check.",
      },
    ],
    cta: {
      heading: "Try the whole loop on one goal.",
      body: "Free on iPhone, iPad, Android and the web. Setup takes a few minutes.",
    },
  },
];

export function getComparePage(slug: string): ComparePage | undefined {
  return COMPARE_PAGES.find((p) => p.slug === slug);
}

export function comparePath(slug: string): string {
  return `/compare/${slug}`;
}
