import type { Metadata, Viewport } from "next";
import { Fredoka, Nunito } from "next/font/google";
import { AnalyticsProvider } from "@/components/AnalyticsProvider";
import { SiteFooter } from "@/components/SiteFooter";
import { SiteHeader } from "@/components/SiteHeader";
import { HOME_DESCRIPTION, OG_IMAGE, SITE_NAME, SITE_URL } from "@/lib/site";
import { STORES } from "@/lib/stores";
import "./globals.css";

// Self-hosted at build time by next/font: visitors never call Google Fonts,
// and the size-adjusted fallback avoids layout shift while they load.
const fredoka = Fredoka({
  subsets: ["latin"],
  weight: ["500", "600"],
  variable: "--font-fredoka",
  display: "swap",
});

const nunito = Nunito({
  subsets: ["latin"],
  weight: ["400", "700", "800"],
  variable: "--font-nunito",
  display: "swap",
});

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: SITE_NAME, template: `%s · ${SITE_NAME}` },
  description: HOME_DESCRIPTION,
  applicationName: SITE_NAME,
  icons: {
    icon: [
      { url: "/favicon.ico", sizes: "32x32" },
      { url: "/icon.svg", type: "image/svg+xml" },
    ],
    apple: [{ url: "/apple-touch-icon.png", sizes: "180x180" }],
  },
  openGraph: {
    siteName: SITE_NAME,
    type: "website",
    locale: "en_US",
    images: [OG_IMAGE],
  },
  twitter: { card: "summary_large_image", images: [OG_IMAGE] },
  // Smart App Banner in iPhone Safari, once the App Store listing is live.
  ...(STORES.appStoreId ? { itunes: { appId: STORES.appStoreId } } : {}),
};

export const viewport: Viewport = {
  themeColor: "#7c4dff",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" className={`${fredoka.variable} ${nunito.variable}`}>
      <body>
        <a className="skip-link" href="#main">
          Skip to content
        </a>
        <AnalyticsProvider>
          <SiteHeader />
          {children}
          <SiteFooter />
        </AnalyticsProvider>
      </body>
    </html>
  );
}
