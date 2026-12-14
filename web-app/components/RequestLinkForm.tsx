"use client";

import { useState, type FormEvent } from "react";
import { CALLBACK_PATH, readSupabaseConfig } from "@/lib/config";
import { isPlausibleEmail, requestDeleteLink } from "@/lib/requestLink";
import { track } from "@/lib/posthog";
import { getSupabase } from "@/lib/supabase";

type State =
  | { step: "form"; invalid?: boolean; networkError?: boolean }
  | { step: "sending" }
  | { step: "sent"; email: string };

/** Step 1: ask for a sign-in link. */
export function RequestLinkForm() {
  const [email, setEmail] = useState("");
  const [state, setState] = useState<State>({ step: "form" });

  if (!readSupabaseConfig()) {
    return (
      <p className="alert" role="alert">
        This page is not configured yet. Please use the fallback below.
      </p>
    );
  }

  async function onSubmit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!isPlausibleEmail(email)) {
      setState({ step: "form", invalid: true });
      return;
    }
    const supabase = getSupabase();
    if (!supabase) return;
    setState({ step: "sending" });
    const redirectTo = `${window.location.origin}${CALLBACK_PATH}`;
    const result = await requestDeleteLink(supabase, email, redirectTo);
    // No properties: never the email or anything about the account.
    if (result === "sent") track("delete_account_link_requested");
    setState(
      result === "sent"
        ? { step: "sent", email: email.trim() }
        : { step: "form", networkError: true },
    );
  }

  if (state.step === "sent") {
    return (
      <div className="notice" role="status" data-testid="link-sent">
        <p>
          <strong>Check your inbox.</strong> If an account exists for{" "}
          <strong className="signed-in">{state.email}</strong>, we sent a
          sign-in link to it.
        </p>
        <p>
          Open the link on this device, in this browser. It works once and
          expires after a while. Check your spam folder too.
        </p>
        <div className="actions">
          <button
            type="button"
            className="pill quiet"
            onClick={() => setState({ step: "form" })}
          >
            Use a different email
          </button>
        </div>
      </div>
    );
  }

  const sending = state.step === "sending";
  const invalid = state.step === "form" && state.invalid;
  const networkError = state.step === "form" && state.networkError;

  return (
    <form onSubmit={onSubmit} noValidate>
      <label htmlFor="email">Your account&apos;s email</label>
      <input
        id="email"
        name="email"
        type="email"
        autoComplete="email"
        inputMode="email"
        required
        value={email}
        disabled={sending}
        aria-invalid={invalid || undefined}
        aria-describedby={invalid ? "email-error" : undefined}
        onChange={(e) => setEmail(e.target.value)}
      />
      {invalid && (
        <p id="email-error" className="field-error">
          Enter a valid email address.
        </p>
      )}
      {networkError && (
        <p className="alert" role="alert">
          We couldn&apos;t reach the server. Check your connection and try again.
        </p>
      )}
      <button type="submit" className="pill" disabled={sending}>
        {sending ? "Sending…" : "Email me a sign-in link"}
      </button>
    </form>
  );
}
