import { assert, assertEquals } from "jsr:@std/assert@1";
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { unauthorized } from "../_shared/errors.ts";
import { withHttp } from "../_shared/http.ts";
import {
  evaluateFlags,
  type FeatureFlagsCaller,
  type FeatureFlagStore,
  type FlagRow,
  handleFeatureFlags,
  parseBuild,
  parsePlatform,
  type Platform,
  REMOTE_FLAGS,
} from "../_shared/feature_flags.ts";
import { featureFlagStore } from "../_shared/supabase_feature_flags.ts";
import { supabaseAccountDeleter, USER_TABLES } from "../_shared/supabase_account.ts";
import { req } from "./fakes.ts";

// Fakes ----------------------------------------------------------------------

interface Row extends FlagRow {
  platform: Platform;
}

class MemoryFlags implements FeatureFlagStore {
  rowsRead: Platform[] = [];
  testersRead: string[] = [];
  constructor(
    public table: Row[] = [],
    public testers: { flagKey: string; userId: string }[] = [],
  ) {}
  rows(platform: Platform) {
    this.rowsRead.push(platform);
    return Promise.resolve(
      this.table.filter((r) => r.platform === platform).map(({ key, enabled, minBuild }) => ({
        key,
        enabled,
        minBuild,
      })),
    );
  }
  testerKeys(userId: string) {
    this.testersRead.push(userId);
    return Promise.resolve(this.testers.filter((t) => t.userId === userId).map((t) => t.flagKey));
  }
}

const callers: Record<string, FeatureFlagsCaller> = {
  alice: { userId: "user-alice" },
  bob: { userId: "user-bob" },
};

function fakeAuth(r: Request): Promise<FeatureFlagsCaller> {
  const m = /^Bearer (\w+)$/.exec(r.headers.get("authorization") ?? "");
  const c = m ? callers[m[1]] : undefined;
  return c ? Promise.resolve(c) : Promise.reject(unauthorized());
}

const as = (who: string) => ({ authorization: `Bearer ${who}` });

function setup(table: Row[] = [], testers: { flagKey: string; userId: string }[] = []) {
  const db = new MemoryFlags(table, testers);
  const f = withHttp((r) => handleFeatureFlags(r, { authenticate: fakeAuth, store: () => db }));
  return { db, f };
}

async function flags(res: Response) {
  assertEquals(res.status, 200);
  return (await res.json()).flags;
}

const row = (key: string, platform: Platform, enabled: boolean, minBuild = 0): Row => ({
  key,
  platform,
  enabled,
  minBuild,
});

const OFF = { paywall: false, rewardedAds: false };

// Evaluation -----------------------------------------------------------------

Deno.test("enabled row is on, disabled row and missing row are off", () => {
  assertEquals(
    evaluateFlags([{ key: "paywall", enabled: true, minBuild: 0 }], [], 1),
    { paywall: true, rewardedAds: false },
  );
  assertEquals(evaluateFlags([{ key: "paywall", enabled: false, minBuild: 0 }], [], 1), OFF);
  assertEquals(evaluateFlags([], [], 1), OFF);
});

Deno.test("min_build: below is off, equal and above are on", () => {
  const rows = [{ key: "paywall", enabled: true, minBuild: 8 }];
  assertEquals(evaluateFlags(rows, [], 7).paywall, false);
  assertEquals(evaluateFlags(rows, [], 8).paywall, true);
  assertEquals(evaluateFlags(rows, [], 9).paywall, true);
  assertEquals(evaluateFlags(rows, [], null).paywall, false);
});

Deno.test("a tester gets true while disabled and below min_build", () => {
  const rows = [{ key: "paywall", enabled: false, minBuild: 50 }];
  assertEquals(evaluateFlags(rows, ["paywall"], 1), { paywall: true, rewardedAds: false });
  assertEquals(evaluateFlags([], ["rewardedAds"], 1), { paywall: false, rewardedAds: true });
});

Deno.test("unknown keys in the table are ignored", () => {
  const rows = [{ key: "somethingNew", enabled: true, minBuild: 0 }];
  assertEquals(evaluateFlags(rows, ["somethingNew"], 1), OFF);
});

Deno.test("parsePlatform / parseBuild", () => {
  assertEquals(parsePlatform("ios"), "ios");
  assertEquals(parsePlatform("Android"), "android");
  assertEquals(parsePlatform("web"), null);
  assertEquals(parsePlatform(null), null);
  assertEquals(parseBuild("8"), 8);
  assertEquals(parseBuild("0"), 0);
  assertEquals(parseBuild("-1"), null);
  assertEquals(parseBuild("1.2"), null);
  assertEquals(parseBuild("abc"), null);
  assertEquals(parseBuild(""), null);
  assertEquals(parseBuild(null), null);
  assertEquals(parseBuild("99999999999"), null);
});

// Endpoint -------------------------------------------------------------------

Deno.test("GET evaluates the row of the caller's platform", async () => {
  const { f } = setup([
    row("paywall", "ios", true, 5),
    row("paywall", "android", false),
    row("rewardedAds", "android", true),
  ]);
  assertEquals(await flags(await f(req("GET", "feature-flags?platform=ios&build=5"))), {
    paywall: true,
    rewardedAds: false,
  });
  assertEquals(await flags(await f(req("GET", "feature-flags?platform=ios&build=4"))), OFF);
  assertEquals(await flags(await f(req("GET", "feature-flags?platform=android&build=5"))), {
    paywall: false,
    rewardedAds: true,
  });
});

