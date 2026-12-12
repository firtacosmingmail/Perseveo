import type { NextConfig } from "next";

// No page is ever framed (a page that can delete an account must not be:
// clickjacking).
const securityHeaders = [
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Content-Security-Policy", value: "frame-ancestors 'none'" },
  { key: "X-Content-Type-Options", value: "nosniff" },
  // Lets the store consoles see this site as the referrer of store clicks.
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
];

// The sign-in code in the callback URL must never leak through Referer.
const deleteAccountHeaders = [{ key: "Referrer-Policy", value: "no-referrer" }];

const nextConfig: NextConfig = {
  poweredByHeader: false,
  images: {
    formats: ["image/avif", "image/webp"],
    // 60 for the hero (the LCP image), 75 (the default) for the rest.
    qualities: [60, 75],
  },
  async headers() {
    // Later entries override earlier ones for the same header key.
    return [
      { source: "/:path*", headers: securityHeaders },
      { source: "/delete-account", headers: deleteAccountHeaders },
      { source: "/delete-account/:path*", headers: deleteAccountHeaders },
    ];
  },
};

export default nextConfig;
