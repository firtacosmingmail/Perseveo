import { render, screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";
import Home, { metadata as homeMetadata } from "@/app/page";
import SupportPage, { metadata as supportMetadata } from "@/app/support/page";
import TermsPage, { metadata as termsMetadata } from "@/app/terms/page";
import DeleteAccountPage from "@/app/delete-account/page";
import { SiteFooter } from "@/components/SiteFooter";
import { TERMS_EFFECTIVE_DATE } from "@/lib/site";

function link(name: RegExp, root: HTMLElement = document.body) {
  return within(root).getByRole("link", { name });
}

describe("Home (marketing page)", () => {
  it("shows the name, the tagline, the mark and the feature points", () => {
    render(<Home />);
    expect(screen.getByRole("heading", { level: 1, name: "Perseveo" })).toBeInTheDocument();
    expect(screen.getByText("Finish one goal, one block at a time.")).toBeInTheDocument();
    expect(screen.getByRole("img", { name: /perseveo logo/i })).toBeInTheDocument();
    const features = screen.getAllByRole("listitem");
    expect(features.length).toBeGreaterThanOrEqual(4);
    expect(features.length).toBeLessThanOrEqual(5);
    expect(screen.getByText(/15 minutes before/i)).toBeInTheDocument();
    expect(screen.getByText(/start focus/i, { selector: "p" })).toBeInTheDocument();
    expect(screen.getByText(/move it, do 10 minutes now, or let it go/i)).toBeInTheDocument();
    expect(screen.getByText(/export your plan/i)).toBeInTheDocument();
  });

  it("says it is free with small ads and links to support, privacy and deletion", () => {
    render(<Home />);
    expect(screen.getByText(/with a few small ads/i)).toHaveTextContent("Perseveo is free, with a few small ads.");
    expect(link(/^support$/i)).toHaveAttribute("href", "/support");
    expect(link(/privacy/i)).toHaveAttribute("href", "/privacy");
    expect(link(/delete account/i)).toHaveAttribute("href", "/delete-account");
  });

  it("has a title, a description and Open Graph tags", () => {
    expect(homeMetadata.title).toEqual({ absolute: "Perseveo · Finish one goal, one block at a time." });
    expect(homeMetadata.description).toMatch(/finish one goal/i);
    expect(homeMetadata.openGraph).toMatchObject({
      title: "Perseveo · Finish one goal, one block at a time.",
      url: "/",
      images: [expect.objectContaining({ url: "/og-image.png" })],
    });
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

  it("has a title, a description and Open Graph tags", () => {
    expect(supportMetadata.title).toBe("Support");
    expect(supportMetadata.description).toMatch(/contact/i);
    expect(supportMetadata.openGraph).toMatchObject({ url: "/support" });
  });
});

describe("Terms page", () => {
  it("shows the title, the effective date and the provider", () => {
    render(<TermsPage />);
    expect(screen.getByRole("heading", { level: 1, name: "Terms of Service" })).toBeInTheDocument();
    expect(screen.getByText(`Perseveo · effective ${TERMS_EFFECTIVE_DATE}`)).toBeInTheDocument();
    expect(TERMS_EFFECTIVE_DATE).toMatch(/^\d{1,2} [A-Z][a-z]+ \d{4}$/);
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
      /ads, and future purchases/i,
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
  });
});
