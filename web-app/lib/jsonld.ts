import { FAQ } from "@/lib/landing";
import { HOME_DESCRIPTION, PUBLISHER, SITE_NAME, SITE_URL, SUPPORT_EMAIL } from "@/lib/site";
import { STORES, storeUrls, type Stores } from "@/lib/stores";

/** Perseveo's plans as schema.org Offers. Free first. */
export const APP_OFFERS = [
  { "@type": "Offer", name: "Free", price: 0, priceCurrency: "USD" },
  ...(["USD", "EUR"] as const).flatMap((priceCurrency) => [
    { "@type": "Offer", name: "Perseveo Plus, monthly", price: 2.99, priceCurrency },
    { "@type": "Offer", name: "Perseveo Plus, yearly", price: 29.99, priceCurrency },
  ]),
];

/**
 * Structured data for the home page: Organization (the publisher), WebSite,
 * MobileApplication (Google's SoftwareApplication rich result) and FAQPage.
 * No aggregateRating until real ratings exist. Offers: the free plan (0) and
 * Perseveo Plus monthly and yearly in USD and EUR (issue #61, Cosmin).
 * Other countries' prices are set by the stores, so they're not listed.
 */
export function homeJsonLd(stores: Stores = STORES) {
  const org = `${SITE_URL}/#organization`;
  const sameAs = storeUrls(stores);
  return {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "Organization",
        "@id": org,
        name: PUBLISHER,
        url: `${SITE_URL}/`,
        logo: `${SITE_URL}/icon-512.png`,
        email: SUPPORT_EMAIL,
        sameAs,
      },
      {
        "@type": "WebSite",
        "@id": `${SITE_URL}/#website`,
        name: SITE_NAME,
        url: `${SITE_URL}/`,
        inLanguage: "en",
        publisher: { "@id": org },
      },
      {
        "@type": "MobileApplication",
        "@id": `${SITE_URL}/#app`,
        name: SITE_NAME,
        description: HOME_DESCRIPTION,
        url: `${SITE_URL}/`,
        image: `${SITE_URL}/icon-512.png`,
        screenshot: `${SITE_URL}/screens/today.webp`,
        operatingSystem: "iOS, iPadOS, Android",
        // Google's supported list has no "Productivity"; Business is its nearest.
        applicationCategory: "BusinessApplication",
        inLanguage: "en",
        publisher: { "@id": org },
        offers: APP_OFFERS,
        sameAs,
        downloadUrl: sameAs,
      },
      {
        "@type": "FAQPage",
        "@id": `${SITE_URL}/#faq`,
        mainEntity: FAQ.map((f) => ({
          "@type": "Question",
          name: f.q,
          acceptedAnswer: { "@type": "Answer", text: f.a },
        })),
      },
    ],
  };
}

/**
 * FAQPage structured data for one page, built from the same items as the
 * visible FAQ so the two never drift apart. Only FAQPage: no Review or
 * AggregateRating (example stories are illustrations, not reviews).
 */
export function faqPageJsonLd(faq: readonly { q: string; a: string }[], path: string) {
  return {
    "@context": "https://schema.org",
    "@type": "FAQPage",
    "@id": `${SITE_URL}${path}#faq`,
    url: `${SITE_URL}${path}`,
    mainEntity: faq.map((f) => ({
      "@type": "Question",
      name: f.q,
      acceptedAnswer: { "@type": "Answer", text: f.a },
    })),
  };
}

/** JSON for a <script type="application/ld+json">, safe against "</script>". */
export function jsonLdString(data: unknown): string {
  return JSON.stringify(data).replace(/</g, "\\u003c");
}
