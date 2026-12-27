import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { StickyInstallBar } from "@/components/StickyInstallBar";
import { BandStoreCta, HeroStoreCta } from "@/components/StoreCta";
import { COMPARE_PAGES, comparePath } from "@/lib/content/compare";
import { FOR_PAGES, forPath } from "@/lib/content/for";
import { homeJsonLd, jsonLdString } from "@/lib/jsonld";
import { FAQ, FEATURES, SCREEN, STEPS, TRUST } from "@/lib/landing";
import { HOME_DESCRIPTION, HOME_TITLE, pageMetadata } from "@/lib/site";
import { STORES } from "@/lib/stores";

export const metadata: Metadata = pageMetadata({
  title: HOME_TITLE,
  absoluteTitle: true,
  description: HOME_DESCRIPTION,
  path: "/",
});

/*
  The landing page, from the design "Perseveo landing page.html" (Drive:
  Work/projects/Perseveo/web), desktop 1440 and phone 390 boards. Copy
  lives in lib/landing.ts; store links in lib/stores.ts.
*/
export default function Home() {
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: jsonLdString(homeJsonLd()) }} />
      <main id="main" className="landing">
        {/* HERO */}
        <section id="top" className="hero-section" aria-labelledby="hero-title">
          <div className="hero-copy">
            <p className="eyebrow-chip">Goal planner · Focus timer · Habits</p>
            <h1 id="hero-title">Finish the goal you keep putting off.</h1>
            <p className="hero-lead wide-only">
              Perseveo turns one goal into a plan and books your first week in a few minutes. A nudge
              before each block, a focus timer when it starts, and a kind way back when plans change.
            </p>
            <p className="hero-lead phone-only">
              One goal, a booked week, a nudge before each block and a focus timer when it starts.
            </p>
            <HeroStoreCta />
            <ul className="hero-ticks">
              <li>Free, with a few small ads</li>
              <li>iPhone, iPad &amp; Android</li>
              <li>Works offline</li>
            </ul>
          </div>
          <div className="hero-art">
            <div className="hero-sun" aria-hidden="true" />
            <div className="phone phone-hero">
              <Image
                src="/screens/today.webp"
                alt="Perseveo Today screen: the next work block with a Start focus button and today's habits"
                width={SCREEN.width}
                height={SCREEN.height}
                sizes="(max-width: 767px) 232px, 296px"
                quality={60}
                preload
              />
            </div>
            <div className="hero-toast" aria-hidden="true">
              <span className="toast-icon">
                <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                  <path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9" />
                  <path d="M10.3 21a1.9 1.9 0 0 0 3.4 0" />
                </svg>
              </span>
              <span>
                <strong>In 15 min:</strong> Edit episodes · 13:00
              </span>
            </div>
          </div>
        </section>

        {/* PROBLEM */}
        <section className="problem" aria-labelledby="problem-title">
          <h2 id="problem-title">Most planners count what you missed. Perseveo plans around it.</h2>
          <p>
            To-do lists collect wishes. Streak apps punish one bad day. Perseveo puts real time on your
            calendar for one goal, gets you started when that time comes, and helps you recover when
            life gets in the way.
          </p>
        </section>

        {/* HOW IT WORKS */}
        <section id="how" className="how" aria-labelledby="how-title">
          <h2 id="how-title">How it works</h2>
          <ol className="steps">
            {STEPS.map((s, i) => (
              <li key={s.title} className={`step step-${i + 1}`}>
                <span className="step-number" aria-hidden="true">
                  {i + 1}
                </span>
                <div>
                  <h3>{s.title}</h3>
                  <p className="wide-only">{s.body}</p>
                  <p className="phone-only">{s.short}</p>
                </div>
              </li>
            ))}
          </ol>
        </section>

        {/* FEATURES */}
        <section id="features" className="features-band" aria-labelledby="features-title">
          <h2 id="features-title" className="visually-hidden">
            Features
          </h2>
          <div className="feature-list">
            {FEATURES.map((f, i) => (
              <article key={f.id} id={f.id} className={`feature${i % 2 ? " flip" : ""}`}>
                <div className="feature-copy">
                  <p className="eyebrow">{f.eyebrow}</p>
                  <h3>{f.title}</h3>
                  <p className="feature-body">{f.body}</p>
                </div>
                <div className="phone phone-feature">
                  <Image src={f.image.src} alt={f.image.alt} width={SCREEN.width} height={SCREEN.height} sizes="260px" />
                </div>
              </article>
            ))}
          </div>
        </section>

        {/* TRUST */}
        <section className="trust" aria-labelledby="trust-title">
          <h2 id="trust-title" className="visually-hidden">
            Your data and your choices
          </h2>
          <div className="trust-grid">
            {TRUST.map((t) => (
              <div key={t.title}>
                <h3>{t.title}</h3>
                <p>{t.body}</p>
              </div>
            ))}
            <div>
              <h3>You’re in control</h3>
              <p>
                Export your data, or <Link href="/delete-account">delete your account</Link> any time.
              </p>
            </div>
          </div>
        </section>

        {/* PERSEVEO FOR… (lib/content/for.ts, lib/content/compare.ts) */}
        <section className="for-links" aria-labelledby="for-title">
          <h2 id="for-title">Perseveo for…</h2>
          <ul className="for-list">
            {FOR_PAGES.map((p) => (
              <li key={p.slug}>
                <Link href={forPath(p.slug)}>{p.label}</Link>
              </li>
            ))}
          </ul>
          {COMPARE_PAGES.map((p) => (
            <p key={p.slug} className="for-compare">
              Weighing up apps? <Link href={comparePath(p.slug)}>{p.label}</Link>
            </p>
          ))}
        </section>

        {/* FAQ */}
        <section id="faq" className="faq" aria-labelledby="faq-title">
          <h2 id="faq-title">Questions</h2>
          <div className="faq-list">
            {FAQ.map((f, i) => (
              <details key={f.q} open={i === 0}>
                <summary>{f.q}</summary>
                <p>{f.a}</p>
              </details>
            ))}
          </div>
        </section>

        {/* FINAL CTA */}
        <section className="final-cta" aria-labelledby="final-title">
          <div className="final-card">
            <h2 id="final-title">Pick one goal. Book the first week tonight.</h2>
            <p>Free on iPhone, iPad and Android. Setup takes a few minutes.</p>
            <BandStoreCta />
          </div>
        </section>
      </main>
      <StickyInstallBar stores={STORES} />
    </>
  );
}
