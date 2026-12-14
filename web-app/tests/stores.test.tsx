import { act, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { BandStoreCta, GetTheAppLinks, HeroStoreCta } from "@/components/StoreCta";
import { QR_TARGET, qrPath } from "@/lib/qr";
import { detectPlatform, STORES, storeUrls, type Stores } from "@/lib/stores";

const OTHER: Stores = {
  appStoreId: "123",
  appStoreUrl: "https://apps.apple.com/app/id123",
  playStoreUrl: "https://play.google.com/store/apps/details?id=com.example",
};

const IPHONE = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148";
const ANDROID = "Mozilla/5.0 (Linux; Android 15; SM-S928B) AppleWebKit/537.36 Chrome/131 Mobile Safari/537.36";
const MAC = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Version/18.0 Safari/605.1.15";

describe("detectPlatform", () => {
  it("tells iPhone, iPad, Android and computers apart", () => {
    expect(detectPlatform(IPHONE)).toBe("ios");
    expect(detectPlatform(ANDROID)).toBe("android");
    expect(detectPlatform(MAC)).toBe("other");
    // iPadOS Safari reports a Mac user agent, but has touch.
    expect(detectPlatform(MAC, 5)).toBe("ios");
    expect(detectPlatform("Mozilla/5.0 (Windows NT 10.0; Win64; x64)")).toBe("other");
  });
});

describe("store config", () => {
  it("points at the live, region-less listings", () => {
    expect(STORES).toEqual({
      appStoreId: "6840350118",
      appStoreUrl: "https://apps.apple.com/app/perseveo/id6840350118",
      playStoreUrl: "https://play.google.com/store/apps/details?id=ro.csm.perseveo",
    });
    expect(storeUrls()).toEqual([STORES.appStoreUrl, STORES.playStoreUrl]);
  });
});

describe("qrPath", () => {
  it("encodes the site URL as a square module grid", () => {
    const { size, d } = qrPath(QR_TARGET);
    expect(size).toBeGreaterThanOrEqual(21);
    expect(d).toMatch(/^M\d+ \d+h1v1h-1z/);
  });
});

describe("HeroStoreCta", () => {
  const ua = vi.spyOn(navigator, "userAgent", "get");
  afterEach(() => ua.mockReset());

  it("shows both official badges and the QR code on a computer", async () => {
    ua.mockReturnValue(MAC);
    await act(async () => {
      render(<HeroStoreCta />);
    });
    const ios = screen.getByRole("link", { name: "Download on the App Store" });
    const play = screen.getByRole("link", { name: "Get it on Google Play" });
    expect(ios).toHaveAttribute("href", STORES.appStoreUrl);
    expect(play).toHaveAttribute("href", STORES.playStoreUrl);
    for (const a of [ios, play]) expect(a).toHaveAttribute("rel", "noopener");
    expect(screen.getByRole("img", { name: "Download on the App Store" }).getAttribute("src")).toContain("/badges/app-store.svg");
    expect(screen.getByRole("img", { name: "Get it on Google Play" }).getAttribute("src")).toContain("/badges/google-play.png");
    expect(screen.getByRole("img", { name: /qr code/i })).toBeInTheDocument();
    expect(document.querySelector(".platform-stores")).toHaveAttribute("data-platform", "other");
    expect(document.querySelector("[data-analytics-placement]")).toHaveAttribute("data-analytics-placement", "hero");
  });

  it("marks an iPhone so CSS shows only the App Store", async () => {
    ua.mockReturnValue(IPHONE);
    await act(async () => {
      render(<HeroStoreCta />);
    });
    expect(document.querySelector(".platform-stores")).toHaveAttribute("data-platform", "ios");
  });

  it("has no pre-launch leftovers", () => {
    render(<HeroStoreCta />);
    expect(screen.queryByText(/coming soon/i)).toBeNull();
    expect(screen.queryByRole("link", { name: /email me/i })).toBeNull();
  });

  it("can take other listings", () => {
    render(<HeroStoreCta stores={OTHER} />);
    expect(screen.getByRole("link", { name: "Download on the App Store" })).toHaveAttribute("href", OTHER.appStoreUrl);
    expect(screen.getByRole("link", { name: "Get it on Google Play" })).toHaveAttribute("href", OTHER.playStoreUrl);
  });
});

describe("BandStoreCta", () => {
  it("shows both official badges in the band placement", () => {
    render(<BandStoreCta />);
    expect(screen.getByRole("link", { name: "Download on the App Store" })).toHaveAttribute("href", STORES.appStoreUrl);
    expect(screen.getByRole("link", { name: "Get it on Google Play" })).toHaveAttribute("href", STORES.playStoreUrl);
    expect(document.querySelector("[data-analytics-placement]")).toHaveAttribute("data-analytics-placement", "band");
  });
});

describe("GetTheAppLinks", () => {
  it("links both stores in the footer placement", () => {
    render(<GetTheAppLinks />);
    expect(screen.getByRole("link", { name: "App Store" })).toHaveAttribute("href", STORES.appStoreUrl);
    expect(screen.getByRole("link", { name: "Google Play" })).toHaveAttribute("href", STORES.playStoreUrl);
    expect(document.querySelector("[data-analytics-placement]")).toHaveAttribute("data-analytics-placement", "footer");
  });
});
