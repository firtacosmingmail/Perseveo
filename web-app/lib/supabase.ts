import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { readSupabaseConfig } from "./config";

let client: SupabaseClient | null = null;

/**
 * The browser Supabase client (anon key only), or null when the env is not
 * set. PKCE: signInWithOtp stores a code verifier in this browser's storage
 * and the callback page exchanges the `?code=` for a session with it, so the
 * link only works in the browser that asked for it.
 *
 * detectSessionInUrl is off: the callback page exchanges the code itself,
 * once, and handles every error. autoRefreshToken is off: getSession()
 * refreshes an expired token when the delete call needs it.
 */
export function getSupabase(): SupabaseClient | null {
  if (client) return client;
  const config = readSupabaseConfig();
  if (!config) return null;
  client = createClient(config.url, config.anonKey, {
    auth: {
      flowType: "pkce",
      detectSessionInUrl: false,
      persistSession: true,
      autoRefreshToken: false,
      storageKey: "perseveo-delete-account",
    },
  });
  return client;
}
