import { notes, safari } from "./apps";
import Flash from "./desktop/Flash";
import Hud from "./desktop/Hud";
import type { Gesture } from "./pad/Pad";
import type { Scene } from "./scene";

/** A moment the demo cycles. Without `after` there is nothing to draw. */
export interface Example {
  gesture: Gesture;
  action: string;
  combination?: string;
  after?: Scene;
}

export const AT_REST: Scene = { app: "Safari", showing: [safari()] };

// No two moments may look like the same event. The lock stays last: the stage is put back
// behind its darkness.
export const examples: Example[] = [
  {
    gesture: { fingers: 3, taps: 1 },
    action: "Middle-click a link",
    after: { app: "Safari", showing: [safari({ opened: true })] },
  },
  {
    gesture: { fingers: 4, taps: 1 },
    action: "Pause the music",
    combination: "⏯",
    after: {
      app: "Safari",
      showing: [safari({ opened: true })],
      passing: [<Hud key="playback" playing={false} />],
    },
  },
  {
    gesture: { fingers: 5, taps: 1 },
    action: "Show Reader",
    combination: "⇧⌘R",
    after: { app: "Safari", showing: [safari({ opened: true, reader: true })] },
  },
  {
    gesture: { fingers: 3, taps: 2 },
    action: "Take a screenshot",
    combination: "⇧⌘3",
    after: {
      app: "Safari",
      showing: [safari({ opened: true, reader: true })],
      passing: [<Flash key="flash" />],
    },
  },
  {
    gesture: { fingers: 4, taps: 2 },
    action: "Open an app",
    after: { app: "Notes", showing: [notes()] },
  },
  {
    gesture: { fingers: 5, taps: 2 },
    action: "Start dictating",
    combination: "fn",
    after: { app: "Notes", showing: [notes({ dictating: true })] },
  },
  {
    gesture: { fingers: 3, taps: 3 },
    action: "Lock the screen",
    combination: "⌃⌘Q",
    after: { app: "Notes", showing: [notes({ dictating: true })], locked: true },
  },
];

/** Moments shown only on pages that ask for them by name. */
export const extra: Example[] = [
  {
    gesture: { fingers: 3, taps: 1 },
    action: "Middle-click a tab to close it",
    after: { app: "Safari", showing: [safari()] },
  },
];

export const shown = examples.filter((example) => example.after);

export const byName = (actions: string[]) =>
  [...examples, ...extra].filter(
    (example) => example.after && actions.includes(example.action),
  );
