"use client";

import Image from "next/image";
import { useEffect, useState } from "react";
import { detectPlatform, type Stores } from "@/lib/stores";

/**
 * Phones only (CSS hides it from 768px): a bar at the bottom with the
 * store for this phone, shown once the hero's buttons (#get) scroll away.
 * Rendered only when a store listing is live.
 */
export function StickyInstallBar({ stores }: { stores: Stores }) {
  const [visible, setVisible] = useState(false);
  const [href, setHref] = useState<string | null>(stores.appStoreUrl ?? stores.playStoreUrl);

  useEffect(() => {
    const p = detectPlatform(navigator.userAgent, navigator.maxTouchPoints);
    const pick = p === "android" ? stores.playStoreUrl ?? stores.appStoreUrl : stores.appStoreUrl ?? stores.playStoreUrl;
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setHref(pick);
    const target = document.getElementById("get");
    if (!target || typeof IntersectionObserver === "undefined") return;
    const io = new IntersectionObserver(([entry]) => {
      setVisible(!entry.isIntersecting && entry.boundingClientRect.top < 0);
    });
    io.observe(target);
    return () => io.disconnect();
  }, [stores]);

  if (!href) return null;
  return (
    <div className="sticky-install" data-analytics-placement="sticky_bar" data-visible={visible} aria-hidden={!visible}>
      <Image src="/logo-96.png" alt="" width={40} height={40} className="sticky-icon" />
      <div className="sticky-text">
        <strong>Perseveo</strong>
        <span>Free · iOS &amp; Android</span>
      </div>
      <a href={href} tabIndex={visible ? 0 : -1}>
        Get the app
      </a>
    </div>
  );
}
