import type { Cta, ExampleStoryData, FaqItem } from "@/lib/content/types";

/*
  "Perseveo for …" pages, rendered by app/for/[slug]/page.tsx. Adding an
  entry here adds the page, its sitemap entry, the footer link and the
  home page link; nothing else needs to change.

  Rules for the copy:
  - Describe only what main builds today (README.md, docs/PROJECTS.md):
    projects, goals, guided setup, booked weekly blocks, a reminder 15 min
    before and at the start of each block, the focus timer, recovery when a
    block slips, habits. No AI.
  - Plans (Cosmin, issue #61): Free covers one project, with a few small
    banner ads; Perseveo Plus removes the ads and unlocks unlimited projects
    and the home-screen widgets for $2.99 a month or $29.99 a year, with a
    2-week free trial. Anything that needs several projects says plainly
    that it needs Plus. Never "free forever", "Pro" or a launch price.
  - Example stories are invented people: first name + situation and a short
    third-person scenario, shown under "How people might use Perseveo" with
    the note "Illustrative examples, not customer reviews." and a visible
    "Example story" label each. No surname, company, photo, rating, quote or
    wording that presents them as real customers.
  - The approved page title is the hero heading (h1). The <title> is a
    shorter version of it, because the whole <title> must stay ≤ 60
    characters for search results.
*/

