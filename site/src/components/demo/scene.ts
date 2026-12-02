import type { ComponentChildren } from "preact";

/**
 * What the Mac looks like at one moment. `showing` stays until a later scene stops naming
 * it; `passing` goes by itself. Both are keyed arrays, never fragments, which hide keys.
 */
export interface Scene {
  app: string;
  locked?: boolean;
  showing?: ComponentChildren;
  passing?: ComponentChildren;
}
