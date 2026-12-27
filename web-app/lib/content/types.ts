/** Shared shapes for the data-driven marketing pages (lib/content/*). */

/** One question and answer. Feeds both the visible FAQ and the FAQPage JSON-LD. */
export type FaqItem = { q: string; a: string };

/**
 * An invented, illustrative person, shown with ExampleStory and always
 * labelled "Example story". Never a real customer, never a review: no
 * photo, no rating, no Review/AggregateRating structured data.
 */
export type ExampleStoryData = {
  /** First name + surname initial, e.g. "Ioana M.". */
  name: string;
  /** Who they are, e.g. "final-year medical student". */
  role: string;
  /** Their situation, one or two sentences. */
  scenario: string;
  /** A short first-person line about how they would use Perseveo (no quote marks). */
  quote: string;
};

/** The closing call to action above the store badges. */
export type Cta = { heading: string; body: string };
