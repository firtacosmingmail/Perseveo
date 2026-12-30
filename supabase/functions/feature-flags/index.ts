// feature-flags: remote paywall / rewardedAds switches (see supabase/API.md)
import { withHttp } from "../_shared/http.ts";
import { handleFeatureFlags } from "../_shared/feature_flags.ts";
import { authenticateFeatureFlags, featureFlagStore } from "../_shared/supabase_feature_flags.ts";

Deno.serve(
  withHttp((req) =>
    handleFeatureFlags(req, {
      authenticate: authenticateFeatureFlags,
      store: () => featureFlagStore(req),
    })
  ),
);
