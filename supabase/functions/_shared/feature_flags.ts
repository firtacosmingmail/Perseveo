/**
 * Remote feature flags: the `feature-flags` endpoint (see supabase/API.md).
 *
 * `GET /feature-flags?platform=ios&build=8` answers
 * `{"flags":{"paywall":false,"rewardedAds":false}}`: one evaluated boolean
 * per known flag and nothing else (no min_build, no tester information, no
 * descriptions).
 *
 * A flag is on when the caller is a tester for it, OR its row for the
 * caller's platform is enabled and build >= min_build. No row, an unknown
 * platform or a missing/invalid build means off. Signed-out callers (no
 * Authorization header) are never testers; a present but invalid token is a
 * 401 so that the app refreshes it.
 *
 * Storage sits behind [FeatureFlagStore] so the evaluation and the routing
 * are unit-tested with fakes (tests/feature_flags_test.ts);
 * supabase_feature_flags.ts holds the service-role store. Nothing about the
 * caller (platform, build, user id) is stored or logged.
 */
import { json, methodNotAllowed, notFound } from "./errors.ts";
import { subPath } from "./http.ts";

/** The flags the server controls. The app ignores keys it does not know. */
export const REMOTE_FLAGS = ["paywall", "rewardedAds"] as const;
export type RemoteFlag = typeof REMOTE_FLAGS[number];
export type Flags = Record<RemoteFlag, boolean>;

export const PLATFORMS = ["ios", "android"] as const;
export type Platform = typeof PLATFORMS[number];

/** Largest accepted build number (fits a Postgres integer). */
export const MAX_BUILD = 2_147_483_647;

export const NO_STORE = "no-store";

/** One `feature_flags` row of a platform. */
export interface FlagRow {
  key: string;
  enabled: boolean;
  minBuild: number;
}

/** Read-only access to the two tables (service role, server side only). */
export interface FeatureFlagStore {
  /** The rows of [platform]. */
  rows(platform: Platform): Promise<FlagRow[]>;
  /** The flag keys [userId] is a tester for. */
  testerKeys(userId: string): Promise<string[]>;
}

export interface FeatureFlagsCaller {
  /** null = signed out (no Authorization header). */
  userId: string | null;
}

export interface FeatureFlagsDeps<C extends FeatureFlagsCaller = FeatureFlagsCaller> {
  /** Verifies a present bearer token; throws 401 when it is invalid. */
  authenticate(req: Request): Promise<C>;
  store(): FeatureFlagStore;
}

/** Every known flag off. */
export function allOff(): Flags {
  return Object.fromEntries(REMOTE_FLAGS.map((k) => [k, false])) as Flags;
}

export function parsePlatform(raw: string | null): Platform | null {
  const p = (raw ?? "").trim().toLowerCase();
  return (PLATFORMS as readonly string[]).includes(p) ? p as Platform : null;
}

/** A non-negative integer build number, or null. */
export function parseBuild(raw: string | null): number | null {
  const b = (raw ?? "").trim();
  if (!/^\d{1,10}$/.test(b)) return null;
  const n = Number(b);
  return n <= MAX_BUILD ? n : null;
}

/**
 * Pure evaluation: tester OR (enabled AND build >= min_build). [build] null
 * (missing or invalid) turns every non-tester flag off.
 */
export function evaluateFlags(
  rows: FlagRow[],
  testerKeys: Iterable<string>,
  build: number | null,
): Flags {
  const testers = new Set(testerKeys);
  const flags = allOff();
  for (const key of REMOTE_FLAGS) {
    if (testers.has(key)) {
      flags[key] = true;
      continue;
    }
    const row = rows.find((r) => r.key === key);
    flags[key] = row !== undefined && row.enabled === true && build !== null &&
      build >= row.minBuild;
  }
  return flags;
}

/** The flags of a platform and build for [userId] (null = signed out). */
export async function flagsFor(
  store: FeatureFlagStore,
  platform: Platform | null,
  build: number | null,
  userId: string | null,
): Promise<Flags> {
  // An unknown platform or build is "off" for everyone, testers included:
  // the app always sends both, so this only happens for broken callers.
  if (platform === null || build === null) return allOff();
  const [rows, testerKeys] = await Promise.all([
    store.rows(platform),
    userId === null ? Promise.resolve([]) : store.testerKeys(userId),
  ]);
  return evaluateFlags(rows, testerKeys, build);
}

export async function handleFeatureFlags<C extends FeatureFlagsCaller>(
  req: Request,
  deps: FeatureFlagsDeps<C>,
): Promise<Response> {
  const url = new URL(req.url);
  if (subPath(url, "feature-flags").length !== 0) throw notFound(`Unknown route ${url.pathname}`);
  const method = req.method.toUpperCase();
  if (method !== "GET") throw methodNotAllowed(method);

  // Signed out ONLY when no Authorization header is sent at all: a present
  // but invalid/expired token still fails with 401 so that clients refresh it.
  const userId = req.headers.has("authorization") ? (await deps.authenticate(req)).userId : null;

  const params = url.searchParams;
  const flags = await flagsFor(
    deps.store(),
    parsePlatform(params.get("platform")),
    parseBuild(params.get("build")),
    userId,
  );
  const res = json({ flags });
  res.headers.set("cache-control", NO_STORE);
  res.headers.set("vary", "Authorization");
  return res;
}
