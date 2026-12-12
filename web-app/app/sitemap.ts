import type { MetadataRoute } from "next";
import { SITE_URL } from "@/lib/site";

/**
 * Every public page. Bump a page's date when its content changes. The
 * delete-account callback is not listed (it is noindex and only reached
 * from an emailed link).
 */
const PAGES: { path: string; lastModified: string; priority: number }[] = [
  { path: "/", lastModified: "2026-12-09", priority: 1 },
  { path: "/support", lastModified: "2026-12-09", priority: 0.6 },
  { path: "/privacy", lastModified: "2026-12-07", priority: 0.4 },
  { path: "/terms", lastModified: "2026-12-11", priority: 0.4 },
  { path: "/delete-account", lastModified: "2026-12-07", priority: 0.3 },
];

export default function sitemap(): MetadataRoute.Sitemap {
  return PAGES.map((p) => ({
    url: p.path === "/" ? `${SITE_URL}/` : `${SITE_URL}${p.path}`,
    lastModified: p.lastModified,
    changeFrequency: "monthly",
    priority: p.priority,
  }));
}
