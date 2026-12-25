// plan-prompts CRUD with last-write-wins and tombstones: the bad-day kit's
// synced memory (see supabase/API.md "Projects" and docs/PROJECTS.md "Bad-day kit")
import { withHttp } from "../_shared/http.ts";
import { handleResource, planPromptsSpec } from "../_shared/resource.ts";
import { authenticate, planPromptStore } from "../_shared/supabase.ts";

Deno.serve(withHttp(async (req) => {
  const caller = await authenticate(req);
  return handleResource(req, planPromptsSpec, planPromptStore(caller.client));
}));
