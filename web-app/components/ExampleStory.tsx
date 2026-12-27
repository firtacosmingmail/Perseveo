import type { ExampleStoryData } from "@/lib/content/types";

/**
 * One invented, illustrative person: name, scenario and quote, always under
 * a visible "Example story" label. Deliberately no photo, no stars and no
 * Review/AggregateRating markup: these are not customer reviews.
 */
export function ExampleStory({ story }: { story: ExampleStoryData }) {
  return (
    <figure className="example-story">
      <p className="example-story-label">Example story</p>
      <figcaption>
        <strong>{story.name}</strong>, {story.role}
      </figcaption>
      <p className="example-story-scenario">{story.scenario}</p>
      <blockquote>
        <p>“{story.quote}”</p>
      </blockquote>
    </figure>
  );
}

/** A heading, a one-line disclaimer and the stories in a grid. */
export function ExampleStories({ stories, id = "stories" }: { stories: ExampleStoryData[]; id?: string }) {
  if (stories.length === 0) return null;
  return (
    <section className="stories" aria-labelledby={`${id}-title`}>
      <h2 id={`${id}-title`}>Example stories</h2>
      <p className="stories-note">Illustrations of how someone could use Perseveo. These are not real customers or reviews.</p>
      <div className="stories-grid">
        {stories.map((s) => (
          <ExampleStory key={s.name} story={s} />
        ))}
      </div>
    </section>
  );
}
