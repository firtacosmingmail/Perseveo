"use client";

import { useEffect, useState } from "react";
import { detectPlatform, type Platform } from "@/lib/stores";

/**
 * Marks its children with the visitor's platform. CSS then shows an iPhone
 * only the App Store, an Android phone only Google Play, and a computer
 * both plus the QR code. Before hydration everyone sees both (no flash of
 * nothing, works without JavaScript).
 */
export function PlatformStores({ children }: { children: React.ReactNode }) {
  const [platform, setPlatform] = useState<Platform>("other");
  useEffect(() => {
    // Reading the user agent is only possible after mount.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setPlatform(detectPlatform(navigator.userAgent, navigator.maxTouchPoints));
  }, []);
  return (
    <div className="platform-stores" data-platform={platform}>
      {children}
    </div>
  );
}
