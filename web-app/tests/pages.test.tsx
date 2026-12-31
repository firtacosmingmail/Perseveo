import { render, screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";
import Home, { metadata as homeMetadata } from "@/app/page";
import SupportPage, { metadata as supportMetadata } from "@/app/support/page";
import TermsPage, { metadata as termsMetadata } from "@/app/terms/page";
import PrivacyPage from "@/app/privacy/page";
import DeleteAccountPage from "@/app/delete-account/page";
import { SiteFooter } from "@/components/SiteFooter";
import { SiteHeader } from "@/components/SiteHeader";
import { TERMS_EFFECTIVE_DATE } from "@/lib/site";

function link(name: RegExp, root: HTMLElement = document.body) {
  return within(root).getByRole("link", { name });
}

describe("Home (landing page)", () => {
  it("has one h1 with the outcome headline and the design's sections", () => {
    render(<Home />);
    const h1s = screen.getAllByRole("heading", { level: 1 });
    expect(h1s).toHaveLength(1);
    expect(h1s[0]).toHaveTextContent("Finish the goal you keep putting off.");
    for (const name of [
      /most planners count what you missed/i,
      /^how it works$/i,
      /^features$/i,
      /^questions$/i,
      /pick one goal\. book the first week tonight\./i,
    ]) {
      expect(screen.getByRole("heading", { level: 2, name })).toBeInTheDocument();
    }
    for (const name of [
      /set up in a few minutes/i,
      /get nudged, then focus/i,
      /bend, don.t break/i,
      /work and breaks, built into every block/i,
      /your week, booked for what matters/i,
      /a kind way back when life happens/i,
      /small habits that move the big goal/i,
      /offline-first/i,
      /you.re in control/i,
    ]) {
      expect(screen.getByRole("heading", { level: 3, name })).toBeInTheDocument();
    }
  });

  it("never skips a heading level", () => {
    const { container } = render(<Home />);
    const levels = [...container.querySelectorAll("h1,h2,h3,h4,h5,h6")].map((h) => Number(h.tagName[1]));
    for (let i = 1; i < levels.length; i++) {
      expect(levels[i] - levels[i - 1]).toBeLessThanOrEqual(1);
    }
  });

  it("states the facts: two plans, devices, offline; no ratings or testimonials", () => {
    render(<Home />);
    expect(screen.getByText("Free plan, or Plus with no ads")).toBeInTheDocument();
    expect(screen.getByText("iPhone, iPad & Android")).toBeInTheDocument();
    expect(screen.getByText("Works offline")).toBeInTheDocument();
    const text = screen.getByRole("main").textContent ?? "";
    expect(text).not.toMatch(/★|\[|rating|testimonial|\bAI\b|\bpro\b|one-time|founding|free with ads/i);
    expect(text).not.toMatch(/19\.99/);
  });

  it("shows the Plans section: Free and Plus cards, prices, the trial line and store badges", () => {
    render(<Home />);
    const section = screen.getByRole("region", { name: /^plans$/i });
    expect(section).toHaveAttribute("id", "plans");
    const s = within(section);
    const free = s.getByRole("article", { name: /^free$/i });
    const plus = s.getByRole("article", { name: /^perseveo plus$/i });
    for (const f of [/^one project$/i, /reminders and the focus timer/i, /week view and habits/i, /small ads, never on the timer/i]) {
      expect(within(free).getByText(f)).toBeInTheDocument();
    }
    for (const f of [/^unlimited projects$/i, /^no ads$/i, /^all home-screen widgets$/i, /pomodoro widget/i]) {
      expect(within(plus).getByText(f)).toBeInTheDocument();
    }
    expect(within(plus).getByText("from $2.99 / €2.99 a month")).toBeInTheDocument();
    expect(within(plus).getByText("or $29.99 / €29.99 a year")).toBeInTheDocument();
    expect(
      s.getByText("Both Plus plans start with a 2-week free trial. Cancel any time in the App Store or Google Play."),
    ).toBeInTheDocument();
    expect(s.getByText(/prices may vary by country or region; the store shows your price/i)).toBeInTheDocument();
    const ios = s.getByRole("link", { name: "Download on the App Store" });
    const play = s.getByRole("link", { name: "Get it on Google Play" });
    expect(ios.closest("[data-analytics-placement]")).toHaveAttribute("data-analytics-placement", "pricing");
    expect(play.closest("[data-analytics-placement]")).toHaveAttribute("data-analytics-placement", "pricing");
  });

  it("gives every screenshot a descriptive alt and lazy-loads all but the hero", () => {
    render(<Home />);
    const imgs = screen
      .getAllByRole("img")
      .filter((i) => i.tagName === "IMG" && !i.closest(".store-badge"));
    expect(imgs.length).toBe(5);
    for (const img of imgs) {
      expect(img.getAttribute("alt")!.length).toBeGreaterThan(10);
      expect(img).toHaveAttribute("width");
      expect(img).toHaveAttribute("height");
    }
    const hero = screen.getByAltText(/today screen/i);
    expect(hero).not.toHaveAttribute("loading", "lazy");
    for (const img of imgs.filter((i) => i !== hero)) {
      expect(img).toHaveAttribute("loading", "lazy");
    }
  });

  it("shows the official store badges in the hero, the plans and the closing band", () => {
    render(<Home />);
    const ios = screen.getAllByRole("link", { name: "Download on the App Store" });
    const play = screen.getAllByRole("link", { name: "Get it on Google Play" });
    expect(ios).toHaveLength(3);
    expect(play).toHaveLength(3);
    for (const a of ios) expect(a).toHaveAttribute("href", "https://apps.apple.com/app/perseveo/id6840350118");
    for (const a of play) expect(a).toHaveAttribute("href", "https://play.google.com/store/apps/details?id=ro.csm.perseveo");
    expect(ios.map((a) => a.closest("[data-analytics-placement]")?.getAttribute("data-analytics-placement"))).toEqual([
      "hero",
      "pricing",
      "band",
    ]);
    // The hero badges are above the fold.
    const heroImgs = document.querySelectorAll("#get img");
    expect(heroImgs).toHaveLength(2);
    for (const img of heroImgs) expect(img).not.toHaveAttribute("loading", "lazy");
    expect(screen.queryByText(/coming soon/i)).toBeNull();
    expect(screen.queryByRole("link", { name: /email me when it.s out/i })).toBeNull();
  });

  it("answers the FAQ, first question open", () => {
    const { container } = render(<Home />);
    const details = container.querySelectorAll("#faq details");
    expect(details).toHaveLength(6);
    expect(details[0]).toHaveAttribute("open");
    expect(screen.getByText("Is Perseveo free?")).toBeInTheDocument();
    expect(screen.getByText(/the free plan gives you one project and the whole loop/i)).toBeInTheDocument();
    expect(screen.getByText("How much is Perseveo Plus?")).toBeInTheDocument();
    expect(screen.getByText(/from \$2\.99 \/ €2\.99 a month or \$29\.99 \/ €29\.99 a year/i)).toBeInTheDocument();
  });

  it("links to account deletion from the trust row", () => {
    render(<Home />);
    expect(link(/^delete your account$/i)).toHaveAttribute("href", "/delete-account");
  });

  it("embeds JSON-LD for the app, the publisher, the site and the FAQ", () => {
    const { container } = render(<Home />);
    const script = container.querySelector('script[type="application/ld+json"]');
    const data = JSON.parse(script!.textContent!);
    const types = data["@graph"].map((n: { "@type": string }) => n["@type"]);
    expect(types).toEqual(["Organization", "WebSite", "MobileApplication", "FAQPage"]);
  });

  it("has a search-friendly title, description, canonical URL, Open Graph and Twitter card", () => {
    expect(homeMetadata.title).toEqual({ absolute: "Perseveo — Goal Planner & Focus Timer for iPhone and Android" });
    expect((homeMetadata.title as { absolute: string }).absolute.length).toBeLessThanOrEqual(60);
    expect(String(homeMetadata.description).length).toBeLessThanOrEqual(155);
    expect(homeMetadata.alternates).toEqual({ canonical: "https://perseveo.csmf.ro/" });
    expect(homeMetadata.openGraph).toMatchObject({
      url: "/",
      images: [expect.objectContaining({ url: "/og-image.png", width: 1200, height: 630 })],
    });
    expect(homeMetadata.twitter).toMatchObject({ card: "summary_large_image" });
  });
});

describe("SiteHeader", () => {
  it("links home and to the landing's sections, with a no-JS phone menu", () => {
    render(<SiteHeader />);
    expect(link(/perseveo home/i)).toHaveAttribute("href", "/");
    const main = screen.getByRole("navigation", { name: "Main" });
    expect(link(/how it works/i, main)).toHaveAttribute("href", "/#how");
    expect(link(/features/i, main)).toHaveAttribute("href", "/#features");
    expect(link(/^plans$/i, main)).toHaveAttribute("href", "/#plans");
    expect(link(/faq/i, main)).toHaveAttribute("href", "/#faq");
    expect(link(/get the app/i, main)).toHaveAttribute("href", "/#get");
    expect(screen.getByLabelText("Open menu").tagName).toBe("SUMMARY");
  });

  it("links to the 'Who it's for' section and the comparison page, on desktop and in the phone menu", () => {
    render(<SiteHeader />);
    for (const name of ["Main", "Menu"]) {
      const nav = screen.getByRole("navigation", { name });
      expect(link(/who it.s for/i, nav)).toHaveAttribute("href", "/#who-its-for");
      expect(link(/^compare$/i, nav)).toHaveAttribute("href", "/compare/perseveo-vs-ticktick-vs-timealign");
    }
  });
});

describe("Support page", () => {
  it("shows how to contact us, with a mailto link and the reply time", () => {
    render(<SupportPage />);
    expect(screen.getByRole("heading", { level: 1, name: /perseveo support/i })).toBeInTheDocument();
    const mail = screen.getAllByRole("link", { name: /vvsoftware2022@gmail\.com/i })[0];
    expect(mail.getAttribute("href")).toMatch(/^mailto:vvsoftware2022@gmail\.com/);
    expect(link(/email support/i).getAttribute("href")).toMatch(/^mailto:vvsoftware2022@gmail\.com/);
    expect(screen.getByText(/within a few days/i)).toBeInTheDocument();
  });

  it("has a Get the app section with both official badges", () => {
    render(<SupportPage />);
    expect(screen.getByRole("heading", { level: 2, name: /get the app/i })).toBeInTheDocument();
    const ios = link(/^download on the app store$/i);
    const play = link(/^get it on google play$/i);
    expect(ios).toHaveAttribute("href", "https://apps.apple.com/app/perseveo/id6840350118");
    expect(play).toHaveAttribute("href", "https://play.google.com/store/apps/details?id=ro.csm.perseveo");
    expect(ios.closest("[data-analytics-placement]")).toHaveAttribute("data-analytics-placement", "support");
    expect(screen.queryByText(/coming soon|not yet (available|public)/i)).toBeNull();
  });

  it("answers the FAQ", () => {
    render(<SupportPage />);
    for (const q of [
      /how do i sign in/i,
      /how do reminders work/i,
      /how do i export my plan/i,
      /how do i delete my account/i,
      /hide my email/i,
      /which of my data is synced/i,
    ]) {
      expect(screen.getByRole("heading", { level: 3, name: q })).toBeInTheDocument();
    }
    expect(screen.getAllByText(/alarms & reminders/i).length).toBeGreaterThan(0);
    expect(screen.getByText(/profile → settings → your data → export my plan/i)).toBeInTheDocument();
    expect(link(/perseveo\.csmf\.ro\/delete-account/i)).toHaveAttribute("href", "/delete-account");
    expect(link(/privacy policy/i)).toHaveAttribute("href", "/privacy");
  });

  it("answers the Perseveo Plus questions: what it includes, trial, cancel, restore, when it ends", () => {
    render(<SupportPage />);
    for (const q of [
      /what does perseveo plus include/i,
      /how does the free trial work/i,
      /how do i cancel or manage my subscription/i,
      /new phone.*get plus back/i,
      /what happens to my projects if plus ends/i,
    ]) {
      expect(screen.getByRole("heading", { level: 3, name: q })).toBeInTheDocument();
    }
    const text = screen.getByRole("main").textContent ?? "";
    expect(text).toMatch(/unlimited projects/i);
    expect(text).toMatch(/\$2\.99 \/ €2\.99 a month/);
    expect(text).toMatch(/\$29\.99 \/ €29\.99 a year/);
    expect(text).toMatch(/2-week free trial/);
    expect(text).toMatch(/24 hours before the trial ends/);
    expect(text).toMatch(/Settings → your name → Subscriptions/);
    expect(text).toMatch(/Payments & subscriptions → Subscriptions/);
    expect(text).toMatch(/Restore purchases/);
    expect(text).toMatch(/all your projects stay/i);
    expect(text).toMatch(/can.t add a new project beyond one/i);
    expect(text).toMatch(/deleting your perseveo account doesn.t cancel/i);
  });

  it("has a title, a description and Open Graph tags", () => {
    expect(supportMetadata.title).toBe("Support");
    expect(supportMetadata.description).toMatch(/contact/i);
    expect(supportMetadata.alternates).toEqual({ canonical: "/support" });
    expect(supportMetadata.openGraph).toMatchObject({ url: "/support", title: "Perseveo support" });
    expect(supportMetadata.twitter).toMatchObject({ card: "summary_large_image" });
  });
});

describe("Privacy page", () => {
  it("states that the app does not access the calendar", () => {
    render(<PrivacyPage />);
    expect(screen.getByRole("heading", { level: 2, name: /your calendar/i })).toHaveAttribute("id", "calendar");
    expect(screen.getAllByText(/does not access your (device )?calendar/i).length).toBeGreaterThan(0);
    expect(screen.getByText(/not available yet: calendar sync/i)).toBeInTheDocument();
  });

  it("says what ads track and how to turn it off", () => {
    render(<PrivacyPage />);
    expect(screen.getByRole("heading", { level: 2, name: /what they track and how to turn it off/i })).toHaveAttribute("id", "ads");
    for (const name of [/what the ads may track/i, /personalised and non-personalised ads/i, /how to turn ad tracking off/i]) {
      expect(screen.getByRole("heading", { level: 3, name })).toBeInTheDocument();
    }
    expect(screen.getAllByText(/ad privacy choices/i).length).toBeGreaterThan(0);
    expect(screen.getByText(/privacy & security → tracking/i)).toBeInTheDocument();
    expect(screen.getByText(/delete or reset your advertising id/i)).toBeInTheDocument();
  });

  it("keeps the PostHog sections and links the deletion page", () => {
    render(<PrivacyPage />);
    expect(screen.getByRole("heading", { level: 2, name: /usage analytics and crash reports \(posthog\)/i })).toBeInTheDocument();
    expect(screen.getByRole("heading", { level: 2, name: /this website .* and its analytics/i })).toBeInTheDocument();
    expect(screen.getByRole("heading", { level: 2, name: /deleting your account/i })).toHaveAttribute("id", "delete-account");
    expect(link(/perseveo\.csmf\.ro\/delete-account/i)).toHaveAttribute("href", "/delete-account");
  });

  it("names RevenueCat as the processor for Plus purchases, without card data", () => {
    render(<PrivacyPage />);
    expect(screen.getByRole("heading", { level: 2, name: /perseveo plus purchases \(revenuecat\)/i })).toHaveAttribute(
      "id",
      "purchases",
    );
    const text = screen.getByRole("main").textContent ?? "";
    expect(text).toMatch(/RevenueCat, which acts as our data processor/);
    expect(text).toMatch(/account id/);
    expect(text).toMatch(/never receive or store your payment card details/);
    expect(text).toMatch(/deleting your account does not cancel a perseveo plus subscription/i);
    expect(link(/revenuecat\.com\/privacy/i)).toHaveAttribute("href", "https://www.revenuecat.com/privacy");
  });
});

describe("Terms page", () => {
  it("shows the title, the effective date and the provider", () => {
    render(<TermsPage />);
    expect(screen.getByRole("heading", { level: 1, name: "Terms of Service" })).toBeInTheDocument();
    expect(screen.getByText(`Perseveo · effective ${TERMS_EFFECTIVE_DATE}`)).toBeInTheDocument();
    expect(TERMS_EFFECTIVE_DATE).toBe("31 December 2026");
    expect(screen.getAllByText(/VV Software/).length).toBeGreaterThan(0);
  });

  it("has the key sections", () => {
    render(<TermsPage />);
    for (const h of [
      /accepting these terms/i,
      /the service, and changes/i,
      /^3\. your account$/i,
      /acceptable use/i,
      /your content and your data/i,
      /^6\. plans, ads and subscriptions$/i,
      /additional terms for the ios app \(apple\)/i,
      /your licence to use it/i,
      /third-party services/i,
      /no medical or professional advice/i,
      /disclaimers and limitation of liability/i,
      /deleting your account/i,
      /changes to these terms/i,
      /governing law/i,
      /^15\. contact$/i,
    ]) {
      expect(screen.getByRole("heading", { level: 2, name: h })).toBeInTheDocument();
    }
    expect(screen.getByText(/you must be at least/i, { selector: "p" })).toHaveTextContent(/13 years old/);
    expect(screen.getByText(/third-party beneficiaries/i)).toBeInTheDocument();
    expect(screen.getByText(/laws of/i, { selector: "p" })).toHaveTextContent(/Romania/);
  });

  it("has the subscriptions section: auto-renewal, trial, billing and refunds, price changes", () => {
    render(<TermsPage />);
    expect(screen.getByRole("heading", { level: 2, name: /plans, ads and subscriptions/i })).toHaveAttribute("id", "subscriptions");
    for (const h of [/the free plan and perseveo plus/i, /billing, renewal and the free trial/i, /when plus ends/i]) {
      expect(screen.getByRole("heading", { level: 3, name: h })).toBeInTheDocument();
    }
    const text = screen.getByRole("main").textContent ?? "";
    expect(text).toMatch(/auto-renewing subscription/i);
    expect(text).toMatch(/renews\s+automatically/i);
    expect(text).toMatch(/2-week free trial/);
    expect(text).toMatch(/converts into the paid plan you chose unless you\s+cancel at least 24 hours before the trial ends/i);
    expect(text).toMatch(/refunds are handled by Apple or Google/i);
    expect(text).toMatch(/Price changes:/);
    expect(text).toMatch(/new price applies from your next renewal/i);
    expect(text).not.toMatch(/nothing is sold in perseveo today/i);
  });

  it("links the contact mailto, the privacy policy and the deletion page", () => {
    render(<TermsPage />);
    const mails = screen.getAllByRole("link", { name: /vvsoftware2022@gmail\.com/i });
    expect(mails.length).toBeGreaterThan(0);
    for (const m of mails) expect(m).toHaveAttribute("href", "mailto:vvsoftware2022@gmail.com");
    const privacy = screen.getAllByRole("link", { name: /privacy policy/i }).map((a) => a.getAttribute("href"));
    expect(privacy).toContain("/privacy");
    expect(link(/perseveo\.csmf\.ro\/delete-account/i)).toHaveAttribute("href", "/delete-account");
  });

  it("has a title, a description, a canonical URL and Open Graph tags", () => {
    expect(termsMetadata.title).toBe("Terms of Service");
    expect(termsMetadata.description).toMatch(/terms/i);
    expect(termsMetadata.alternates).toEqual({ canonical: "/terms" });
    expect(termsMetadata.openGraph).toMatchObject({ url: "/terms" });
  });
});

describe("Links to the terms", () => {
  it("support and delete-account link to /terms", () => {
    const { unmount } = render(<SupportPage />);
    expect(link(/terms of service/i)).toHaveAttribute("href", "/terms");
    unmount();
    render(<DeleteAccountPage />);
    expect(link(/terms of service/i)).toHaveAttribute("href", "/terms");
  });
});

describe("SiteFooter", () => {
  it("links to Support, Privacy, Terms and Delete account and shows the copyright", () => {
    render(<SiteFooter />);
    const footer = screen.getByRole("contentinfo");
    expect(link(/^support$/i, footer)).toHaveAttribute("href", "/support");
    expect(link(/^privacy$/i, footer)).toHaveAttribute("href", "/privacy");
    expect(link(/^terms$/i, footer)).toHaveAttribute("href", "/terms");
    expect(link(/^delete account$/i, footer)).toHaveAttribute("href", "/delete-account");
    expect(footer).toHaveTextContent("© 2026 VV Software");
    expect(within(footer).queryByRole("link", { name: /blog/i })).toBeNull();
  });
});
