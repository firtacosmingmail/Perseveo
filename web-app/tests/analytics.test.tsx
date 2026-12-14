import { act, render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { AnalyticsProvider } from "@/components/AnalyticsProvider";
import { RequestLinkForm } from "@/components/RequestLinkForm";
import { SiteFooter } from "@/components/SiteFooter";
import { BandStoreCta, HeroStoreCta } from "@/components/StoreCta";
import {
  CONSENT_KEY,
  classifyLink,
  readAnalyticsConfig,
  sanitizeEvent,
  sanitizeUrl,
} from "@/lib/analytics";
import { resetAnalyticsForTests, track } from "@/lib/posthog";

const ph = vi.hoisted(() => ({
  init: vi.fn(),
  capture: vi.fn(),
  set_config: vi.fn(),
  opt_out_capturing: vi.fn(),
  opt_in_capturing: vi.fn(),
}));
vi.mock("posthog-js", () => ({ default: ph }));

const nav = vi.hoisted(() => ({ pathname: "/" }));
vi.mock("next/navigation", () => ({ usePathname: () => nav.pathname }));

const signInWithOtp = vi.fn();
vi.mock("@/lib/supabase", () => ({
  getSupabase: () => ({ auth: { signInWithOtp } }),
}));

function renderSite(children: React.ReactNode = <main>page</main>) {
  return render(
    <AnalyticsProvider>
      {children}
      <SiteFooter />
    </AnalyticsProvider>,
  );
}

function pageviews() {
  return ph.capture.mock.calls.filter(([name]) => name === "$pageview");
}

beforeEach(() => {
  for (const fn of Object.values(ph)) fn.mockReset();
  signInWithOtp.mockReset();
  resetAnalyticsForTests();
  window.localStorage.clear();
  nav.pathname = "/";
  window.history.replaceState(null, "", "/");
  vi.stubEnv("NEXT_PUBLIC_POSTHOG_KEY", "phc_test_key");
  vi.stubEnv("NEXT_PUBLIC_POSTHOG_HOST", "");
});

afterEach(() => {
  vi.unstubAllEnvs();
});

describe("without a key", () => {
  it("loads nothing: no init, no banner, no Cookie settings, no events", () => {
    vi.stubEnv("NEXT_PUBLIC_POSTHOG_KEY", "");
    expect(readAnalyticsConfig()).toBeNull();
    renderSite();
    expect(ph.init).not.toHaveBeenCalled();
    expect(screen.queryByTestId("cookie-banner")).toBeNull();
    expect(screen.queryByRole("button", { name: /cookie settings/i })).toBeNull();
    track("delete_account_confirmed");
    expect(ph.capture).not.toHaveBeenCalled();
  });
});

describe("config", () => {
  it("defaults the host to PostHog EU", () => {
    expect(readAnalyticsConfig()).toEqual({ key: "phc_test_key", host: "https://eu.i.posthog.com" });
  });
});

describe("consent banner", () => {
  it("before a choice: memory persistence, banner shown, cookieless pageview", () => {
    renderSite();
    expect(ph.init).toHaveBeenCalledTimes(1);
    const [key, options] = ph.init.mock.calls[0];
    expect(key).toBe("phc_test_key");
    expect(options).toMatchObject({
      api_host: "https://eu.i.posthog.com",
      persistence: "memory",
      autocapture: false,
      capture_pageview: false,
      disable_session_recording: true,
      cross_subdomain_cookie: false,
    });
    expect(screen.getByTestId("cookie-banner")).toBeInTheDocument();
    expect(pageviews()).toHaveLength(1);
    expect(window.localStorage.getItem(CONSENT_KEY)).toBeNull();
  });

  it("Accept switches to cookie/localStorage persistence and remembers it", async () => {
    const user = userEvent.setup();
    const { unmount } = renderSite();
    await user.click(screen.getByRole("button", { name: /^accept$/i }));
    expect(ph.set_config).toHaveBeenCalledWith({ persistence: "localStorage+cookie" });
    expect(window.localStorage.getItem(CONSENT_KEY)).toBe("granted");
    expect(screen.queryByTestId("cookie-banner")).toBeNull();
    unmount();

    // Next visit: starts with persistent storage, no banner.
    resetAnalyticsForTests();
    ph.init.mockReset();
    renderSite();
    expect(ph.init.mock.calls[0][1]).toMatchObject({ persistence: "localStorage+cookie" });
    expect(screen.queryByTestId("cookie-banner")).toBeNull();
  });

  it("Decline opts out, stops events and is remembered; PostHog isn't loaded next time", async () => {
    const user = userEvent.setup();
    document.cookie = "ph_phc_test_key_posthog=x; path=/";
    const { unmount } = renderSite();
    await user.click(screen.getByRole("button", { name: /^decline$/i }));
    expect(ph.opt_out_capturing).toHaveBeenCalledTimes(1);
    expect(window.localStorage.getItem(CONSENT_KEY)).toBe("denied");
    expect(document.cookie).not.toContain("ph_phc_test_key_posthog");
    ph.capture.mockReset();
    track("delete_account_confirmed");
    expect(ph.capture).not.toHaveBeenCalled();
    unmount();

    resetAnalyticsForTests();
    ph.init.mockReset();
    renderSite();
    expect(ph.init).not.toHaveBeenCalled();
    expect(ph.capture).not.toHaveBeenCalled();
    expect(screen.queryByTestId("cookie-banner")).toBeNull();
  });

  it("Cookie settings in the footer reopens the banner with the current choice and can change it", async () => {
    window.localStorage.setItem(CONSENT_KEY, "denied");
    const user = userEvent.setup();
    renderSite();
    expect(screen.queryByTestId("cookie-banner")).toBeNull();
    const footer = screen.getByRole("contentinfo");
    await user.click(within(footer).getByRole("button", { name: /cookie settings/i }));
    expect(screen.getByTestId("cookie-current")).toHaveTextContent(/declined/i);
    await user.click(screen.getByRole("button", { name: /^accept$/i }));
    expect(ph.init).toHaveBeenCalledTimes(1);
    expect(ph.init.mock.calls[0][1]).toMatchObject({ persistence: "localStorage+cookie" });
    expect(pageviews()).toHaveLength(1);
    expect(window.localStorage.getItem(CONSENT_KEY)).toBe("granted");
  });
});

describe("pageviews", () => {
  it("sends one per route, including client-side navigation", () => {
    const { rerender } = renderSite();
    expect(pageviews()).toHaveLength(1);
    nav.pathname = "/support";
    window.history.pushState(null, "", "/support");
    rerender(
      <AnalyticsProvider>
        <main>page</main>
        <SiteFooter />
      </AnalyticsProvider>,
    );
    expect(pageviews()).toHaveLength(2);
    expect(pageviews()[1][1]).toEqual({ $current_url: "http://localhost:3000/support" });
  });

  it("strips the sign-in code from the delete-account callback URL", () => {
    nav.pathname = "/delete-account/callback";
    window.history.replaceState(null, "", "/delete-account/callback?code=secret-code#x=1");
    renderSite();
    expect(pageviews()[0][1]).toEqual({ $current_url: "http://localhost:3000/delete-account/callback" });
  });
});

describe("sanitizing", () => {
  it("removes query and hash only from callback URLs", () => {
    expect(sanitizeUrl("https://perseveo.csmf.ro/delete-account/callback?code=abc")).toBe(
      "https://perseveo.csmf.ro/delete-account/callback",
    );
    expect(sanitizeUrl("https://perseveo.csmf.ro/?utm_source=x")).toBe("https://perseveo.csmf.ro/?utm_source=x");
  });

  it("cleans every property of an outgoing event", () => {
    const event = sanitizeEvent({
      properties: {
        $current_url: "https://perseveo.csmf.ro/delete-account/callback?code=abc",
        $referrer: "https://perseveo.csmf.ro/delete-account/callback?code=abc",
        n: 1,
      },
      $set_once: { $initial_current_url: "https://perseveo.csmf.ro/delete-account/callback?code=abc" },
    });
    expect(JSON.stringify(event)).not.toContain("code=abc");
  });
});

describe("events", () => {
  it("classifies store and mailto links without personal data", () => {
    expect(classifyLink("https://apps.apple.com/app/id1", "hero")).toEqual({
      event: "store_link_clicked",
      properties: { store: "app_store", placement: "hero" },
    });
    expect(classifyLink("https://play.google.com/store/apps/details?id=x")?.properties).toEqual({
      store: "google_play",
      placement: "page",
    });
    expect(classifyLink("mailto:vvsoftware2022@gmail.com?subject=Perseveo%20support")?.properties).toEqual({
      topic: "support",
      placement: "page",
    });
    expect(classifyLink("mailto:a@b.c?subject=Perseveo%20account%20deletion")?.properties).toEqual({
      topic: "account_deletion",
      placement: "page",
    });
    expect(classifyLink("/privacy")).toBeNull();
  });

  describe("store badges", () => {
    // jsdom can't navigate: stop the click after the provider has seen it.
    const stop = (e: Event) => e.preventDefault();
    beforeEach(() => window.addEventListener("click", stop));
    afterEach(() => window.removeEventListener("click", stop));

    it("tracks clicks on the hero and band badges with store and placement", async () => {
      const user = userEvent.setup();
      renderSite(
        <>
          <HeroStoreCta />
          <BandStoreCta />
        </>,
      );
      const [heroIos, bandIos] = screen.getAllByRole("link", { name: "Download on the App Store" });
      const [heroPlay, bandPlay] = screen.getAllByRole("link", { name: "Get it on Google Play" });
      await user.click(heroIos);
      expect(ph.capture).toHaveBeenLastCalledWith("store_link_clicked", { store: "app_store", placement: "hero" });
      await user.click(heroPlay);
      expect(ph.capture).toHaveBeenLastCalledWith("store_link_clicked", { store: "google_play", placement: "hero" });
      await user.click(bandIos);
      expect(ph.capture).toHaveBeenLastCalledWith("store_link_clicked", { store: "app_store", placement: "band" });
      await user.click(bandPlay);
      expect(ph.capture).toHaveBeenLastCalledWith("store_link_clicked", { store: "google_play", placement: "band" });
    });

    it("tracks the footer's Get the app links", async () => {
      const user = userEvent.setup();
      renderSite();
      const footer = within(screen.getByRole("contentinfo"));
      await user.click(footer.getByRole("link", { name: "App Store" }));
      expect(ph.capture).toHaveBeenLastCalledWith("store_link_clicked", { store: "app_store", placement: "footer" });
      await user.click(footer.getByRole("link", { name: "Google Play" }));
      expect(ph.capture).toHaveBeenLastCalledWith("store_link_clicked", { store: "google_play", placement: "footer" });
    });
  });

  it("tracks a support mailto click", async () => {
    const user = userEvent.setup();
    renderSite(
      <a href="mailto:vvsoftware2022@gmail.com?subject=Perseveo%20support" onClick={(e) => e.preventDefault()}>
        Email support
      </a>,
    );
    await user.click(screen.getByRole("link", { name: /email support/i }));
    expect(ph.capture).toHaveBeenCalledWith("support_email_clicked", { topic: "support", placement: "page" });
  });

  it("sends delete_account_link_requested without the email", async () => {
    signInWithOtp.mockResolvedValue({ data: {}, error: null });
    const user = userEvent.setup();
    renderSite(<RequestLinkForm />);
    await user.type(screen.getByLabelText(/your account's email/i), "me@example.com");
    await act(async () => {
      await user.click(screen.getByRole("button", { name: /email me a sign-in link/i }));
    });
    await screen.findByTestId("link-sent");
    expect(ph.capture).toHaveBeenCalledWith("delete_account_link_requested", undefined);
    expect(JSON.stringify(ph.capture.mock.calls)).not.toContain("example.com");
  });
});
