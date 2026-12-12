import type { MetadataRoute } from "next";
import { SITE_URL } from "@/lib/site";

/**
 * Allow everything. The delete-account callback is kept out of search by
 * its own `noindex` meta tag, not by Disallow: a disallowed page can't be
 * crawled, so crawlers would never see the noindex.
 */
export default function robots(): MetadataRoute.Robots {
  return {
    rules: { userAgent: "*", allow: "/" },
    sitemap: `${SITE_URL}/sitemap.xml`,
  };
}
