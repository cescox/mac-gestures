import { clsx, type ClassValue } from "clsx";
import { extendTailwindMerge, validators } from "tailwind-merge";

/**
 * Join class names; the last Tailwind utility of a kind wins. `twMerge` cannot classify a
 * name defined in `@theme` and silently keeps both, so `grid-cols` is widened to any name.
 * Any other `@theme` group overridden by name needs the same.
 */
export const cn = (() => {
  const merge = extendTailwindMerge({
    extend: { classGroups: { "grid-cols": [{ "grid-cols": [validators.isAny] }] } },
  });
  return (...classes: ClassValue[]) => merge(clsx(classes));
})();
