import type { Metadata } from "next";
import Link from "next/link";
import { Mark } from "@/components/Mark";
import { openGraph, TAGLINE } from "@/lib/site";

const TITLE = `Perseveo · ${TAGLINE}`;
const DESCRIPTION =
  "Perseveo helps you finish one goal: a guided setup books your work blocks, a reminder and a focus timer get you started, and the plan bends when life happens. Free for iOS and Android.";

export const metadata: Metadata = {
  title: { absolute: TITLE },
  description: DESCRIPTION,
  alternates: { canonical: "/" },
  openGraph: openGraph(TITLE, DESCRIPTION, "/"),
};

const FEATURES: { icon: string; title: string; body: string }[] = [
  {
    icon: "🧭",
    title: "Set up your goal in a few minutes",
    body: "Say what you want to finish and by when, pick your days and times, and leave with your first week booked.",
  },
  {
    icon: "🔔",
    title: "A nudge, then Start focus",
    body: "A reminder 15 minutes before each block, and a Start focus button when it begins.",
  },
  {
    icon: "⏱️",
    title: "A focus timer with breaks",
    body: "Work and break phases that keep running when the app is closed. See every block of your week at a glance.",
  },
  {
    icon: "🌱",
    title: "Plans change, and that’s fine",
    body: "Missed a block? Move it, do 10 minutes now, or let it go. No streak to lose.",
  },
  {
    icon: "✅",
    title: "Habits that serve your goal",
    body: "Link small habits to your goal, check them off on Today, and export your plan whenever you like.",
  },
];

export default function Home() {
  return (
    <div className="shell">
      <main className="card landing grape">
        <div className="hero">
          <Mark size={120} />
          <h1>Perseveo</h1>
          <p className="tagline">{TAGLINE}</p>
        </div>

        <ul className="features">
          {FEATURES.map((f) => (
            <li key={f.title}>
              <span className="feature-icon" aria-hidden="true">{f.icon}</span>
              <div>
                <h2>{f.title}</h2>
                <p>{f.body}</p>
              </div>
            </li>
          ))}
        </ul>

        <p className="free-line">
          Perseveo is <strong>free</strong>, with a few small ads.
        </p>

        {/*
          Store badges: add them here once the listings are live, e.g.
          <a href="https://apps.apple.com/app/idXXXXXXXXXX">App Store badge</a>
          <a href="https://play.google.com/store/apps/details?id=com.vvs.habitquest">Google Play badge</a>
        */}

        <div className="actions">
          <Link className="pill" href="/support">Support</Link>
          <Link className="pill quiet" href="/privacy">Privacy policy</Link>
          <Link className="pill quiet" href="/delete-account">Delete account</Link>
        </div>
      </main>
    </div>
  );
}
