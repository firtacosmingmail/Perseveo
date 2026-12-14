import { PlatformStores } from "@/components/PlatformStores";
import { QR_TARGET, qrPath } from "@/lib/qr";
import { anyStoreLive, NOTIFY_MAILTO, STORES, type Stores } from "@/lib/stores";

function AppleGlyph() {
  return (
    <svg aria-hidden="true" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
      <path d="M16 3c-1.2.1-2.6.9-3.3 2-.7.9-1.2 2.2-1 3.4 1.3.1 2.6-.7 3.4-1.7.7-1 1.1-2.2.9-3.7z" />
      <path d="M19 16.5c-.6 1.4-1 2-1.8 3.2-1.1 1.6-2.7 1.6-3.6 1-.9-.4-1.6-.5-2.6 0-1.4.7-2.6.5-3.6-1C5 17 4.3 12.5 6.2 10c1-1.4 2.5-2 3.8-2 1.3 0 2.2.7 3.3.7 1.1 0 1.8-.7 3.4-.7 1.1 0 2.4.6 3.3 1.7-2.9 1.6-2.4 5.7 0 6.8z" />
    </svg>
  );
}

function PlayGlyph() {
  return (
    <svg aria-hidden="true" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinejoin="round">
      <path d="M5 3.5v17l9-8.5z" />
      <path d="M5 3.5l12 6.8-3 2.2M5 20.5l12-6.8-3-1.2" />
      <path d="M17 10.3l3 1.7-3 1.7" />
    </svg>
  );
}

function Badge({ store, href }: { store: "ios" | "android"; href: string | null }) {
  const ios = store === "ios";
  const name = ios ? "App Store" : "Google Play";
  const lead = href ? (ios ? "Download on the" : "Get it on") : "Coming soon to";
  const inner = (
    <>
      {ios ? <AppleGlyph /> : <PlayGlyph />}
      <span className="badge-text">
        <span className="badge-lead">{lead}</span>
        <span className="badge-name">{name}</span>
      </span>
    </>
  );
  if (!href) {
    return (
      <span className="store-badge soon" data-store={store}>
        {inner}
      </span>
    );
  }
  return (
    <a className="store-badge" data-store={store} href={href}>
      {inner}
    </a>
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

/** The hero's call to action: store badges when live, "coming soon" and an email heads-up until then. */
export function HeroStoreCta({ stores = STORES }: { stores?: Stores }) {
  const live = anyStoreLive(stores);
  return (
    <div id="get" className="hero-cta" data-analytics-placement="hero">
      {live ? (
        <PlatformStores>
          <div className="store-row">
            {stores.appStoreUrl && <Badge store="ios" href={stores.appStoreUrl} />}
            {stores.playStoreUrl && <Badge store="android" href={stores.playStoreUrl} />}
          </div>
          <Qr />
        </PlatformStores>
      ) : (
        <>
          <div className="store-row">
            <Badge store="ios" href={null} />
            <Badge store="android" href={null} />
          </div>
          <a className="notify-cta" href={NOTIFY_MAILTO}>
            <svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
              <path d="M4 6h16v12H4z" />
              <path d="M4 7l8 6 8-6" />
            </svg>
            Email me when it’s out
          </a>
        </>
      )}
    </div>
  );
}

/** The closing band's buttons. */
export function BandStoreCta({ stores = STORES }: { stores?: Stores }) {
  if (!anyStoreLive(stores)) {
    return (
      <div className="band-actions" data-analytics-placement="band">
        <a className="band-button" href={NOTIFY_MAILTO}>
          Email me when it’s out
        </a>
      </div>
    );
  }
  return (
    <PlatformStores>
      <div className="band-actions" data-analytics-placement="band">
        {stores.appStoreUrl && (
          <a className="band-button" data-store="ios" href={stores.appStoreUrl}>
            Download on the App Store
          </a>
        )}
        {stores.playStoreUrl && (
          <a className="band-button" data-store="android" href={stores.playStoreUrl}>
            Get it on Google Play
          </a>
        )}
      </div>
    </PlatformStores>
  );
}
