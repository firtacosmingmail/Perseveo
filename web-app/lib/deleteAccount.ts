/**
 * The call the app makes for Profile → Delete account
 * (lib/data/remote/http_account_api.dart → supabase/functions/account-delete,
 * contract in supabase/API.md): POST {confirm:"DELETE"} with the anon key as
 * `apikey` and the user's access token as the bearer. 204 = the data and the
 * auth user are gone. The server takes the user id from the token only.
 */

/** The exact word the server and the app require. */
export const DELETE_WORD = "DELETE";

/** Same rule as the app's dialog: trimmed, exact, case-sensitive. */
export const isDeleteConfirmed = (typed: string) => typed.trim() === DELETE_WORD;

export type DeleteFailure = "unauthorized" | "network" | "server";

export type DeleteResult = { ok: true } | { ok: false; reason: DeleteFailure };

export interface DeleteAccountInput {
  supabaseUrl: string;
  anonKey: string;
  accessToken: string;
  fetchImpl?: typeof fetch;
}

export async function deleteAccount({
  supabaseUrl,
  anonKey,
  accessToken,
  fetchImpl = fetch,
}: DeleteAccountInput): Promise<DeleteResult> {
  let res: Response;
  try {
    res = await fetchImpl(`${supabaseUrl}/functions/v1/account-delete`, {
      method: "POST",
      headers: {
        apikey: anonKey,
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ confirm: DELETE_WORD }),
    });
  } catch {
    return { ok: false, reason: "network" };
  }
  if (res.ok) return { ok: true };
  if (res.status === 401) return { ok: false, reason: "unauthorized" };
  return { ok: false, reason: "server" };
}
