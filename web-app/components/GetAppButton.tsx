"use client";

import { useEffect, useState } from "react";
import { detectPlatform, STORES, type Stores } from "@/lib/stores";

/**
 * A text button to the app ("Book my first week free"). On an iPhone or
 * Android phone it opens that phone's store; on a computer (and before
 * hydration) it jumps to the hero's badges and QR code (#get). Store clicks
 * are tracked like the badges, with the closest data-analytics-placement.
 */
export function GetAppButton({ children, stores = STORES }: { children: React.ReactNode; stores?: Stores }) {
  const [href, setHref] = useState("#get");
  useEffect(() => {
    const p = detectPlatform(navigator.userAgent, navigator.maxTouchPoints);
    // Reading the user agent is only possible after mount.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    if (p !== "other") setHref(p === "ios" ? stores.appStoreUrl : stores.playStoreUrl);
  }, [stores]);
  return (
    <a className="pill get-app-button" href={href} rel={href.startsWith("#") ? undefined : "noopener"}>
      {children}
    </a>
  );
}
