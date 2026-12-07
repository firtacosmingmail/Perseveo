/** The public Supabase settings. Both are safe to ship to browsers. */
export interface SupabaseConfig {
  /** Project URL without a trailing slash, e.g. https://<ref>.supabase.co */
  url: string;
  /** The public anon (publishable) key. Never the service-role key. */
  anonKey: string;
}

/**
 * Reads NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_ANON_KEY (inlined
 * by Next at build time). Returns null when either is missing, so the pages
 * can say "not configured" instead of crashing.
 */
export function readSupabaseConfig(): SupabaseConfig | null {
  const url = (process.env.NEXT_PUBLIC_SUPABASE_URL ?? "").trim().replace(/\/+$/, "");
  const anonKey = (process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "").trim();
  if (!url || !anonKey) return null;
  return { url, anonKey };
}

/** Where the deletion help email goes (also in the privacy policy). */
export const SUPPORT_EMAIL = "vvsoftware2022@gmail.com";

export const SUPPORT_MAILTO = `mailto:${SUPPORT_EMAIL}?subject=${encodeURIComponent(
  "Perseveo account deletion",
)}`;

/** The path the sign-in link returns to (in the Supabase redirect allow list). */
export const CALLBACK_PATH = "/delete-account/callback";
