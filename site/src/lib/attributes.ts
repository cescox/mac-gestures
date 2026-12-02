import type { ClassValue } from "clsx";
import { cn } from "./cn";

// The caller's attributes with its class merged into the shape's. `slot` is dropped:
// forwarding it would write an invalid `slot=`.
export function attributes<Props extends { class?: unknown; slot?: unknown }>(
  props: Props,
  ...base: ClassValue[]
): Omit<Props, "class" | "slot"> & { class?: string } {
  const { class: className, slot, ...rest } = props;
  return { ...rest, class: cn(...base, className as ClassValue) || undefined };
}
