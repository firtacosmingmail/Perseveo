/** Shared shapes for the data-driven marketing pages (lib/content/*). */

/** One question and answer. Feeds both the visible FAQ and the FAQPage JSON-LD. */
export type FaqItem = { q: string; a: string };

/**
 * An invented, illustrative person, shown with ExampleStory under the
 * "How people might use Perseveo" heading and always labelled "Example
 * story". Never a real customer, never a review: first name only (no
 * surname or company), no photo, avatar, rating or testimonial quote, and
 * no Review/AggregateRating/Testimonial structured data.
 */
export type ExampleStoryData = {
  /** First name only, e.g. "Maya". */
  name: string;
  /** Their situation, shown after the name: "preparing for finals". */
  situation: string;
  /** A short third-person paragraph: "Maya splits her week into…". */
  scenario: string;
};

/** The closing call to action above the store badges. */
export type Cta = { heading: string; body: string };
