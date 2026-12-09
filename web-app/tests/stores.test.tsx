import { act, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { BandStoreCta, HeroStoreCta } from "@/components/StoreCta";
import { QR_TARGET, qrPath } from "@/lib/qr";
import { anyStoreLive, detectPlatform, storeUrls, type Stores } from "@/lib/stores";

const LIVE: Stores = {
  appStoreId: "123",
  appStoreUrl: "https://apps.apple.com/app/id123",
  playStoreUrl: "https://play.google.com/store/apps/details?id=com.vvs.habitquest",
};
const NONE: Stores = { appStoreId: null, appStoreUrl: null, playStoreUrl: null };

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
  it("is not live until a store URL is set", () => {
    expect(anyStoreLive(NONE)).toBe(false);
    expect(storeUrls(NONE)).toEqual([]);
    expect(anyStoreLive(LIVE)).toBe(true);
    expect(storeUrls(LIVE)).toHaveLength(2);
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

  it("shows both stores and the QR code on a computer once live", async () => {
    ua.mockReturnValue(MAC);
    await act(async () => {
      render(<HeroStoreCta stores={LIVE} />);
    });
    expect(screen.getByRole("link", { name: /app store/i })).toHaveAttribute("href", LIVE.appStoreUrl);
    expect(screen.getByRole("link", { name: /google play/i })).toHaveAttribute("href", LIVE.playStoreUrl);
    expect(screen.getByRole("img", { name: /qr code/i })).toBeInTheDocument();
    expect(document.querySelector(".platform-stores")).toHaveAttribute("data-platform", "other");
  });

  it("marks an iPhone so CSS shows only the App Store", async () => {
    ua.mockReturnValue(IPHONE);
    await act(async () => {
      render(<HeroStoreCta stores={LIVE} />);
    });
    expect(document.querySelector(".platform-stores")).toHaveAttribute("data-platform", "ios");
  });

  it("before launch: no store links, coming soon, and an email heads-up", () => {
    render(<HeroStoreCta stores={NONE} />);
    expect(screen.queryByRole("link", { name: /app store|google play/i })).toBeNull();
    expect(screen.getAllByText("Coming soon to")).toHaveLength(2);
    expect(screen.getByRole("link", { name: /email me/i }).getAttribute("href")).toMatch(/^mailto:/);
    expect(screen.queryByRole("img", { name: /qr code/i })).toBeNull();
  });
});

describe("BandStoreCta", () => {
  it("links both stores when live, the email heads-up before", () => {
    const { unmount } = render(<BandStoreCta stores={LIVE} />);
    expect(screen.getByRole("link", { name: "Download on the App Store" })).toHaveAttribute("href", LIVE.appStoreUrl);
    expect(screen.getByRole("link", { name: "Get it on Google Play" })).toHaveAttribute("href", LIVE.playStoreUrl);
    unmount();
    render(<BandStoreCta stores={NONE} />);
    expect(screen.getByRole("link", { name: /email me/i })).toBeInTheDocument();
  });
});
