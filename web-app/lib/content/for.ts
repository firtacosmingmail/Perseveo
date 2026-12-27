import type { Cta, ExampleStoryData, FaqItem } from "@/lib/content/types";

/*
  "Perseveo for …" pages, rendered by app/for/[slug]/page.tsx. Adding an
  entry here adds the page, its sitemap entry, the footer link and the
  home page link; nothing else needs to change.

  Rules for the copy:
  - Describe only what main builds today (README.md, docs/PROJECTS.md):
    projects, goals, guided setup, booked weekly blocks, a reminder 15 min
    before and at the start of each block, the focus timer, recovery when a
    block slips, habits. Paid plans and AI are NOT built: don't claim them.
  - Free with a few small ads; no prices.
  - Example stories are invented people: first name + situation and a short
    third-person scenario, shown under "How people might use Perseveo" with
    the note "Illustrative examples, not customer reviews." and a visible
    "Example story" label each. No surname, company, photo, rating, quote or
    wording that presents them as real customers.
*/

export type ForPage = {
  /** URL segment: /for/<slug>. Lowercase words joined by hyphens. */
  slug: string;
  /** Short name for links ("Students"), used in the footer, home page and related links. */
  label: string;
  /** <title> before the " · Perseveo" suffix: ≤ 49 characters, so the whole title is ≤ 60. */
  title: string;
  /** Meta description, ≤ 155 characters, unique per page. */
  description: string;
  /** YYYY-MM-DD, for the sitemap. Bump it when the copy changes. */
  lastModified: string;
  hero: { eyebrow: string; heading: string; lead: string };
  problem: { heading: string; paragraphs: string[] };
  /** How Perseveo helps: built features only. */
  helps: { heading: string; intro?: string; points: { title: string; body: string }[] };
  exampleWeek: { heading: string; intro: string; days: { day: string; plan: string }[]; note?: string };
  /** 2–3 invented people, each rendered with the "Example story" label. */
  stories: ExampleStoryData[];
  faq: FaqItem[];
  cta: Cta;
};

export const FOR_PAGES: ForPage[] = [
  // PLACEHOLDER: the content task replaces this entry with the real pages.
  {
    slug: "students",
    label: "Students",
    title: "Study Planner App for Exam Prep",
    description:
      "Turn your exam date into booked study blocks, get a nudge 15 minutes before each one, and focus with a timer. A free study planner app for students.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Perseveo for students",
      heading: "An exam study plan that books itself into your week.",
      lead: "Tell Perseveo your exam date and the hours you can study. It books your study blocks, nudges you before each one and gets you started with a focus timer.",
    },
    problem: {
      heading: "Knowing you should study isn’t the same as having the time booked.",
      paragraphs: [
        "Most study plans live in a notes app or on a sheet of paper. They look good on Sunday and fall apart by Wednesday, because nothing tells you when to start, and one missed evening makes the whole plan feel broken.",
      ],
    },
    helps: {
      heading: "How Perseveo helps",
      points: [
        {
          title: "Guided setup around your exam date",
          body: "Name the exam, set the date, say what usually gets in the way and when you’re free. You leave with your first week of study blocks booked.",
        },
        {
          title: "A nudge before each block",
          body: "A reminder 15 minutes before each study block and again when it starts, with a Start focus button.",
        },
        {
          title: "A focus timer built into the block",
          body: "Work and breaks run inside the block, and the timer keeps going even if you close the app.",
        },
        {
          title: "A kind way back when a block slips",
          body: "Missed an evening? Move the block, do 10 minutes now, or let it go. No streak to lose.",
        },
      ],
    },
    exampleWeek: {
      heading: "An example week",
      intro: "Six weeks before a final exam, with lectures during the day:",
      days: [
        { day: "Monday", plan: "18:00–19:30 · Lecture notes, chapters 1–2" },
        { day: "Tuesday", plan: "No block: late lab" },
        { day: "Wednesday", plan: "18:00–19:30 · Practice questions" },
        { day: "Thursday", plan: "07:30–08:15 · Flashcards before class" },
        { day: "Friday", plan: "No block" },
        { day: "Saturday", plan: "10:00–12:00 · Past paper, timed" },
        { day: "Sunday", plan: "17:00–17:45 · Review the week’s mistakes" },
      ],
    },
    stories: [
      {
        name: "Maya",
        situation: "preparing for finals",
        scenario:
          "Maya splits her week into four evening study blocks and one longer Saturday session, booked around her lectures. When a lab runs late on Wednesday, she moves that block to Thursday morning instead of writing off the week.",
      },
      {
        name: "Tom",
        situation: "studying for three exams in one fortnight",
        scenario:
          "Tom makes a goal for each exam with its own date, so each subject gets its own booked blocks. The reminder 15 minutes before each one tells him which subject is next, so he stops cramming whichever feels most urgent.",
      },
    ],
    faq: [
      {
        q: "Is Perseveo free for students?",
        a: "Yes. Perseveo is free on iPhone, iPad and Android, with a few small ads.",
      },
      {
        q: "Can I plan for more than one exam?",
        a: "Yes. Make a goal for each exam, each with its own date, and book blocks for each one.",
      },
      {
        q: "What happens if I miss a study block?",
        a: "Perseveo offers to move it, to do 10 minutes now, or to let it go. There is no streak to lose.",
      },
    ],
    cta: {
      heading: "Pick your exam. Book the first week tonight.",
      body: "Free on iPhone, iPad and Android. Setup takes a few minutes.",
    },
  },
];

export function getForPage(slug: string): ForPage | undefined {
  return FOR_PAGES.find((p) => p.slug === slug);
}

export function forPath(slug: string): string {
  return `/for/${slug}`;
}
