import Image from "next/image";
import { PlatformStores } from "@/components/PlatformStores";
import { QR_TARGET, qrPath } from "@/lib/qr";
import { STORES, type Stores } from "@/lib/stores";

/*
  Official store badges, unmodified (public/badges/):
  - app-store.svg: Apple's "Download on the App Store", black, en-US, from
    Apple's marketing tools (toolbox.marketingtools.apple.com). 119.66 x 40.
  - google-play.png: Google's "Get it on Google Play", en, from
    play.google.com/intl/en_us/badges. 646 x 250 with transparent padding
    around the 564 x 168 badge; CSS offsets the padding so both badges have
    the same visible height (globals.css, .store-badge).
  Clicks are tracked by the AnalyticsProvider's click listener as
  `store_link_clicked` (store + the closest data-analytics-placement).
*/

export type StoreKey = "ios" | "android";

type BadgeProps = { stores?: Stores; /** Above the fold: don't lazy-load. */ eager?: boolean };

export function StoreBadge({ store, stores = STORES, eager = false }: BadgeProps & { store: StoreKey }) {
  const ios = store === "ios";
  const loading = eager ? "eager" : "lazy";
  return (
    <a className="store-badge" data-store={store} href={ios ? stores.appStoreUrl : stores.playStoreUrl} rel="noopener">
      {ios ? (
        <Image src="/badges/app-store.svg" alt="Download on the App Store" width={120} height={40} loading={loading} unoptimized />
      ) : (
        <Image src="/badges/google-play.png" alt="Get it on Google Play" width={646} height={250} loading={loading} unoptimized />
      )}
    </a>
  );
}

/** Both badges side by side; on phones CSS keeps only the phone's own store. */
export function StoreBadges(props: BadgeProps) {
  return (
    <div className="store-row">
      <StoreBadge store="ios" {...props} />
      <StoreBadge store="android" {...props} />
    </div>
  );
}

function Qr() {
  const { size, d } = qrPath(QR_TARGET);
  return (
    <div className="qr">
      <svg className="qr-code" viewBox={`-2 -2 ${size + 4} ${size + 4}`} width="88" height="88" role="img" aria-label="QR code that opens perseveo.csmf.ro on your phone" shapeRendering="crispEdges">
        <rect x="-2" y="-2" width={size + 4} height={size + 4} fill="#fff" />
        <path d={d} fill="#1b1b1f" />
      </svg>
      <p>On a computer? Scan to get it on your phone.</p>
    </div>
  );
}

/** The hero's call to action: both badges and a QR code on a computer, the phone's own store on a phone. */
export function HeroStoreCta({ stores = STORES }: { stores?: Stores }) {
  return (
    <div id="get" className="hero-cta" data-analytics-placement="hero">
      <PlatformStores>
        <StoreBadges stores={stores} eager />
        <Qr />
      </PlatformStores>
    </div>
  );
}

/** The closing band's badges. */
export function BandStoreCta({ stores = STORES }: { stores?: Stores }) {
  return (
    <div className="band-actions" data-analytics-placement="band">
      <PlatformStores>
        <StoreBadges stores={stores} />
      </PlatformStores>
    </div>
  );
}

/** A small text line with both stores (footer). */
export function GetTheAppLinks({ stores = STORES }: { stores?: Stores }) {
  return (
    <p className="get-the-app" data-analytics-placement="footer">
      Get the app:{" "}
      <a href={stores.appStoreUrl} rel="noopener">
        App Store
      </a>
      <span aria-hidden="true"> · </span>
      <a href={stores.playStoreUrl} rel="noopener">
        Google Play
      </a>
    </p>
  );
}