export type ForPage = {
  /** URL segment: /for/<slug>. Lowercase words joined by hyphens. */
  slug: string;
  /** Short name for links ("Students"), used in the footer, home page and related links. */
  label: string;
  /**
   * One short line for the home page's "Who Perseveo is for" card, taken
   * from this page's own description or hero copy (no new claims).
   */
  teaser: string;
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

/** The free plan and Plus, in one answer (issue #61). */
const PLANS =
  "Perseveo Plus removes the ads and unlocks unlimited projects and the home-screen widgets. It costs $2.99 a month or $29.99 a year, with a 2-week free trial.";

const FREE_ANSWER = `Yes, there's a free plan on iPhone, iPad and Android. It covers one project with the full set of features and shows a few small banner ads. ${PLANS}`;

export const FOR_PAGES: ForPage[] = [
  /* ------------------------------------------------------------------ */
  {
    slug: "students",
    label: "Students",
    teaser: "Turn your exam date into weekly study blocks, with a reminder before each one.",
    title: "Study planner app for exams, booked to exam day",
    description:
      "Turn your exam date into weekly study blocks: a reminder before each one, a focus timer and an easy way back after a missed session. Free study planner.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Perseveo for students",
      heading: "Study planner app for exams: a plan that holds until exam day",
      lead: "Tell Perseveo the exam date and when you can study. It books your study blocks into the week, reminds you before each one, starts a focus timer, and helps you recover when a session slips.",
    },
    problem: {
      heading: "Most exam study plans fall apart by Wednesday.",
      paragraphs: [
        "You know the date. You have probably made a plan already: a colour-coded table, a list of chapters, a note that says ‘revise every evening’. The trouble is rarely the plan itself. Nothing in it tells you when to start, so ‘this evening’ turns into ‘after one more episode’, and then into tomorrow.",
        "Then one evening slips and the whole timetable feels broken. Many planners treat a missed session as a failure: a red mark, a lost streak, a pile of overdue tasks. That is exactly when a lot of students give up on the plan and go back to cramming in the last week.",
        "An exam study plan that lasts needs three things a sheet of paper can’t give you: time booked in your real week, a nudge when that time arrives, and a calm way back when life gets in the way.",
      ],
    },
    helps: {
      heading: "How Perseveo turns an exam date into a study plan",
      intro: "Everything below is in the app today.",
      points: [
        {
          title: "Guided setup that starts from the exam date",
          body: "Seven short steps: what you are studying for, the exam date, what usually gets in the way, what would help, when you are free, your first steps and your first week. You finish with a goal, your first steps written as tasks (examples show you the idea) and weekly study blocks at the times you said you are free.",
        },
        {
          title: "Weekly study blocks checked for clashes",
          body: "Each block has days, times and an optional label such as ‘Past papers’ or ‘Flashcards’. When you add or edit a block, Perseveo won’t save one that overlaps another of your blocks, so two subjects never claim the same evening.",
        },
        {
          title: "Two reminders for every block",
          body: "One 15 minutes before, so you can wrap up what you are doing, and one at the start with a Start focus button that opens the timer. As the exam gets close you also get a reminder three days before, the day before and on the morning of the date.",
        },
        {
          title: "A focus timer inside the block",
          body: "The block runs as cycles of work and break, 50 and 10 minutes by default, or any work length from 10 to 120 minutes. It keeps time if you close the app. On Android it can turn on Do Not Disturb while you study; on iPhone, a Shortcuts guide pairs it with a Focus mode.",
        },
        {
          title: "Recovery after a missed session",
          body: "If a block goes by without you, the next time you open the app it asks what would help: move it to a free slot this week, do 10 minutes now, or let it go. No streak to lose. If two sessions in a row slip, it offers a lighter plan instead of more reminders.",
        },
        {
          title: "A countdown to exam day",
          body: "The Today tab counts down to your exam (‘37 days left’), shows how many of the planned sessions you have done (‘9 of 24 sessions done’) and the hours you have put in. A missed day resets none of it.",
        },
      ],
    },
    exampleWeek: {
      heading: "An example week: six weeks before a biology final",
      intro:
        "A second-year student with lectures from 9 to 4, a café shift on Tuesdays and the exam on 12 June. Her project is ‘Biology final’, with five blocks booked in the evenings and at the weekend.",
      days: [
        { day: "Monday", plan: "18:30–20:00 · Lecture notes, cell biology chapters 4–5 (50 minutes, a 10-minute break, then 30 more)" },
        { day: "Tuesday", plan: "No block: café shift until 22:00" },
        { day: "Wednesday", plan: "18:30–20:00 · Practice questions on last week’s topics" },
        { day: "Thursday", plan: "07:45–08:30 · Flashcards before the 9:00 lecture" },
        { day: "Friday", plan: "No block: an evening off, on purpose" },
        { day: "Saturday", plan: "10:00–12:00 · A timed past paper, then marking it" },
        { day: "Sunday", plan: "17:00–17:45 · Going over Saturday’s mistakes and choosing next week’s topics" },
      ],
      note: "About six and a half hours a week. If Wednesday’s lab runs late, the Plans change screen offers free slots for that session, and the rest of the week stays as it was.",
    },
    stories: [
      {
        name: "Ioana",
        situation: "final-year medical student",
        scenario:
          "Ioana books four 90-minute evening blocks around her hospital placements, with the exam date as her goal. When a ward round overruns, she taps Move it and picks a free slot on Saturday, so one late evening doesn’t sink the whole week.",
      },
      {
        name: "Tom",
        situation: "studying for three exams in one fortnight",
        scenario:
          "Tom uses Perseveo Plus to set up a project for each subject, each with its own exam date, its own blocks and its own colour on the Week tab. Perseveo flags any block that would put two subjects on the same evening, and the Today tab counts down to all three, soonest first.",
      },
      {
        name: "Amira",
        situation: "resitting a statistics module",
        scenario:
          "Amira used to plan revision and never start. Now the reminder 15 minutes before gives her time to close her other tabs, and the Start focus button opens a 25-minute work, 5-minute break timer before she can talk herself out of it.",
      },
    ],
    faq: [
      { q: "Is Perseveo a free study planner app?", a: FREE_ANSWER },
      {
        q: "How do I make an exam study plan in Perseveo?",
        a: "Start the guided setup, name the exam, set its date and say when you can study. It books your weekly study blocks and turns the first steps you write into tasks. You can add more tasks with their own dates, such as ‘finish chapter 6 by 3 May’, and get a reminder the day before each one.",
      },
      {
        q: "Can I plan for several exams at once?",
        a: "Yes, with Perseveo Plus. Give each subject its own project with its own exam date and blocks. Perseveo checks the blocks for overlaps, the Week tab shows each subject in its own colour, and the Today tab counts down to your three soonest dates. The free plan covers one project, and Plus starts with a 2-week free trial.",
      },
      {
        q: "What happens if I miss a study session?",
        a: "Nothing is marked as failed. The next time you open the app, Perseveo asks whether to move the session to a free slot this week, do 10 minutes now, or let it go. Your countdown and the sessions you have done stay exactly as they were.",
      },
      {
        q: "Does the focus timer keep running if I leave the app?",
        a: "Yes. The timer keeps time even if you switch apps or the phone closes Perseveo, and a ‘Block done’ notification arrives at the planned end of the block.",
      },
    ],
    cta: {
      heading: "Pick your exam. Book the first week tonight.",
      body: "Free on iPhone, iPad and Android, with a few small ads. The guided setup takes a few minutes.",
    },
  },

  /* ------------------------------------------------------------------ */
  {
    slug: "side-projects",
    label: "Side projects",
    teaser: "Book evening and weekend blocks around your job and keep the next small step in view.",
    title: "Side project planner: finish the thing after work",
    description:
      "Book evening and weekend blocks for your side project, keep the next small step in view and get back on track after a busy week. Free side project planner.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Perseveo for side projects",
      heading: "Side project planner: finish the thing after work",
      lead: "Name the thing you want to ship and a date to aim for. Perseveo books a few evening and weekend blocks around your job, nudges you when they start and keeps the next small step where you can see it.",
    },
    problem: {
      heading: "After a full workday, there is never a right moment to start.",
      paragraphs: [
        "Side projects rarely die from a lack of ideas. They die in the gap between finishing work at six and deciding, by nine, that it is too late to start. Without a set time, the project competes with everything else in your evening, and the sofa usually wins.",
        "The second problem is the vague next step. ‘Work on the app’ is too big to start when you are tired. ‘Write the sign-up form validation’ is something you can finish in 45 minutes. A side project planner should keep that small step in front of you.",
        "Then comes the busy week: a deadline at work, a sick child, a trip. You miss three evenings, the project goes cold and restarting feels harder than it should. That week is normal. What decides whether the project gets finished is how quickly you come back.",
      ],
    },
    helps: {
      heading: "How Perseveo keeps a side project moving",
      points: [
        {
          title: "A plan built around your job",
          body: "The guided setup asks what you want to finish, by when, what usually gets in the way and when you can really work, say Tuesday and Thursday evenings and Sunday morning. It books those blocks every week and checks they don’t clash with anything else you have booked.",
        },
        {
          title: "The next small step, written down",
          body: "In the guided setup you write your first steps as concrete tasks, and any task can have a delivery date. Tasks due today show on the Today tab, and a reminder arrives the day before a task’s date.",
        },
        {
          title: "A nudge when the evening block arrives",
          body: "A heads-up 15 minutes before each block, then a notification at the start with a Start focus button. One tap and the timer runs, before the evening has a chance to fill up with something else.",
        },
        {
          title: "Focused time you can watch add up",
          body: "The focus timer runs work and break cycles inside the block. Every session adds to the hours bank on your goal, ‘14 hours toward Launch the beta’, which doesn’t drop when you miss a day.",
        },
        {
          title: "Back on track after a busy week",
          body: "Missed blocks aren’t counted as failures. Perseveo offers to move one, do 10 minutes now or let it go. If two sessions in a row slip, it suggests a lighter plan, such as 45-minute blocks instead of 90, from tomorrow on. Early in the week it can tuck away the sessions that didn’t happen, for a fresh start.",
        },
      ],
    },
    exampleWeek: {
      heading: "An example week: shipping a small app by spring",
      intro:
        "A developer with a 9-to-5 job building a budgeting app on the side, aiming to put a beta in front of friends by 30 April. Three blocks a week, about five hours in total.",
      days: [
        { day: "Monday", plan: "No block: gym and dinner with friends" },
        { day: "Tuesday", plan: "20:00–21:30 · Build: finish the sign-up form validation" },
        { day: "Wednesday", plan: "No block" },
        { day: "Thursday", plan: "20:00–21:00 · Build: connect the expenses screen to the database" },
        { day: "Friday", plan: "No block: Friday stays free" },
        { day: "Saturday", plan: "No block: family day" },
        { day: "Sunday", plan: "09:30–12:00 · Deep work on the hardest task, then write next week’s three small steps" },
      ],
      note: "In a crunch week at work, both weeknight blocks slip. Perseveo offers to move each one to a free slot later in the week or let it go, and on Monday the missed sessions can be tucked away so the new week starts clean.",
    },
    stories: [
      {
        name: "Daniel",
        situation: "building a budgeting app after work",
        scenario:
          "Daniel books Tuesday and Thursday evenings plus a long Sunday morning. Every Sunday he rewrites the next three tasks so each one fits in a single evening, and the Start focus button has him coding within a minute of the reminder.",
      },
      {
        name: "Priya",
        situation: "writing a novel around a full-time job",
        scenario:
          "Priya aims to finish a first draft by the end of August, with four 45-minute blocks before work. After a hectic launch at her job, two mornings slip. She accepts the offer of a lighter plan and carries on with three blocks a week instead of stopping.",
      },
      {
        name: "Marco",
        situation: "restoring an old road bike at weekends",
        scenario:
          "Marco has a Saturday block and a Wednesday evening block in the garage. His tasks have dates, such as ordering the brake parts by the 10th, and the reminder the day before keeps the restoration from stalling while he waits on deliveries.",
      },
    ],
    faq: [
      {
        q: "How is Perseveo different from a to-do list for side projects?",
        a: "A to-do list holds the tasks; Perseveo also books the time to do them. Your goal, its next steps, the weekly blocks, the reminders and the focus timer live together, so ‘when will I work on this?’ already has an answer.",
      },
      {
        q: "How much time should I book for a side project?",
        a: "Book what you could keep up in a bad week, not a good one. Two or three blocks of 60 to 90 minutes is a common start. You can add, shorten or remove blocks at any time, and Perseveo suggests a lighter plan if sessions keep slipping.",
      },
      {
        q: "My free time changes every week. Does it still work?",
        a: "Yes. Blocks repeat weekly, and you can change a block’s days and times whenever your schedule changes. If a session goes by without you, you can move just that one to a free slot later in the week, and the rest of the plan stays put.",
      },
      {
        q: "Can I plan more than one side project?",
        a: "Yes, with Perseveo Plus. Each project gets its own goals and blocks in its own colour, and Perseveo checks blocks for overlaps across projects, so two projects don’t end up claiming the same evening. The free plan covers one project.",
      },
      { q: "Is the side project planner free?", a: FREE_ANSWER },
    ],
    cta: {
      heading: "Book your first evening block today.",
      body: "Free on iPhone, iPad and Android. Name the project, pick your evenings, and your first week is booked.",
    },
  },

  /* ------------------------------------------------------------------ */
  {
    slug: "content-creators",
    label: "Content creators",
    teaser: "Separate blocks for scripting, filming and editing, and a date for every upload.",
    title: "Content creator schedule app: make, edit, publish",
    description:
      "Separate blocks for scripting, filming and editing, a date for every upload and habits linked to your channel goal. A free content creator schedule app.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Perseveo for content creators",
      heading: "A schedule app for content creators: make, edit, publish on rhythm",
      lead: "Give each stage of the work its own time: scripting, filming and editing blocks booked every week, a date for every upload, and the small daily habits that keep a channel or newsletter going.",
    },
    problem: {
      heading: "Making, editing and publishing all fight for the same evenings.",
      paragraphs: [
        "Most creators don’t run out of ideas. They run out of evenings. Filming eats the time meant for editing, editing drags into the night before the upload, and scripting the next piece gets pushed to later. A few weeks on, the schedule has slipped and the backlog is empty again.",
        "The fix many creators land on is batching: script on one day, film on another, edit on a third. It works as long as those days are really protected. Written in a notes app, a batching plan is easy to ignore. Booked as named blocks in your week, with a nudge when each one starts, it is much harder to skip.",
        "Consistency also lives in small jobs that never get a slot: noting ideas, replying to comments, saving references. They matter, but they shouldn’t swallow the hours you need to make the content itself.",
      ],
    },
    helps: {
      heading: "How Perseveo gives your content a rhythm",
      points: [
        {
          title: "One goal with a date",
          body: "Set up a project for your channel, podcast or newsletter with a goal like ‘Publish 12 videos by 30 June’. The guided setup asks when you can work and books your first week.",
        },
        {
          title: "Named blocks for each stage",
          body: "Time blocks take a label, so Monday can be Scripting, Wednesday Filming and Thursday Editing. The reminder at the start of each block is titled with its label, so you know which hat to put on. A block that would overlap another can’t be saved.",
        },
        {
          title: "Every upload as a dated task",
          body: "Add each video or post as a plan task with a delivery date. A reminder arrives the day before, the month view marks delivery days, and you tick each one off as it goes live.",
        },
        {
          title: "Linked habits for the small stuff",
          body: "Create habits that serve the goal, such as ‘Note three ideas’ every day or ‘Reply to comments’ on weekdays, each with its own reminder time. They show on the Today tab under the goal they belong to.",
        },
        {
          title: "A focus timer for the long edit",
          body: "Editing blocks run as work and break cycles, so a three-hour edit gets real breaks. On Android, the timer can silence your phone for the session.",
        },
        {
          title: "A way back when a shoot falls through",
          body: "Rain, a cancelled guest, a late reply from a sponsor: when a block passes without you, Perseveo offers to move it to a free slot this week, do 10 minutes now, or let it go. Your progress toward the date stays put.",
        },
      ],
    },
    exampleWeek: {
      heading: "An example week: one cooking video every Friday",
      intro:
        "A part-time creator with a day job from 9 to 5, publishing a cooking video every Friday at 17:00. One project, ‘Cooking channel’, with labelled blocks for each stage.",
      days: [
        { day: "Monday", plan: "19:00–20:30 · Scripting: next week’s video and its shot list" },
        { day: "Tuesday", plan: "No block: shopping for the shoot" },
        { day: "Wednesday", plan: "18:30–21:00 · Filming: this week’s recipe" },
        { day: "Thursday", plan: "19:00–21:00 · Editing: rough cut and voice-over" },
        { day: "Friday", plan: "07:00–08:00 · Editing: colour, captions and thumbnail; publish at 17:00" },
        { day: "Saturday", plan: "10:00–10:30 · Planning: sort the idea list and pick the next recipe" },
        { day: "Sunday", plan: "No block" },
      ],
      note: "About seven and a half hours a week. A daily ‘Note three ideas’ habit sits under the same goal, and each Friday upload is a task with its date, so a reminder arrives on Thursday morning.",
    },
    stories: [
      {
        name: "Lena",
        situation: "weekly cooking videos alongside a day job",
        scenario:
          "Lena labels her blocks Scripting, Filming and Editing, so each start reminder tells her which job comes next. Every Friday upload is a dated task, and the reminder the day before has ended her habit of editing until midnight.",
      },
      {
        name: "Jonah",
        situation: "writing a weekly newsletter",
        scenario:
          "Jonah books a Monday drafting block and a Wednesday editing block, with a linked daily habit to save one link worth sharing. When a client call lands on Monday’s slot, he moves that session to Tuesday morning and the rest of the week stays as planned.",
      },
      {
        name: "Sofia",
        situation: "posting short videos three times a week",
        scenario:
          "Sofia batches all her filming into one Saturday block and spreads editing over three 45-minute weekday blocks. The hours bank on her goal shows how much time the channel really takes each month, which helps her decide what to cut.",
      },
    ],
    faq: [
      {
        q: "Does Perseveo post to YouTube, Instagram or TikTok for me?",
        a: "No. Perseveo plans and protects the time to make your content; it doesn’t connect to social platforms or publish anything. You publish as usual and tick off the task.",
      },
      {
        q: "How do I set up a batching schedule?",
        a: "Create one project for your channel and add a time block for each stage, each with its own label, days and times. Blocks can repeat on days of the week or on dates of the month, such as a planning session on the 1st.",
      },
      {
        q: "Can I run two channels, or a channel and client work?",
        a: "Yes, with Perseveo Plus. Give each one its own project. Perseveo checks their blocks for overlaps, and the Week tab shows each project in its own colour. The free plan covers one project.",
      },
      {
        q: "What if I miss an editing session right before an upload?",
        a: "Perseveo offers to move it to one of the free slots left this week, to do 10 minutes now, or to let it go. Nothing is marked as missed and there is no streak to lose.",
      },
      { q: "Is the app free for creators?", a: FREE_ANSWER },
    ],
    cta: {
      heading: "Book this week’s scripting, filming and editing.",
      body: "Free on iPhone, iPad and Android. Set up your channel goal in a few minutes.",
    },
  },

  /* ------------------------------------------------------------------ */
  {
    slug: "learning-an-instrument",
    label: "Learning an instrument",
    teaser: "Short daily practice blocks and a focus timer for each session.",
    title: "Music practice planner: a routine you’ll keep",
    description:
      "Short daily practice blocks, a focus timer for each session and a goal like ‘play the piece by June’. A free music practice planner for keeping a routine.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Perseveo for learning an instrument",
      heading: "Music practice planner: a practice routine you actually keep",
      lead: "Pick the piece or exam you are working toward and a date. Perseveo books short practice blocks into your days, reminds you when it is time to pick up the instrument and times each session.",
    },
    problem: {
      heading: "Practice works best little and often, which is the hardest kind to keep up.",
      paragraphs: [
        "Teachers say it again and again: twenty focused minutes a day beats two hours on a Sunday. The trouble is that twenty minutes is very easy to skip. There is always a reason to practise later, and later often means not today.",
        "Without a goal, practice drifts too. You play the parts you already know, noodle for a while and stop. Working toward something specific with a date, a grade exam, a recital or a song for a friend’s wedding, gives every session a job.",
        "And after a few missed days it is tempting to feel the routine is broken and quit. Progress on an instrument doesn’t reset because you skipped Tuesday. A practice routine app shouldn’t act as if it does.",
      ],
    },
    helps: {
      heading: "How Perseveo builds a practice routine",
      points: [
        {
          title: "A goal with a date",
          body: "‘Play Clair de Lune by 1 June’ or ‘Grade 4 guitar exam, 14 March’. The guided setup asks when you can practise and what usually gets in the way, then books your first week.",
        },
        {
          title: "Short, regular practice blocks",
          body: "Book 20 or 30 minutes on the days that suit you, at a set time such as straight after dinner. Blocks repeat every week until you change them, and Perseveo won’t save one that overlaps another of your blocks.",
        },
        {
          title: "A reminder, then a timer",
          body: "A heads-up 15 minutes before tells you to tune up; at the start, Start focus opens the timer. Set the work and break lengths that suit you in Settings, such as 25 minutes on and 5 off, or a break of zero for a single plain timer.",
        },
        {
          title: "Habits for scales and listening",
          body: "Link small habits to the goal, such as ‘Scales, 5 minutes’ every day or ‘Listen to the piece once’ on weekdays, each with its own reminder time, and check them off from the Today tab.",
        },
        {
          title: "Progress toward the date",
          body: "The goal screen shows the days left, how many of the planned practice sessions you have done and the hours so far. A missed day doesn’t take anything away.",
        },
        {
          title: "Missed a day? Try 10 minutes",
          body: "When a block goes by, Perseveo asks what would help: move it, do 10 minutes now, or let it go. Ten minutes at the instrument beats none.",
        },
      ],
    },
    exampleWeek: {
      heading: "An example week: an adult beginner preparing a recital piece",
      intro:
        "An adult learner with piano lessons on Saturday mornings, practising for a student recital on 7 June. Short blocks on weekdays and a longer one at the weekend, about three hours in total.",
      days: [
        { day: "Monday", plan: "19:30–19:55 · Hands separately, bars 1–16" },
        { day: "Tuesday", plan: "19:30–19:55 · Hands together, slowly, with the metronome" },
        { day: "Wednesday", plan: "No block: choir rehearsal" },
        { day: "Thursday", plan: "07:00–07:20 · Scales and the tricky left-hand run" },
        { day: "Friday", plan: "19:30–19:55 · Play through the first page and record it" },
        { day: "Saturday", plan: "Lesson at 11:00; 15:00–16:00 · Work on what the teacher marked" },
        { day: "Sunday", plan: "18:00–18:30 · Slow play-through, then listen back to Friday’s recording" },
      ],
      note: "A daily ‘Listen to the recital piece once’ habit at 08:00 sits under the same goal.",
    },
    stories: [
      {
        name: "Clara",
        situation: "an adult beginner on piano",
        scenario:
          "Clara books 25 minutes every weekday evening at 19:30, straight after dinner. The reminder at 19:15 is her cue to clear the piano stool, and when a late meeting takes Tuesday’s slot she does 10 minutes before bed instead of skipping the day.",
      },
      {
        name: "Sam",
        situation: "preparing for a Grade 5 violin exam",
        scenario:
          "Sam sets the exam date as his goal and books six short blocks a week around school. Before each lesson he looks at the goal screen, which shows how many of the planned sessions he has done and how many days are left.",
      },
      {
        name: "Ravi",
        situation: "learning guitar for a friend’s wedding",
        scenario:
          "Ravi has four months to learn three songs. He books 20-minute blocks on four days a week and links a daily habit to practise chord changes for five minutes, so even the busy days get a little guitar.",
      },
    ],
    faq: [
      {
        q: "Does Perseveo have a metronome or tuner?",
        a: "No. Perseveo plans and times your practice. Keep using your usual metronome, tuner or recording app alongside it.",
      },
      {
        q: "How long should my practice blocks be?",
        a: "Many learners do well with 15 to 30 minutes on most days and one longer session a week. Blocks can be any length within a day, and the focus timer’s work length can be anywhere from 10 to 120 minutes, with breaks from 0 to 30.",
      },
      {
        q: "Can I plan practice for two instruments?",
        a: "Yes, with Perseveo Plus. Make a project for each instrument, each with its own goal and blocks. Perseveo checks their blocks for overlaps. The free plan covers one project.",
      },
      {
        q: "Will missing a day break my streak?",
        a: "Practice blocks have no streak. A missed block can be moved, swapped for 10 minutes now or let go, and your progress toward the date never resets. Habits do show a streak on their own details screen, if you like that.",
      },
      { q: "Is this practice routine app free?", a: FREE_ANSWER },
    ],
    cta: {
      heading: "Pick your piece. Book tomorrow’s practice.",
      body: "Free on iPhone, iPad and Android. The guided setup takes a few minutes.",
    },
  },

  /* ------------------------------------------------------------------ */
  {
    slug: "multiple-projects",
    label: "Multiple projects",
    teaser: "Give each project its own goal and weekly blocks checked for clashes.",
    title: "Time blocking for multiple projects: split focus",
    description:
      "Give each project its own goal and weekly blocks checked for clashes, and always know what to work on next. Time blocking for people with several projects.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Perseveo for multiple projects",
      heading: "Time blocking for multiple projects: split your focus without losing any",
      lead: "A thesis, a freelance client and a language course. Or a house move, a small business and a marathon. Perseveo gives each project its own goal and booked blocks, stops them colliding and shows you what comes next.",
    },
    problem: {
      heading: "When everything matters, the loudest project wins.",
      paragraphs: [
        "Juggling several projects rarely fails because you work too little. It fails because each day goes to whichever project feels most urgent, usually the one due this week or the person who emailed last. The quiet, important project with a date three months away gets nothing until it suddenly becomes urgent too.",
        "Switching costs focus as well. Each change of project needs a warm-up: finding where you left off and loading the details back into your head. Mix three projects into one afternoon and you can be busy all day with little to show for any of them.",
        "The usual advice on how to split focus between projects is simple: decide in advance how much of the week each project gets, give each one its own blocks and protect them. The hard part is keeping that split once the week starts.",
      ],
    },
    helps: {
      heading: "How Perseveo splits your week between projects",
      points: [
        {
          title: "One goal per project",
          body: "Each project has a goal with a date, such as ‘Submit thesis, 15 May’ or ‘Client site live, 28 February’, plus its own plan tasks. Run the guided setup for each project, or add one with just a name.",
        },
        {
          title: "Weekly blocks checked for clashes",
          body: "Every project has its own time blocks. When you add one, Perseveo shows live which existing blocks it would overlap, across every project, and won’t save a clash. The guided setup warns you about a clash instead, so you can choose another time. Your split stays honest.",
        },
        {
          title: "A week you can read at a glance",
          body: "The Week tab lays out every block of every project in its project’s colour, with goal deadlines flagged in the day headers. You can see at once whether the thesis really gets the hours you meant to give it.",
        },
        {
          title: "A clear ‘what now’",
          body: "The Today tab shows your next block with a Start focus button, the tasks due today across your goals and the countdown to your three soonest dates. The reminders 15 minutes before and at the start are titled with the block’s label or the project’s name.",
        },
        {
          title: "Progress per project, not just activity",
          body: "Each goal tracks its own sessions done of those planned and the hours put in. If one project stalls while the others climb, the goal screen shows it before the deadline does.",
        },
        {
          title: "Recovery without reshuffling everything",
          body: "If a block slips, move just that session to a free slot this week, do 10 minutes now, or let it go. The other projects’ blocks stay where they are.",
        },
        {
          title: "Several projects come with Perseveo Plus",
          body: "The free plan covers one project. Plus unlocks unlimited projects, removes the ads and adds the home-screen widgets, for $2.99 a month or $29.99 a year. Both start with a 2-week free trial, so you can split a real week between your projects before you pay.",
        },
      ],
    },
    exampleWeek: {
      heading: "An example week: a thesis, a client and a course",
      intro:
        "A master’s student finishing a thesis by 15 May, designing for one freelance client and taking an evening Spanish course. Three projects on Perseveo Plus, three colours, no overlaps.",
      days: [
        { day: "Monday", plan: "09:00–12:00 · Thesis: chapter 3 · 14:00–17:00 · Client: homepage designs" },
        { day: "Tuesday", plan: "09:00–12:00 · Thesis: data analysis · 18:30–19:15 · Spanish: homework" },
        { day: "Wednesday", plan: "09:00–13:00 · Client: revisions and the weekly call" },
        { day: "Thursday", plan: "09:00–12:00 · Thesis: chapter 3 · 18:30–19:15 · Spanish: vocabulary" },
        { day: "Friday", plan: "09:00–11:00 · Thesis: supervisor’s notes · 11:30–13:00 · Client: invoices and email" },
        { day: "Saturday", plan: "10:00–10:45 · Spanish: listening practice" },
        { day: "Sunday", plan: "No block: rest" },
      ],
      note: "About 11 hours for the thesis, 8½ for the client and just over 2 for Spanish. The thesis gets the mornings, when focus is freshest; the client gets afternoons and Wednesday.",
    },
    stories: [
      {
        name: "Elena",
        situation: "a master’s student with a freelance client",
        scenario:
          "Elena runs her thesis and her client work as two projects on Perseveo Plus. She gives the thesis every weekday morning and the client three afternoons. When she tries to add a client block over Thursday’s thesis time, Perseveo shows the clash and won’t save it, so she picks another slot instead of quietly giving the thesis up.",
      },
      {
        name: "Kwame",
        situation: "renovating a kitchen while taking an evening course",
        scenario:
          "Kwame keeps the renovation and his accounting course as separate projects on Perseveo Plus, in different colours. The Today tab shows the course exam is 40 days away and the kitchen deadline 65, which settles which one gets Saturday morning.",
      },
      {
        name: "Hannah",
        situation: "a researcher with three papers in progress",
        scenario:
          "Hannah uses Perseveo Plus to make a project for each paper, each with its own submission date and two half-day blocks a week. The hours bank on each goal shows when one paper has quietly been getting less than its share.",
      },
    ],
    faq: [
      {
        q: "How should I split my focus between projects?",
        a: "Start from the dates and the effort: a project that is due sooner or needs more work gets more blocks. Prefer a few longer blocks per project to many short ones, to cut down on switching. Check the Week tab after a week or two and adjust.",
      },
      {
        q: "Can two goals share a project?",
        a: "Yes. Goals in the same project share its blocks, and each goal tracks its own progress from the day you created it to its date.",
      },
      {
        q: "Do the reminders tell me which project is next?",
        a: "Yes. The reminder at the start of a block is titled with the block’s label, or with the project’s name when the block has no label.",
      },
      {
        q: "Can I pause a project without losing it?",
        a: "Yes. Archive it from the project card. Its goals and history stay, its reminders stop, and its blocks still hold their times, so delete a block if you want that time back for another project.",
      },
      {
        q: "Is Perseveo free?",
        a: `There's a free plan with one project and the full set of features, with a few small banner ads. Planning several projects, as on this page, needs Perseveo Plus. ${PLANS}`,
      },
    ],
    cta: {
      heading: "Give every project its own time.",
      body: "Set up your first project free in a few minutes, then add the rest with Perseveo Plus. It starts with a 2-week free trial.",
    },
  },

  /* ------------------------------------------------------------------ */
  {
    slug: "entrepreneurs",
    label: "Entrepreneurs",
    teaser: "Protect time for sales, building and admin, with a nudge as each block starts.",
    title: "Focus app for entrepreneurs: sales, build, admin",
    description:
      "Protect time for sales, building and admin, get a nudge as each block starts, and recover fast when the day blows up. Time blocking for founders, free.",
    lastModified: "2026-12-27",
    hero: {
      eyebrow: "Perseveo for entrepreneurs",
      heading: "A focus app for entrepreneurs: protect time for sales, building and admin",
      lead: "When you run the business, every hour has three claims on it. Perseveo books each kind of work its own blocks, nudges you as each one starts and helps you rebuild the plan when a fire takes the afternoon.",
    },
    problem: {
      heading: "Founders don’t lack hours. They lack hours nobody else can take.",
      paragraphs: [
        "As a founder you are the salesperson, the builder and the back office at once. Each needs a different kind of attention: sales needs energy and follow-up, building needs long stretches without interruption, and admin needs a regular slot before it piles up. Mix them all into the same day and each gets the worst version of you.",
        "Usually the reactive work wins. Customer emails, a supplier problem, someone asking for ‘a quick call’. Building gets pushed into late nights, outreach happens when you remember, and the quarterly tax return turns into an emergency every time.",
        "Time blocking for founders means deciding which part of the business gets which hours, defending that decision on the days it is inconvenient, and recovering quickly on the days you can’t.",
      ],
    },
    helps: {
      heading: "How Perseveo protects each part of the business",
      points: [
        {
          title: "Blocks for each area of the business",
          body: "With Perseveo Plus, make a project for each area, such as Sales, Product and Admin, each in its own colour. On the free plan, keep one project and give each block a label instead. Every block gets days and times, and Perseveo won’t save one that overlaps another, so a sales block can’t quietly eat your building time.",
        },
        {
          title: "Goals with real dates",
          body: "Give each area a goal with a deadline: ‘Book 15 demos by 31 March’, ‘Ship v2 by 1 May’, ‘Q1 tax return filed by 30 April’. Reminders arrive three days before, the day before and on the morning of each date.",
        },
        {
          title: "A reminder at the start of each block",
          body: "A heads-up 15 minutes before lets you wrap up the call you are on. At the start, a notification titled with the block’s name carries a Start focus button, so switching from the inbox to building takes one tap.",
        },
        {
          title: "Recurring admin on fixed dates",
          body: "Blocks can repeat on dates of the month as well as days of the week, so invoicing can sit on the 1st and the 15th without you having to remember it.",
        },
        {
          title: "A focus timer for deep work",
          body: "Building blocks run as work and break cycles you choose, from 10 to 120 minutes of work. On Android it can switch on Do Not Disturb for the session; on iPhone, a Shortcuts guide sets up one shortcut that starts the timer and turns on a Focus mode.",
        },
        {
          title: "Recovery when the day blows up",
          body: "A server goes down, a customer escalates, a meeting appears. When a block passes without you, the next app open offers to move it to a free slot this week, do 10 minutes now, or let it go. If an area keeps slipping, Perseveo suggests a lighter plan rather than more reminders.",
        },
      ],
    },
    exampleWeek: {
      heading: "An example week: a solo founder of a small software business",
      intro:
        "A founder selling booking software to dental clinics, handling sales and product herself. Mornings for building, afternoons for sales, admin in short fixed slots.",
      days: [
        { day: "Monday", plan: "08:30–11:30 · Product: build the reminders feature · 14:00–16:00 · Sales: outreach to 20 clinics" },
        { day: "Tuesday", plan: "08:30–11:30 · Product: build · 15:00–16:00 · Sales: follow-ups" },
        { day: "Wednesday", plan: "09:00–12:00 · Sales: demo calls · 14:00–15:00 · Admin: inbox and bookkeeping" },
        { day: "Thursday", plan: "08:30–11:30 · Product: build and test · 14:00–16:00 · Sales: outreach" },
        { day: "Friday", plan: "09:00–11:00 · Product: release and changelog · 11:30–12:30 · Admin: next week’s plan" },
        { day: "Saturday", plan: "No block" },
        { day: "Sunday", plan: "No block" },
      ],
      note: "About 11 hours of building, 8 of sales and 2 of admin, plus an invoicing block from 16:30 to 17:30 on the 1st and the 15th of every month. The gaps are deliberate: they absorb the calls that can’t wait.",
    },
    stories: [
      {
        name: "Nadia",
        situation: "solo founder of a small software business",
        scenario:
          "Nadia keeps three projects on Perseveo Plus, Product, Sales and Admin, in three colours. When a customer outage swallows Tuesday morning, she moves the build session to Friday afternoon instead of coding at midnight, and her sales blocks stay untouched.",
      },
      {
        name: "Luca",
        situation: "running a small coffee roastery",
        scenario:
          "Luca books admin blocks on the 1st and the 15th of each month for invoices and supplier orders, and two afternoon blocks a week for calling cafés. The reminder 15 minutes before each sales block gets him off the roasting floor in time.",
      },
      {
        name: "Grace",
        situation: "co-founder of a two-person design studio",
        scenario:
          "Grace protects Monday and Thursday mornings for client work and Wednesday afternoons for new business. Her goal for new proposals shows how many of the planned sales sessions she has really kept, which makes the Wednesday block hard to cancel.",
      },
    ],
    faq: [
      {
        q: "What is a good way to time block as a founder?",
        a: "Group work by the attention it needs. Put building where you have the most energy and the fewest interruptions, often mornings; sales where people answer, often afternoons; and admin in short, fixed slots. Then let Perseveo book those blocks and remind you as each one starts.",
      },
      {
        q: "Does Perseveo replace my calendar?",
        a: "No. Perseveo plans your own focus time: goals, weekly blocks, reminders and the focus timer. Keep your calendar for meetings with other people.",
      },
      {
        q: "Does it work across my phone and tablet?",
        a: "Yes. Sign in on iPhone, iPad or Android and your projects, blocks and focus sessions sync in the background. It also works offline.",
      },
      {
        q: "What happens when an emergency takes the whole day?",
        a: "Nothing is marked as failed. Each block that went by can be moved to a free slot this week, swapped for 10 minutes now or let go. After two sessions of a project slip in a row, Perseveo offers a lighter plan from tomorrow on.",
      },
      {
        q: "Is this focus app free for entrepreneurs?",
        a: `There's a free plan with one project and the full set of features, with a few small banner ads. A separate project for each area of the business needs Perseveo Plus. ${PLANS}`,
      },
    ],
    cta: {
      heading: "Protect tomorrow morning for building.",
      body: "Free to start on iPhone, iPad and Android. Set up your first area of the business in a few minutes, and try Perseveo Plus free for 2 weeks when you want one for each area.",
    },
  },
];

export function getForPage(slug: string): ForPage | undefined {
  return FOR_PAGES.find((p) => p.slug === slug);
}

export function forPath(slug: string): string {
  return `/for/${slug}`;
}
