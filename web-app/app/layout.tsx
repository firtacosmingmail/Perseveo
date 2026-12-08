import type { Metadata, Viewport } from "next";
import { Fredoka, Nunito } from "next/font/google";
import { SiteFooter } from "@/components/SiteFooter";
import "./globals.css";

// Self-hosted at build time by next/font: visitors never call Google Fonts.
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
  metadataBase: new URL("https://perseveo.csmf.ro"),
  title: { default: "Perseveo", template: "%s · Perseveo" },
  description:
    "Perseveo helps you finish a goal: plan it, book time for it, focus, and keep the habits that serve it.",
  icons: { icon: "/icon.svg" },
  openGraph: {
    siteName: "Perseveo",
    type: "website",
    locale: "en_US",
    images: [{ url: "/og-image.png", width: 1024, height: 500, alt: "Perseveo: Finish one goal, one block at a time." }],
  },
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
        {children}
        <SiteFooter />
      </body>
    </html>
  );
}
