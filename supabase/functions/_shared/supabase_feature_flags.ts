/**
 * Real implementations of the feature-flag interfaces (see feature_flags.ts).
 *
 * Both tables have RLS on with no policies and no privileges for anon /
 * authenticated, so they are read with the service-role client
 * (SUPABASE_SERVICE_ROLE_KEY, server side only, never logged or returned).
 * The caller's token, when sent, is only verified to learn their user id for
 * the tester check. Nothing is written and nothing about the caller is logged.
 */
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { mapDbError } from "./errors.ts";
import type { FeatureFlagsCaller, FeatureFlagStore, FlagRow, Platform } from "./feature_flags.ts";
import { authenticate } from "./supabase.ts";
import { serviceClient } from "./supabase_quotes.ts";

/** Verifies the bearer token (401 when invalid) and returns the user id. */
export async function authenticateFeatureFlags(req: Request): Promise<FeatureFlagsCaller> {
  const c = await authenticate(req);
  return { userId: c.userId };
}

interface FlagDbRow {
  key: string;
  enabled: boolean;
  min_build: number;
}

export function featureFlagStore(req?: Request, client?: SupabaseClient): FeatureFlagStore {
  const db = () => client ?? serviceClient(req);
  return {
    async rows(platform: Platform): Promise<FlagRow[]> {
      const { data, error } = await db().from("feature_flags")
        .select("key, enabled, min_build")
        .eq("platform", platform);
      if (error) throw mapDbError(error);
      return ((data ?? []) as FlagDbRow[]).map((r) => ({
        key: r.key,
        enabled: r.enabled,
        minBuild: r.min_build,
      }));
    },
    async testerKeys(userId: string): Promise<string[]> {
      const { data, error } = await db().from("feature_flag_testers")
        .select("flag_key")
        .eq("user_id", userId);
      if (error) throw mapDbError(error);
      return ((data ?? []) as { flag_key: string }[]).map((r) => r.flag_key);
    },
  };
}
