/** Plan prompts (bad-day kit memory): validation, mapping, routing, account deletion. */
import { assert, assertEquals, assertThrows } from "jsr:@std/assert@1";
import { ApiError, mapDbError } from "../_shared/errors.ts";
import { withHttp } from "../_shared/http.ts";
import { handleResource, planPromptsSpec } from "../_shared/resource.ts";
import { planPromptToRow, rowToPlanPrompt } from "../_shared/projects_mapping.ts";
import { validatePlanPrompt } from "../_shared/projects_validation.ts";
import { USER_TABLES } from "../_shared/supabase_account.ts";
import type { PlanPrompt } from "../_shared/types.ts";
import { MemoryStore, req } from "./fakes.ts";

const ID = "5d1b7f0e-0c1a-5b2c-9d3e-4f5a6b7c8d9e";
const ID2 = "5d1b7f0e-0c1a-5b2c-9d3e-000000000002";
const PRJ = "7b0e1c2d-3e4f-4a5b-8c6d-7e8f9a0b1c2d";
const G = "6a3c1c2d-3e4f-4a5b-8c6d-7e8f9a0b1c2d";
const TB = "8c1f2d3e-4f5a-4b6c-8d7e-9f0a1b2c3d4e";
const created = "2026-12-16T10:00:00.000Z";
const updated = "2026-12-16T10:05:00.000Z";
const later = "2026-12-16T11:00:00.000Z";

const body = (o: Record<string, unknown> = {}): PlanPrompt => ({
  id: ID,
  promptKey: `checkin|${G}`,
  kind: "checkin",
  projectId: null,
  goalId: G,
  choice: "keep_going",
  freshStartOn: null,
  createdAt: created,
  updatedAt: updated,
  deletedAt: null,
  ...o,
});

function rejects(fn: () => unknown, fragment?: string) {
  const err = assertThrows(fn, ApiError);
  assertEquals(err.status, 400);
  assertEquals(err.code, "invalid_input");
  if (fragment) assert(err.message.includes(fragment), err.message);
}

// Validation ---------------------------------------------------------------

Deno.test("validatePlanPrompt: every kind, defaults, normalisation", () => {
  assertEquals(validatePlanPrompt(body()), body());
  const shrink = validatePlanPrompt(body({
    promptKey: `shrink|${PRJ}|${TB}|2026-12-14`,
    kind: "shrink",
    projectId: PRJ.toUpperCase(),
    goalId: undefined,
    choice: undefined,
  }));
  assertEquals([shrink.projectId, shrink.goalId, shrink.choice], [PRJ, null, null]);
  assertEquals(
    validatePlanPrompt(body({
      promptKey: "fresh|monday|2026-12-14",
      kind: "fresh",
      goalId: null,
      choice: null,
    })).kind,
    "fresh",
  );
  assertEquals(
    validatePlanPrompt(body({ promptKey: `fresh|4w|${G}`, kind: "fresh", choice: null })).goalId,
    G,
  );
  const fs = validatePlanPrompt(body({
    promptKey: "fresh_start|2026-12-14",
    kind: "fresh_start",
    goalId: null,
    choice: null,
    freshStartOn: "2026-12-14",
  }));
  assertEquals(fs.freshStartOn, "2026-12-14");
  assertEquals(validatePlanPrompt(body({ id: undefined }), ID.toUpperCase()).id, ID);
  assertEquals(
    validatePlanPrompt(body({ updatedAt: "2026-12-16T11:05:00+01:00" })).updatedAt,
    updated,
  );
});

Deno.test("validatePlanPrompt: field shapes and kind rules", () => {
  rejects(() => validatePlanPrompt([]), "PlanPrompt");
  rejects(() => validatePlanPrompt(body({ id: "x" })), "UUID");
  rejects(() => validatePlanPrompt(body(), ID2), "does not match");
  rejects(() => validatePlanPrompt(body({ kind: "nudge" })), "kind");
  rejects(() => validatePlanPrompt(body({ promptKey: "checkin" })), "promptKey");
  rejects(() => validatePlanPrompt(body({ promptKey: "checkin|has space" })), "promptKey");
  rejects(() => validatePlanPrompt(body({ promptKey: `checkin|${"a".repeat(65)}` })), "promptKey");
  rejects(() => validatePlanPrompt(body({ promptKey: "a|b|c|d|e|f" })), "promptKey");
  rejects(() => validatePlanPrompt(body({ promptKey: `shrink|${PRJ}` })), "start with the kind");
  rejects(() => validatePlanPrompt(body({ projectId: "p1" })), "projectId");
  rejects(() => validatePlanPrompt(body({ goalId: 3 })), "goalId");
  rejects(() => validatePlanPrompt(body({ choice: "Keep going" })), "choice");
  rejects(() => validatePlanPrompt(body({ freshStartOn: "2026-12-14" })), "freshStartOn");
  rejects(
    () =>
      validatePlanPrompt(body({
        promptKey: "fresh_start|2026-12-14",
        kind: "fresh_start",
        freshStartOn: null,
      })),
    "freshStartOn",
  );
  rejects(() => validatePlanPrompt(body({ createdAt: "yesterday" })), "createdAt");
  rejects(() => validatePlanPrompt(body({ updatedAt: undefined })), "updatedAt");
});

// Mapping ------------------------------------------------------------------

