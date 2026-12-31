import { PlatformStores } from "@/components/PlatformStores";
import { StoreBadges } from "@/components/StoreCta";
import { PLANS, PRICE_NOTE, TRIAL_LINE } from "@/lib/landing";
import { STORES, type Stores } from "@/lib/stores";

/*
  The landing page's "Plans" section: Free and Perseveo Plus side by side
  (stacked on phones), the trial line and the store badges. Copy and prices
  live in lib/landing.ts. Badge clicks are tracked as `store_link_clicked`
  with placement "pricing" (the data attribute below).
*/
export function Pricing({ stores = STORES }: { stores?: Stores }) {
  return (
    <section id="plans" className="pricing" aria-labelledby="plans-title">
      <h2 id="plans-title">Plans</h2>
      <p className="pricing-lead">Start free with one goal. Go Plus when you want more of them.</p>
      <div className="plan-grid">
        {PLANS.map((p) => (
          <article key={p.id} className={`plan plan-${p.id}`} aria-labelledby={`plan-${p.id}-title`}>
            <h3 id={`plan-${p.id}-title`}>{p.name}</h3>
            <p className="plan-summary">{p.summary}</p>
            <p className="plan-price">{p.price}</p>
            <p className="plan-price-note">{p.priceNote}</p>
            <ul className="plan-features">
              {p.features.map((f) => (
                <li key={f}>{f}</li>
              ))}
            </ul>
          </article>
        ))}
      </div>
      <p className="pricing-trial">{TRIAL_LINE}</p>
      <p className="pricing-note">{PRICE_NOTE}</p>
      <div className="pricing-actions" data-analytics-placement="pricing">
        <PlatformStores>
          <StoreBadges stores={stores} />
        </PlatformStores>
      </div>
    </section>
  );
}
