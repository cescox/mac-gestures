import { AnimatePresence, m, useReducedMotion } from "motion/react";
import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import { seconds, TEMPO } from "./tempo";

const WRITING = {
  inset: 46,
  ink: 9,
  leading: 26,
  ragged: [1, 0.94, 0.98, 0.72, 0.99, 0.88, 0.45],
};

const PILL = { width: 74, height: 26, bars: [8, 15, 11, 18, 9] };

const METER = {
  shrinksTo: 0.55,
  beat: 520,
  drift: 90,
};

export interface DocumentProps extends Omit<ComponentProps<"div">, "style"> {
  lines?: number;
  dictating?: boolean;
}

export default function Document({
  lines = 6,
  dictating,
  className,
  ...rest
}: DocumentProps) {
  const written = Array.from(
    { length: lines },
    (_, at) => WRITING.ragged[at % WRITING.ragged.length],
  );

  return (
    <div
      {...rest}
      className={cn("flex h-full flex-col", className)}
      style={{
        padding: `calc(${WRITING.inset} * var(--px))`,
        gap: `calc(${WRITING.leading - WRITING.ink} * var(--px))`,
      }}
    >
      {written.map((share, at) => {
        const last = at === written.length - 1;
        return (
          <div
            key={at}
            className="flex shrink-0 items-center"
            style={{
              gap: `calc(12 * var(--px))`,
              height: `calc(${WRITING.ink} * var(--px))`,
            }}
          >
            <span
              className="block rounded-full bg-mac-label opacity-25"
              style={{
                width: `${share * 100}%`,
                height: `calc(${WRITING.ink} * var(--px))`,
                maxWidth:
                  last && dictating ? `calc(${share * 62}%)` : undefined,
              }}
            />
            <AnimatePresence>
              {last && dictating && <Pill key="pill" />}
            </AnimatePresence>
          </div>
        );
      })}
    </div>
  );
}

function Pill() {
  const still = useReducedMotion();

  return (
    <m.span
      className="flex shrink-0 items-center justify-center rounded-full bg-accent"
      style={{
        width: `calc(${PILL.width} * var(--px))`,
        height: `calc(${PILL.height} * var(--px))`,
        gap: `calc(5 * var(--px))`,
      }}
      initial={{ opacity: 0, scale: TEMPO.rise.from }}
      animate={{ opacity: 1, scale: 1 }}
      exit={{ opacity: 0, scale: TEMPO.rise.from }}
      transition={{ duration: seconds(TEMPO.rise.duration), ease: "easeOut" }}
    >
      {PILL.bars.map((bar, at) => (
        <m.span
          key={at}
          className="block rounded-full bg-white"
          style={{
            width: `calc(3 * var(--px))`,
            height: `calc(${bar} * var(--px))`,
            transformOrigin: "center",
          }}
          // Not left to `MotionConfig`, which would hold the bar squashed at the end of its travel.
          animate={still ? undefined : { scaleY: METER.shrinksTo }}
          transition={{
            duration: seconds(METER.beat + at * METER.drift),
            repeat: Infinity,
            repeatType: "mirror",
            ease: "easeInOut",
          }}
        />
      ))}
    </m.span>
  );
}
