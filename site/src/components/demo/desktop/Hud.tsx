import { m } from "motion/react";
import type { ComponentChildren } from "preact";
import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import { DISPLAY, px } from "./display";
import { seconds, TEMPO } from "./tempo";

const HUD = {
  size: 200,
  radius: 28,
  above: 140,
  glyph: 92,
  track: { width: 128, height: 8 },
};

function Speaker({ silent }: { silent: boolean }) {
  return (
    <Glyph>
      <path
        d="M18 40 H34 L56 20 V80 L34 60 H18 Z"
        fill="currentColor"
        strokeWidth="5"
      />
      {silent ? (
        <g strokeWidth="7">
          <path d="M67 37 L87 63" />
          <path d="M87 37 L67 63" />
        </g>
      ) : (
        <g strokeWidth="6">
          <path d="M68 36 A 20 20 0 0 1 68 64" />
          <path d="M79 26 A 32 32 0 0 1 79 74" />
        </g>
      )}
    </Glyph>
  );
}

function Playback({ playing }: { playing: boolean }) {
  return (
    <Glyph>
      {playing ? (
        <path
          d="M34 24 L76 50 L34 76 Z"
          fill="currentColor"
          strokeWidth="6"
          strokeLinejoin="round"
        />
      ) : (
        <g fill="currentColor">
          <rect x="31" y="24" width="14" height="52" rx="5" />
          <rect x="55" y="24" width="14" height="52" rx="5" />
        </g>
      )}
    </Glyph>
  );
}

function Glyph({ children }: { children: ComponentChildren }) {
  return (
    <svg
      viewBox="0 0 100 100"
      className="shrink-0"
      style={{ width: px(HUD.glyph), height: px(HUD.glyph) }}
      fill="none"
      stroke="currentColor"
      strokeLinejoin="round"
      strokeLinecap="round"
      aria-hidden="true"
    >
      {children}
    </svg>
  );
}

export type HudFace =
  | {
      volume: number;
      playing?: never;
    }
  | {
      playing: boolean;
      volume?: never;
    };

export type HudProps = Omit<ComponentProps<"div">, "style"> & HudFace;

export default function Hud({ volume, playing, className, ...rest }: HudProps) {
  const level = volume === undefined ? null : Math.min(Math.max(volume, 0), 1);

  return (
    <m.div
      {...rest}
      className={cn(
        "absolute flex flex-col items-center justify-center gap-18",
        "bg-mac-hud text-mac-hud-ink shadow-mac-hud backdrop-blur-[calc(30*var(--px))]",
        className,
      )}
      style={{
        left: px((DISPLAY.width - HUD.size) / 2),
        top: px(DISPLAY.height - HUD.above - HUD.size),
        width: px(HUD.size),
        height: px(HUD.size),
        borderRadius: px(HUD.radius),
      }}
      initial={{ opacity: 0, scale: TEMPO.rise.from }}
      animate={{ opacity: 1, scale: 1 }}
      exit={{
        opacity: 0,
        transition: { duration: seconds(TEMPO.passing.out) },
      }}
      transition={{ duration: seconds(TEMPO.rise.duration), ease: "easeOut" }}
    >
      {level === null ? (
        <Playback playing={playing ?? false} />
      ) : (
        <Speaker silent={level === 0} />
      )}
      {level !== null && (
        <div
          className="overflow-hidden rounded-full bg-mac-hud-track"
          style={{ width: px(HUD.track.width), height: px(HUD.track.height) }}
        >
          <div
            className="h-full rounded-full bg-mac-hud-ink"
            style={{ width: `${level * 100}%` }}
          />
        </div>
      )}
    </m.div>
  );
}
