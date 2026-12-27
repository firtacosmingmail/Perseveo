import type { Cta, FaqItem } from "@/lib/content/types";

/*
  Comparison pages, rendered by app/compare/[slug]/page.tsx. Today there is
  one: /compare/perseveo-vs-ticktick-vs-timealign.

  Rules for the copy:
  - Every competitor fact and price comes from a source linked on the page
    (pricing.rows[].sources) and listed in docs/web/compare-sources.md.
    Never state a figure no source shows.
  - Describe Perseveo only by what main builds today (README.md): free with
    a few small ads, no paid plan, no AI.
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
    /** Shown as "Last checked: <date>", e.g. "12 December 2026". */
    lastChecked: string;
    intro?: string;
    rows: { product: string; price: string; note?: string; sources: SourceLink[] }[];
  };
  faq: FaqItem[];
  cta: Cta;
};

export const COMPARE_PAGES: ComparePage[] = [
  // PLACEHOLDER: the content task fills this entry with the sourced facts
  // (founder/competitors.md/.csv, re-checked on the public listings). Until
  // then it states no competitor price.
  {
    slug: "perseveo-vs-ticktick-vs-timealign",
    label: "Perseveo vs TickTick vs TimeAlign",
    title: "Perseveo vs TickTick vs TimeAlign",
    description:
      "Perseveo, TickTick and TimeAlign compared: goals, booked time blocks, reminders, focus timers and prices, with sources. Find the right fit for you.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Comparison",
      heading: "Perseveo vs TickTick vs TimeAlign",
      lead: "Three apps that help you get things done, built around different ideas. Here is what each one does, where each is stronger, and what they cost.",
    },
    whoFor:
      "TickTick suits people who want tasks, a calendar, a timer and habits in one place. TimeAlign suits people who want their goals turned into calendar blocks. Perseveo suits people with one goal and a deadline who want the whole loop, from booked time to getting started.",
    products: ["Perseveo", "TickTick", "TimeAlign"],
    features: [
      { feature: "Turns a goal into booked calendar blocks", values: ["Yes", "Placeholder", "Yes"] },
      { feature: "Reminder 15 minutes before and at the start of a block", values: ["Yes", "Placeholder", "Placeholder"] },
      { feature: "Focus timer", values: ["Yes", "Yes (Pomodoro)", "Placeholder"] },
      { feature: "Recovery when a block slips", values: ["Yes: move it, do 10 minutes, or let it go", "Placeholder", "Placeholder"] },
      { feature: "Habits", values: ["Yes", "Yes", "Placeholder"] },
      { feature: "Platforms", values: ["iOS, Android and web", "Placeholder", "Placeholder"] },
    ],
    strengths: [
      {
        product: "Perseveo",
        heading: "Where Perseveo is stronger",
        points: [
          "The whole loop for one goal with a deadline: guided setup, booked weekly blocks, a reminder 15 minutes before and at the start, the focus timer, and recovery when a block slips.",
        ],
      },
      {
        product: "TickTick",
        heading: "Where TickTick is stronger",
        points: ["Breadth: tasks, a calendar, a Pomodoro timer and habits on its free tier, and a large user base."],
      },
      {
        product: "TimeAlign",
        heading: "Where TimeAlign is stronger",
        points: ["Placeholder: the content task writes this from the sources."],
      },
    ],
    pricing: {
      lastChecked: "12 December 2026",
      intro: "Prices as shown on each app’s public listing or pricing page on the date below.",
      rows: [
        {
          product: "Perseveo",
          price: "Free, with a few small ads",
          note: "No paid plan today.",
          sources: [{ label: "Perseveo on the App Store", url: "https://apps.apple.com/app/perseveo/id6840350118" }],
        },
        {
          product: "TickTick",
          price: "Placeholder: price from the source",
          sources: [{ label: "TickTick website", url: "https://ticktick.com/" }],
        },
        {
          product: "TimeAlign",
          price: "Placeholder: price from the source",
          sources: [{ label: "Placeholder: TimeAlign listing", url: "https://apps.apple.com/" }],
        },
      ],
    },
    faq: [
      {
        q: "Is Perseveo a TickTick alternative?",
        a: "For one goal with a deadline, yes: Perseveo books the time for it and gets you started when that time comes. For a broad task list, TickTick covers more.",
      },
      {
        q: "How much does Perseveo cost?",
        a: "Perseveo is free on iPhone, iPad and Android, with a few small ads.",
      },
    ],
    cta: {
      heading: "Try the whole loop on one goal.",
      body: "Free on iPhone, iPad and Android. Setup takes a few minutes.",
    },
  },
];

export function getComparePage(slug: string): ComparePage | undefined {
  return COMPARE_PAGES.find((p) => p.slug === slug);
}

export function comparePath(slug: string): string {
  return `/compare/${slug}`;
}
