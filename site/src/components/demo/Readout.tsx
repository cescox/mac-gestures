import { AnimatePresence, m } from "motion/react";
import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import type { Example } from "./examples";

const STATEMENT = {
  travel: 12,
  duration: 0.28,
};

export interface ReadoutProps extends ComponentProps<"div"> {
  example: Example | null;
}

// The line under the pad. It names the action, never the gesture.
export function Readout({ example, className, ...props }: ReadoutProps) {
  return (
    <div
      className={cn("min-h-10 pt-2", className)}
      {...props}
    >
      <AnimatePresence mode="wait">
        {example && (
          <m.div
            key={example.action}
            initial={{ opacity: 0, y: STATEMENT.travel }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -STATEMENT.travel }}
            transition={{ duration: STATEMENT.duration, ease: "easeOut" }}
          >
            <span className="inline-flex items-center gap-3">
              <span className="text-md leading-none font-medium text-muted">
                {example.action}
              </span>
              {example.combination && (
                <span className="rounded-[0.35em] bg-surface px-2 py-1 text-sm leading-none text-muted">
                  {example.combination}
                </span>
              )}
            </span>
          </m.div>
        )}
      </AnimatePresence>
    </div>
  );
}
