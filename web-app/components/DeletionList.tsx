/**
 * What account-delete removes. Matches the app's DeleteAccountDialog
 * (lib/features/profile/profile_screen.dart) and privacy policy section 10;
 * keep the three in step.
 */
export const DELETED_ITEMS: ReadonlyArray<readonly [emoji: string, text: string]> = [
  ["🗑️", "Your habits and check-ins"],
  ["🎯", "Your projects and goals"],
  ["🗓️", "Your plans, plan tasks, time blocks and attended marks"],
  ["⏱️", "Your focus sessions and session changes"],
  ["📝", "Your goal setup answers"],
  ["💖", "Your saved quotes and progress counters"],
  ["👤", "Your profile and your login"],
];

export function DeletionList() {
  return (
    <ul className="deletion-list" data-testid="deletion-list">
      {DELETED_ITEMS.map(([emoji, text]) => (
        <li key={text}>
          <span aria-hidden="true">{emoji}</span>
          <span>{text}</span>
        </li>
      ))}
    </ul>
  );
}
