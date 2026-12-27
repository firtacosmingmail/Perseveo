import type { ExampleStoryData } from "@/lib/content/types";

export const STORIES_HEADING = "How people might use Perseveo";
export const STORIES_NOTE = "Illustrative examples, not customer reviews.";

/**
 * One invented, illustrative person: first name, situation and a short
 * third-person scenario, under a small visible "Example story" label.
 * Deliberately no surname, company, photo, avatar, rating, testimonial
 * quote or Review/AggregateRating/Testimonial markup.
 */
export function ExampleStory({ story }: { story: ExampleStoryData }) {
  return (
    <article className="example-story">
      <p className="example-story-label">Example story</p>
      <h3>
        {story.name}, {story.situation}
      </h3>
      <p className="example-story-scenario">{story.scenario}</p>
    </article>
  );
}

/** The "How people might use Perseveo" section: heading, the visible note, then the stories. */
export function ExampleStories({ stories, id = "stories" }: { stories: ExampleStoryData[]; id?: string }) {
  if (stories.length === 0) return null;
  return (
    <section className="stories" aria-labelledby={`${id}-title`}>
      <h2 id={`${id}-title`}>{STORIES_HEADING}</h2>
      <p className="stories-note">{STORIES_NOTE}</p>
      <div className="stories-grid">
        {stories.map((s) => (
          <ExampleStory key={s.name} story={s} />
        ))}
      </div>
    </section>
  );
}