Deno.test("mapping: plan prompt row (to_jsonb) ↔ contract JSON", () => {
  const pg = (t: string) => t.replace(".000Z", "+00:00");
  const row = {
    user_id: "u",
    id: ID,
    prompt_key: "fresh_start|2026-12-14",
    kind: "fresh_start",
    project_id: null,
    goal_id: null,
    choice: null,
    fresh_start_on: "2026-12-14",
    created_at: pg(created),
    updated_at: "2026-12-16T10:05:00.123456+00:00",
    deleted_at: null,
    server_updated_at: pg(updated),
  };
  assertEquals(
    rowToPlanPrompt(row),
    body({
      promptKey: "fresh_start|2026-12-14",
      kind: "fresh_start",
      goalId: null,
      choice: null,
      freshStartOn: "2026-12-14",
      updatedAt: "2026-12-16T10:05:00.123Z",
    }),
  );
  const p = validatePlanPrompt(body());
  assertEquals(planPromptToRow(p), {
    id: ID,
    prompt_key: `checkin|${G}`,
    kind: "checkin",
    project_id: null,
    goal_id: G,
    choice: "keep_going",
    fresh_start_on: null,
    created_at: created,
    updated_at: updated,
    deleted_at: null,
  });
  assertEquals(rowToPlanPrompt(planPromptToRow(p)), p);
  const d = validatePlanPrompt(body({ deletedAt: later }));
  assertEquals(rowToPlanPrompt(planPromptToRow(d)), d);
});

Deno.test("a duplicate prompt_key (unique violation) is a 409 conflict", () => {
  const e = mapDbError({ code: "23505", message: "plan_prompts_user_prompt_key_key" });
  assertEquals([e.status, e.code], [409, "conflict"]);
});

// Routing ------------------------------------------------------------------

function setup() {
  const prompts = new MemoryStore<PlanPrompt>((p) => {
    if (p.goalId !== null && p.goalId !== G) {
      throw new ApiError(409, "parent_not_found", "goal missing");
    }
  });
  return { prompts, f: withHttp((r) => handleResource(r, planPromptsSpec, prompts)) };
}

Deno.test("plan-prompts: PUT, GET, LWW keeps newer, soft delete", async () => {
  const { f } = setup();
  let res = await f(req("PUT", `plan-prompts/${ID}`, body({ choice: null })));
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { item: body({ choice: null }), applied: true });

  // The answer arrives later on another device: newer wins.
  res = await f(req("PUT", `plan-prompts/${ID}`, body({ updatedAt: later })));
  assertEquals((await res.json()).item.choice, "keep_going");
  // An older "seen" write loses; an equal updatedAt is a no-op.
  res = await f(req("PUT", `plan-prompts/${ID}`, body({ choice: null })));
  let out = await res.json();
  assertEquals([out.applied, out.item.choice], [false, "keep_going"]);
  res = await f(req("PUT", `plan-prompts/${ID}`, body({ choice: "lighter", updatedAt: later })));
  assertEquals((await res.json()).applied, false);

  res = await f(req("GET", `plan-prompts/${ID.toUpperCase()}`));
  assertEquals((await res.json()).promptKey, `checkin|${G}`);
  assertEquals((await f(req("GET", `plan-prompts/${ID2}`))).status, 404);
  assertEquals((await f(req("GET", "plan-prompts/nope"))).status, 400);

  const at = "2026-12-16T12:00:00.000Z";
  res = await f(req("DELETE", `plan-prompts/${ID}?updatedAt=${at}`));
  out = await res.json();
  assertEquals([out.applied, out.item.deletedAt, out.item.updatedAt], [true, at, at]);
  assertEquals((await f(req("DELETE", `plan-prompts/${ID2}`))).status, 404);
});

Deno.test("plan-prompts: invalid input, parent first, batch, delta pull", async () => {
  const { f, prompts } = setup();
  let res = await f(req("PUT", `plan-prompts/${ID}`, body({ kind: "fresh" })));
  assertEquals([res.status, (await res.json()).error.code], [400, "invalid_input"]);
  const unknownGoal = "6a3c1c2d-3e4f-4a5b-8c6d-000000000009";
  res = await f(req(
    "POST",
    "plan-prompts",
    body({
      promptKey: `checkin|${unknownGoal}`,
      goalId: unknownGoal,
    }),
  ));
  assertEquals([res.status, (await res.json()).error.code], [409, "parent_not_found"]);
  assertEquals(prompts.rows.size, 0);
  assertEquals((await f(req("PATCH", `plan-prompts/${ID}`, body()))).status, 405);

  res = await f(req("POST", "plan-prompts/batch", {
    items: [body(), body({ id: ID2, kind: "x" })],
  }));
  assertEquals(res.status, 400);
  assert((await res.json()).error.message.startsWith("items[1]"));
  assertEquals(prompts.rows.size, 0);

  const fresh = body({
    id: ID2,
    promptKey: "fresh_start|2026-12-14",
    kind: "fresh_start",
    goalId: null,
    choice: null,
    freshStartOn: "2026-12-14",
  });
  res = await f(req("POST", "plan-prompts/batch", { items: [body(), fresh] }));
  const { results } = await res.json();
  assertEquals(results.map((r: { id: string; applied: boolean }) => [r.id, r.applied]), [
    [ID, true],
    [ID2, true],
  ]);

  const cursor = new Date(prompts.clock).toISOString();
  await f(req("PUT", `plan-prompts/${ID}`, body({ choice: "lighter", updatedAt: later })));
  res = await f(req("GET", `plan-prompts?since=${encodeURIComponent(cursor)}`));
  const delta = await res.json();
  assertEquals(delta.items.map((i: PlanPrompt) => [i.id, i.choice]), [[ID, "lighter"]]);
});

// Account deletion -----------------------------------------------------------

Deno.test("account deletion empties plan_prompts before goals and projects", () => {
  const tables = USER_TABLES.map((t) => t.table);
  const i = tables.indexOf("plan_prompts");
  assert(i >= 0, "plan_prompts is deleted");
  assert(i < tables.indexOf("goals"), "before their goal");
  assert(i < tables.indexOf("projects"), "before their project");
});
