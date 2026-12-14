"use client";

import Link from "next/link";
import { useCallback, useEffect, useState, type FormEvent } from "react";
import { DeletionList } from "@/components/DeletionList";
import { Fallback } from "@/components/Fallback";
import { exchangeCode, readCallbackParams, type LinkProblem } from "@/lib/callback";
import { CALLBACK_PATH, readSupabaseConfig } from "@/lib/config";
import { deleteAccount, DELETE_WORD, isDeleteConfirmed } from "@/lib/deleteAccount";
import { track } from "@/lib/posthog";
import { getSupabase } from "@/lib/supabase";

export type Problem = LinkProblem | "no_link" | "session_expired" | "already_deleted";

type Phase =
  | { name: "loading" }
  | { name: "not_configured" }
  | { name: "problem"; problem: Problem }
  | { name: "confirm"; email: string; error?: "network" | "server"; busy?: boolean }
  | { name: "done" }
  | { name: "cancelled" };

const PROBLEM_COPY: Record<Problem, { title: string; body: string; retry?: boolean }> = {
  expired: {
    title: "This link has expired",
    body: "Sign-in links only work for a short time. Ask for a new one.",
  },
  invalid: {
    title: "This link doesn’t work",
    body: "It may have been used already. If you already deleted your account, there is nothing more to do. Otherwise, ask for a new link.",
  },
  other_browser: {
    title: "Open the link in the same browser",
    body: "For your security, the link only works in the browser where you asked for it. Ask for a new link here, or open the link in the browser you used.",
  },
  network: {
    title: "We couldn’t reach the server",
    body: "Check your connection and try again.",
    retry: true,
  },
  no_link: {
    title: "Sign in first",
    body: "To delete your account, ask for a sign-in link and open it from your email.",
  },
  session_expired: {
    title: "Your sign-in has expired",
    body: "Nothing was deleted. Ask for a new link to try again.",
  },
  already_deleted: {
    title: "This account is already deleted",
    body: "There is nothing more to do: the account and its data are gone.",
  },
};

async function signOutLocally() {
  try {
    await getSupabase()?.auth.signOut({ scope: "local" });
  } catch {
    // The session is only in this browser; nothing else to clean up.
  }
}

/** Reads the link from the address bar and signs in with it. */
async function resolveLink(): Promise<Phase> {
  const supabase = getSupabase();
  if (!supabase) return { name: "not_configured" };
  const params = readCallbackParams(window.location.search, window.location.hash);
  if (params.kind === "error") {
    window.history.replaceState(null, "", CALLBACK_PATH);
    return { name: "problem", problem: params.problem };
  }
  if (params.kind === "code") {
    const result = await exchangeCode(supabase, params.code);
    // The code is single-use: drop it from the address bar (and history)
    // unless a network error means it can still be retried.
    if (result.ok || result.problem !== "network") {
      window.history.replaceState(null, "", CALLBACK_PATH);
    }
    return result.ok
      ? { name: "confirm", email: result.email }
      : { name: "problem", problem: result.problem };
  }
  // No code: a reload after the exchange still has the session.
  try {
    const { data } = await supabase.auth.getSession();
    const email = data.session?.user?.email;
    return email ? { name: "confirm", email } : { name: "problem", problem: "no_link" };
  } catch {
    return { name: "problem", problem: "no_link" };
  }
}

