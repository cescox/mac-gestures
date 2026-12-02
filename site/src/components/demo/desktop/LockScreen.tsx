import { m } from "motion/react";
import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import { seconds, TEMPO, type Tempo } from "./tempo";
import { useClock } from "./useClock";

const TRAVEL = 8;

const DATE = new Intl.DateTimeFormat(undefined, {
  weekday: "long",
  day: "numeric",
  month: "long",
});

const TIME = new Intl.DateTimeFormat(undefined, {
  hour: "numeric",
  minute: "2-digit",
});

export interface LockScreenProps extends Omit<ComponentProps<"div">, "style"> {
  tempo?: Tempo;
}

export default function LockScreen({
  tempo = TEMPO,
  className,
  ...rest
}: LockScreenProps) {
  const now = useClock();

  return (
    <m.div
      {...rest}
      className={cn("absolute inset-0 bg-black/30", className)}
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0, transition: { duration: seconds(tempo.back) } }}
      transition={{ duration: seconds(tempo.lock.scrim), ease: "easeOut" }}
    >
      <m.div
        className="relative flex h-full flex-col items-center justify-between pt-140 pb-190 text-white [text-shadow:0_calc(1*var(--px))_calc(5*var(--px))_rgba(0,0,0,0.4)]"
        initial={{ opacity: 0, y: -TRAVEL }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, transition: { duration: seconds(tempo.back / 2) } }}
        transition={{
          duration: seconds(tempo.lock.clock),
          delay: seconds(tempo.lock.clockAfter),
          ease: "easeOut",
        }}
      >
        <div className="flex flex-col items-center gap-4">
          <span className="text-mac-24/28 font-[590]">
            {DATE.format(now)}
          </span>
          <span className="text-mac-104/112 font-[590] tabular-nums">
            {TIME.format(now)}
          </span>
        </div>

        <span />
      </m.div>
    </m.div>
  );
}