Deno.test("signed in: testers get the flag, others don't", async () => {
  const table = [row("paywall", "ios", false, 100)];
  const { f } = setup(table, [{ flagKey: "paywall", userId: "user-alice" }]);
  const path = "feature-flags?platform=ios&build=1";
  assertEquals((await flags(await f(req("GET", path, undefined, as("alice"))))).paywall, true);
  assertEquals((await flags(await f(req("GET", path, undefined, as("bob"))))).paywall, false);
});

Deno.test("signed out works and is never a tester", async () => {
  const { f, db } = setup(
    [row("paywall", "ios", true)],
    [{ flagKey: "rewardedAds", userId: "user-alice" }],
  );
  const res = await f(req("GET", "feature-flags?platform=ios&build=1"));
  assertEquals(await flags(res), { paywall: true, rewardedAds: false });
  assertEquals(db.testersRead, []);
});

Deno.test("a present but invalid token is 401", async () => {
  const { f } = setup();
  const res = await f(req("GET", "feature-flags?platform=ios&build=1", undefined, as("mallory")));
  assertEquals(res.status, 401);
  assertEquals((await res.json()).error.code, "unauthorized");
});

Deno.test("other methods are 405", async () => {
  const { f } = setup();
  for (const m of ["POST", "PUT", "DELETE", "PATCH"]) {
    const res = await f(req(m, "feature-flags?platform=ios&build=1", {}));
    assertEquals(res.status, 405, m);
    await res.body?.cancel();
  }
});

Deno.test("bad or missing query answers 200 with every flag off", async () => {
  const { f, db } = setup(
    [row("paywall", "ios", true), row("paywall", "android", true)],
    [{ flagKey: "paywall", userId: "user-alice" }],
  );
  for (
    const q of [
      "",
      "?platform=ios",
      "?build=3",
      "?platform=web&build=3",
      "?platform=ios&build=abc",
      "?platform=ios&build=-2",
    ]
  ) {
    assertEquals(await flags(await f(req("GET", `feature-flags${q}`))), OFF, q);
    assertEquals(
      await flags(await f(req("GET", `feature-flags${q}`, undefined, as("alice")))),
      OFF,
    );
  }
  assertEquals(db.rowsRead, []);
});

Deno.test("the response contains nothing but booleans and is not cached", async () => {
  const { f } = setup(
    [row("paywall", "ios", true, 3), row("rewardedAds", "ios", false, 9), {
      key: "secretThing",
      platform: "ios",
      enabled: true,
      minBuild: 0,
    }],
    [{ flagKey: "paywall", userId: "user-alice" }],
  );
  const res = await f(req("GET", "feature-flags?platform=ios&build=3", undefined, as("alice")));
  assertEquals(res.status, 200);
  assertEquals(res.headers.get("cache-control"), "no-store");
  const body = await res.json();
  assertEquals(Object.keys(body), ["flags"]);
  assertEquals(Object.keys(body.flags).sort(), [...REMOTE_FLAGS].sort());
  for (const v of Object.values(body.flags)) assertEquals(typeof v, "boolean");
});

Deno.test("unknown sub-path is 404", async () => {
  const { f } = setup();
  const res = await f(req("GET", "feature-flags/x?platform=ios&build=1"));
  assertEquals(res.status, 404);
  await res.body?.cancel();
});

// Supabase store ---------------------------------------------------------------

Deno.test("featureFlagStore reads the platform rows and the caller's tester keys", async () => {
  const queries: string[] = [];
  const result = (table: string) =>
    table === "feature_flags"
      ? [{ key: "paywall", enabled: true, min_build: 4 }]
      : [{ flag_key: "rewardedAds" }];
  const fake = {
    from(table: string) {
      return {
        select(cols: string) {
          return {
            eq(column: string, value: string) {
              queries.push(`${table}(${cols}).${column}=${value}`);
              return Promise.resolve({ data: result(table), error: null });
            },
          };
        },
      };
    },
  } as unknown as SupabaseClient;
  const store = featureFlagStore(undefined, fake);
  assertEquals(await store.rows("ios"), [{ key: "paywall", enabled: true, minBuild: 4 }]);
  assertEquals(await store.testerKeys("user-1"), ["rewardedAds"]);
  assertEquals(queries, [
    "feature_flags(key, enabled, min_build).platform=ios",
    "feature_flag_testers(flag_key).user_id=user-1",
  ]);
});

// Account deletion -------------------------------------------------------------

Deno.test("account deletion clears feature_flag_testers with the service role", async () => {
  const entry = USER_TABLES.find((t) => t.table === "feature_flag_testers");
  assert(entry, "feature_flag_testers is deleted");
  assertEquals(entry.column, "user_id");
  assertEquals(entry.serviceRole, true);

  const deleted: string[] = [];
  const client = (who: string) =>
    ({
      from(table: string) {
        return {
          delete: () => ({
            eq(column: string, value: string) {
              deleted.push(`${who}:${table}.${column}=${value}`);
              return Promise.resolve({ error: null });
            },
          }),
        };
      },
    }) as unknown as SupabaseClient;
  const deleter = supabaseAccountDeleter(
    { url: "http://x", anonKey: "k" },
    client("user"),
    () => client("service"),
  );
  await deleter.deleteData("user-1");
  assert(deleted.includes("service:feature_flag_testers.user_id=user-1"));
  assertEquals(deleted.filter((d) => d.startsWith("service:")).length, 1);
});