/** Steps 2 and 3: exchange the link's code, confirm, delete, done. */
export function DeleteCallback() {
  const [phase, setPhase] = useState<Phase>({ name: "loading" });
  const [typed, setTyped] = useState("");

  useEffect(() => {
    let active = true;
    void resolveLink().then((next) => {
      if (active) setPhase(next);
    });
    return () => {
      active = false;
    };
  }, []);

  const retry = useCallback(() => {
    setPhase({ name: "loading" });
    void resolveLink().then(setPhase);
  }, []);

  async function onDelete(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (phase.name !== "confirm" || phase.busy || !isDeleteConfirmed(typed)) return;
    const supabase = getSupabase();
    const config = readSupabaseConfig();
    if (!supabase || !config) return;
    const email = phase.email;
    setPhase({ name: "confirm", email, busy: true });

    // getSession() refreshes the token if it has expired meanwhile.
    let accessToken: string | undefined;
    try {
      const { data } = await supabase.auth.getSession();
      accessToken = data.session?.access_token;
    } catch {
      setPhase({ name: "confirm", email, error: "network" });
      return;
    }
    if (!accessToken) {
      setPhase({ name: "problem", problem: "session_expired" });
      return;
    }

    const result = await deleteAccount({
      supabaseUrl: config.url,
      anonKey: config.anonKey,
      accessToken,
    });
    if (result.ok) {
      // No properties: never the email or the user id.
      track("delete_account_confirmed");
      await signOutLocally();
      setTyped("");
      setPhase({ name: "done" });
      return;
    }
    if (result.reason === "unauthorized") {
      // Either the token is no longer valid or the user is gone (deleted in
      // another tab or from the app). auth.getUser tells the two apart.
      let gone = false;
      try {
        const { error } = await supabase.auth.getUser();
        gone = error?.code === "user_not_found";
      } catch {
        gone = false;
      }
      await signOutLocally();
      setPhase({ name: "problem", problem: gone ? "already_deleted" : "session_expired" });
      return;
    }
    setPhase({ name: "confirm", email, error: result.reason });
  }

  async function onCancel() {
    await signOutLocally();
    setPhase({ name: "cancelled" });
  }

  if (phase.name === "loading") {
    return (
      <main id="main" className="card grape" aria-busy="true">
        <div className="mascot" aria-hidden="true">🦉</div>
        <h1>Checking your link…</h1>
        <p role="status">One moment.</p>
      </main>
    );
  }

  if (phase.name === "not_configured") {
    return (
      <main id="main" className="card error">
        <div className="mascot" aria-hidden="true">🛠️</div>
        <h1>Not available right now</h1>
        <p role="alert">This page is not configured yet.</p>
        <Fallback />
      </main>
    );
  }

  if (phase.name === "problem") {
    const copy = PROBLEM_COPY[phase.problem];
    const finished = phase.problem === "already_deleted";
    return (
      <main id="main" className={`card ${finished ? "success" : "error"}`} data-testid={`problem-${phase.problem}`}>
        <div className="mascot" aria-hidden="true">{finished ? "👋" : "🙈"}</div>
        <h1>{copy.title}</h1>
        <p role="alert">{copy.body}</p>
        <div className="actions">
          {copy.retry && (
            <button type="button" className="pill" onClick={retry}>
              Try again
            </button>
          )}
          {finished ? (
            <Link className="pill" href="/">Back to Perseveo</Link>
          ) : (
            <Link className={`pill${copy.retry ? " quiet" : ""}`} href="/delete-account">
              Ask for a new link
            </Link>
          )}
        </div>
        {!finished && <Fallback />}
      </main>
    );
  }

  if (phase.name === "done") {
    return (
      <main id="main" className="card success" data-testid="done">
        <div className="mascot" aria-hidden="true">👋</div>
        <h1>Your account is deleted</h1>
        <p role="status">
          Your Perseveo account and all its data are gone from our servers, and
          you are signed out here.
        </p>
        <p>
          If Perseveo is still installed on a phone, uninstall it to remove the
          copy saved on that device and its reminders.
        </p>
        <p>Thank you for trying Perseveo.</p>
        <Link className="pill" href="/">Back to Perseveo</Link>
      </main>
    );
  }

  if (phase.name === "cancelled") {
    return (
      <main id="main" className="card grape" data-testid="cancelled">
        <div className="mascot" aria-hidden="true">🦉</div>
        <h1>Nothing was deleted</h1>
        <p role="status">Your account is safe, and you are signed out of this page.</p>
        <Link className="pill" href="/">Back to Perseveo</Link>
      </main>
    );
  }

  const busy = Boolean(phase.busy);
  const confirmed = isDeleteConfirmed(typed);
  return (
    <main id="main" className="card wide danger-card" data-testid="confirm">
      <div className="mascot" aria-hidden="true">😢</div>
      <h1>Delete your account?</h1>
      <p>
        Signed in as <strong className="signed-in" data-testid="signed-in-email">{phase.email}</strong>
      </p>
      <p>This is permanent and cannot be undone. We will delete:</p>
      <DeletionList />
      <p>
        If Perseveo is installed on a phone, uninstall it afterwards to remove
        the copy saved on that device and its reminders.
      </p>
      <form onSubmit={onDelete}>
        <label htmlFor="confirm-word">
          Type <span className="confirm-word">{DELETE_WORD}</span> to confirm
        </label>
        <input
          id="confirm-word"
          name="confirm"
          type="text"
          autoComplete="off"
          autoCapitalize="characters"
          autoCorrect="off"
          spellCheck={false}
          placeholder={DELETE_WORD}
          value={typed}
          disabled={busy}
          onChange={(e) => setTyped(e.target.value)}
        />
        {phase.error === "network" && (
          <p className="alert" role="alert">
            We couldn&apos;t reach the server. Check your connection and try again.
          </p>
        )}
        {phase.error === "server" && (
          <p className="alert" role="alert">
            We couldn&apos;t delete your account. Please try again.
          </p>
        )}
        <button type="submit" className="pill danger" disabled={!confirmed || busy}>
          {busy ? "Deleting…" : "Delete my account"}
        </button>
      </form>
      <div className="actions">
        <button type="button" className="pill quiet" onClick={() => void onCancel()} disabled={busy}>
          Cancel
        </button>
      </div>
    </main>
  );
}
