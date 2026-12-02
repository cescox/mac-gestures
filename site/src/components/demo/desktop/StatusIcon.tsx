import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import { fingertips } from "../pad/handDiagram";

const SIZE = { width: 18, height: 14 };

const OUTLINE = 1;
const CORNER = 3;
const HAND_INSET = 1;

const OUTLINE_INK = 0.4;

const HAND_SPAN = 2 / 3;
const DOT = 0.82;

const FINGERS = 3;

const inside = {
  x: OUTLINE + HAND_INSET,
  y: OUTLINE + HAND_INSET,
  width: SIZE.width - (OUTLINE + HAND_INSET) * 2,
  height: SIZE.height - (OUTLINE + HAND_INSET) * 2,
};

const hand = fingertips(FINGERS);

const span = 2 * Math.max(...hand.map(({ dx }) => Math.abs(dx)));
const scale = (inside.width * HAND_SPAN) / span;

const radius = (scale * (1 / 3) * DOT) / 2;

const tips = hand.map(({ dx, dy }) => ({
  cx: inside.x + inside.width / 2 + dx * scale,
  cy: inside.y + inside.height / 2 - dy * scale,
}));

export type StatusIconProps = Omit<ComponentProps<"svg">, "children">;

export default function StatusIcon({ className, ...rest }: StatusIconProps) {
  return (
    <svg
      viewBox={`0 0 ${SIZE.width} ${SIZE.height}`}
      fill="currentColor"
      aria-hidden="true"
      {...rest}
      className={cn("h-17 w-23.5 shrink-0", className)}
    >
      <rect
        x={OUTLINE / 2}
        y={OUTLINE / 2}
        width={SIZE.width - OUTLINE}
        height={SIZE.height - OUTLINE}
        rx={CORNER}
        fill="none"
        stroke="currentColor"
        strokeOpacity={OUTLINE_INK}
        strokeWidth={OUTLINE}
      />
      {tips.map(({ cx, cy }) => (
        <circle key={cx} cx={cx} cy={cy} r={radius} />
      ))}
    </svg>
  );
}
