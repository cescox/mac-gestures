import { AnimatePresence, m } from "motion/react";
import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import { seconds, TEMPO } from "./tempo";

const PAGE = {
  inset: 54,
  masthead: 20,
  headline: 26,
  ink: 9,
  leading: 24,
  picture: 190,
  ragged: [1, 0.96, 0.88, 1, 0.62],
  reader: {
    column: 0.62,
    headline: 34,
    ink: 12,
    leading: 40,
    ragged: [1, 0.94, 1, 0.9, 0.97, 0.86, 1, 0.93, 0.99, 0.58],
  },
};

const bar = "block rounded-full bg-mac-label";

const CROSSING = {
  duration: seconds(TEMPO.rise.duration),
  ease: "easeOut",
} as const;

const crossing = {
  initial: { opacity: 0 },
  animate: { opacity: 1 },
  exit: { opacity: 0 },
  transition: CROSSING,
  className: "absolute inset-0",
};

export interface WebPageProps extends ComponentProps<"div"> {
  reader?: boolean;
}

export default function WebPage({ reader, className, ...rest }: WebPageProps) {
  return (
    <div {...rest} className={cn("relative h-full", className)}>
      <AnimatePresence initial={false}>
        {reader ? <ReaderPage key="reader" /> : <OrdinaryPage key="page" />}
      </AnimatePresence>
    </div>
  );
}

function OrdinaryPage() {
  return (
    <m.div
      {...crossing}
      className={cn(crossing.className, "flex flex-col")}
      style={{
        padding: `calc(${PAGE.inset} * var(--px))`,
        gap: `calc(30 * var(--px))`,
      }}
    >
      <div
        className="flex shrink-0 items-center justify-between"
        style={{ height: `calc(${PAGE.masthead} * var(--px))` }}
      >
        <span
          className={cn(bar, "opacity-55")}
          style={{
            width: `calc(120 * var(--px))`,
            height: `calc(13 * var(--px))`,
          }}
        />
        <span className="flex" style={{ gap: `calc(22 * var(--px))` }}>
          {[54, 44, 62, 38].map((link) => (
            <span
              key={link}
              className={cn(bar, "opacity-30")}
              style={{
                width: `calc(${link} * var(--px))`,
                height: `calc(9 * var(--px))`,
              }}
            />
          ))}
        </span>
      </div>

      <span
        className={cn(bar, "shrink-0 opacity-70")}
        style={{ width: "72%", height: `calc(${PAGE.headline} * var(--px))` }}
      />

      <span
        className="block shrink-0 rounded-mac-10 bg-mac-label opacity-12"
        style={{ height: `calc(${PAGE.picture} * var(--px))` }}
      />

      <div
        className="flex flex-col"
        style={{ gap: `calc(${PAGE.leading - PAGE.ink} * var(--px))` }}
      >
        {PAGE.ragged.map((share, at) => (
          <span
            key={at}
            className={cn(bar, "opacity-22")}
            style={{
              width: `${share * 100}%`,
              height: `calc(${PAGE.ink} * var(--px))`,
            }}
          />
        ))}
      </div>
    </m.div>
  );
}

function ReaderPage() {
  const { column, headline, ink, leading, ragged } = PAGE.reader;

  return (
    <m.div
      {...crossing}
      className={cn(crossing.className, "flex flex-col items-center")}
      style={{ paddingTop: `calc(${PAGE.inset} * var(--px))` }}
    >
      <div
        className="flex flex-col"
        style={{
          width: `${column * 100}%`,
          gap: `calc(${leading} * var(--px))`,
        }}
      >
        <span
          className={cn(bar, "opacity-70")}
          style={{ width: "92%", height: `calc(${headline} * var(--px))` }}
        />

        <div
          className="flex flex-col"
          style={{ gap: `calc(${leading - ink} * var(--px))` }}
        >
          {ragged.map((share, at) => (
            <span
              key={at}
              className={cn(bar, "opacity-22")}
              style={{
                width: `${share * 100}%`,
                height: `calc(${ink} * var(--px))`,
              }}
            />
          ))}
        </div>
      </div>
    </m.div>
  );
}
