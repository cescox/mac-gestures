import { useAnimate, useReducedMotion } from "motion/react";
import {
  type ComponentProps,
  forwardRef,
  useEffect,
  useId,
  useImperativeHandle,
  useRef,
  useState,
} from "react";
import { cn } from "@/lib/cn";
import { fingertips } from "./handDiagram";

const PAD = { width: 380, height: 268 };

const SLAB = {
  corner: 12,
  edge: 1,
  lip: 1,
  halo: 1,
};

const SHADOW = [
  { inset: 26, drop: 34, blur: 28, opacity: 0.72 },
  { inset: 8, drop: 6, blur: 8, opacity: 0.4 },
];

const FACE = {
  x: SLAB.edge,
  y: SLAB.edge,
  width: PAD.width - SLAB.edge * 2,
  height: PAD.height - SLAB.edge * 2,
  rx: SLAB.corner - SLAB.edge,
};

const DOT = {
  radius: 24,
  span: 180,
  fill: 0.3,
  edge: 0.68,
  edgeWidth: 8,
  squash: 0.76,
  squashFill: 0.62,
  squashAt: 0.12,
  backAt: 0.4,
};

const RING = {
  width: 5.5,
  thinsTo: 2.6,
  reach: 2.1,
  opacity: 0.68,
  blur: 0.1,
  rested: { opacity: 0.34, reach: 1.6, width: 3.4 },
};

const PERFORMANCE = {
  arrive: 160,
  settle: 200,
  beat: 320,
  ring: 420,
  hold: 300,
  leave: 240,
};

const RING_EASE = [0.2, 0.7, 0.3, 1] as const;

const seconds = (ms: number) => ms / 1000;
const wait = (ms: number) => new Promise((go) => setTimeout(go, ms));

const tipsOf = (fingers: number) =>
  fingertips(fingers).map(({ dx, dy }) => ({
    x: PAD.width / 2 + dx * DOT.span,
    y: PAD.height / 2 - dy * DOT.span, // dy is upward, screen y is downward
  }));

const aboutItsCentre = {
  transformBox: "fill-box",
  transformOrigin: "center",
} as const;

export interface Gesture {
  fingers: number;
  taps: number;
}

export interface PadProps extends ComponentProps<"svg"> {
  onGesture?: (gesture: Gesture | null) => void;
}

export interface PadHandle {
  show: (gesture: Gesture, done?: () => void) => void;
}

interface Run {
  gesture: Gesture;
  id: number;
}

/**
 * The glass; `show(gesture, done?)` is the whole API. `overflow: visible` lets the shadow
 * fall outside while the element still measures exactly the pad.
 */
const Pad = forwardRef<PadHandle, PadProps>(function Pad(
  { className, onGesture, ...rest },
  ref,
) {
  const drawing = useId();
  const soft = `${drawing}-soft`;
  const face = `${drawing}-face`;
  const lip = `${drawing}-lip`;
  const glass = `${drawing}-glass`;
  const cast = (inset: number) => `${drawing}-cast-${inset}`;
  const [hand, animate] = useAnimate<SVGGElement>();
  const [run, setRun] = useState<Run | null>(null);
  const stillPad = useReducedMotion();

  const done = useRef<(() => void) | undefined>(undefined);
  const notify = useRef(onGesture);
  notify.current = onGesture;

  useImperativeHandle(
    ref,
    () => ({
      show(gesture, onDone) {
        done.current = onDone;
        setRun((showing) => ({ gesture, id: (showing?.id ?? 0) + 1 }));
      },
    }),
    [],
  );

  useEffect(() => {
    if (!run) return;
    const { gesture } = run;

    if (stillPad) {
      notify.current?.(gesture);
      return;
    }

    let replaced = false;

    void (async () => {
      notify.current?.(null);

      await animate(
        hand.current,
        { opacity: [0, 1] },
        { duration: seconds(PERFORMANCE.arrive) },
      );
      if (replaced) return;
      await wait(PERFORMANCE.settle);

      for (let tap = 0; tap < gesture.taps && !replaced; tap += 1) {
        const press = animate(
          "[data-dot]",
          {
            scale: [1, DOT.squash, 1, 1],
            fillOpacity: [DOT.fill, DOT.squashFill, DOT.fill, DOT.fill],
          },
          {
            duration: seconds(PERFORMANCE.beat),
            times: [0, DOT.squashAt, DOT.backAt, 1],
            ease: "easeOut",
          },
        );
        animate(
          `[data-tap="${tap}"]`,
          {
            scale: [1, RING.reach],
            strokeWidth: [RING.width, RING.thinsTo],
            opacity: [RING.opacity, 0],
          },
          { duration: seconds(PERFORMANCE.ring), ease: RING_EASE },
        );
        if (tap === gesture.taps - 1) notify.current?.(gesture);
        await press;
      }
      if (replaced) return;

      await wait(PERFORMANCE.hold);
      if (replaced) return;
      await animate(
        hand.current,
        { opacity: 0 },
        { duration: seconds(PERFORMANCE.leave) },
      );
      if (replaced) return;

      setRun(null);
      done.current?.();
    })();

    return () => {
      replaced = true;
    };
  }, [run?.id, stillPad]);

  const tips = run ? tipsOf(run.gesture.fingers) : [];
  const taps = Array.from({ length: run?.gesture.taps ?? 0 }, (_, tap) => tap);

  return (
    <svg
      viewBox={`0 0 ${PAD.width} ${PAD.height}`}
      role="img"
      aria-label="A trackpad. Fingers tap it together, rings ripple outward, and the bound action runs."
      {...rest}
      className={cn(
        "block h-auto w-full overflow-visible",
        className,
      )}
    >
      <defs>
        <linearGradient id={face} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" style={{ stopColor: "var(--pad-top)" }} />
          <stop offset="1" style={{ stopColor: "var(--pad-bottom)" }} />
        </linearGradient>
        <mask
          id={lip}
          maskUnits="userSpaceOnUse"
          x="0"
          y="0"
          width={PAD.width}
          height={PAD.height}
        >
          <rect {...FACE} fill="#fff" />
          <rect {...FACE} y={FACE.y + SLAB.lip} fill="#000" />
        </mask>
        <clipPath id={glass}>
          <rect width={PAD.width} height={PAD.height} rx={SLAB.corner} />
        </clipPath>
        {SHADOW.map(({ inset, blur }) => (
          <filter
            key={inset}
            id={cast(inset)}
            x="-50%"
            y="-50%"
            width="200%"
            height="200%"
          >
            <feGaussianBlur stdDeviation={blur} />
          </filter>
        ))}
        <filter id={soft} x="-50%" y="-50%" width="200%" height="200%">
          <feGaussianBlur stdDeviation={DOT.radius * RING.blur} />
        </filter>
      </defs>
      {SHADOW.map(({ inset, drop, opacity }) => (
        <rect
          key={inset}
          x={inset}
          y={inset + drop}
          width={PAD.width - inset * 2}
          height={PAD.height - inset * 2}
          rx={Math.max(0, SLAB.corner - inset)}
          fill={`rgb(0 0 0 / ${opacity})`}
          filter={`url(#${cast(inset)})`}
        />
      ))}
      <rect
        x={-SLAB.halo / 2}
        y={-SLAB.halo / 2}
        width={PAD.width + SLAB.halo}
        height={PAD.height + SLAB.halo}
        rx={SLAB.corner + SLAB.halo / 2}
        fill="none"
        stroke="rgb(255 255 255 / 0.2)"
        strokeWidth={SLAB.halo}
      />
      <rect
        width={PAD.width}
        height={PAD.height}
        rx={SLAB.corner}
        fill={`url(#${face})`}
      />
      <rect
        x={SLAB.edge / 2}
        y={SLAB.edge / 2}
        width={PAD.width - SLAB.edge}
        height={PAD.height - SLAB.edge}
        rx={SLAB.corner - SLAB.edge / 2}
        fill="none"
        stroke="var(--pad-edge)"
        strokeWidth={SLAB.edge}
      />
      <rect {...FACE} fill="var(--pad-lip)" mask={`url(#${lip})`} />
      <g
        ref={hand}
        clipPath={`url(#${glass})`}
        style={{ opacity: stillPad ? 1 : 0 }}
      >
        <g filter={`url(#${soft})`}>
          {tips.map((tip, finger) =>
            taps.map((tap) => (
              <circle
                key={`${finger}-${tap}`}
                // Starts at the resting edge, not the squashed one: a ring inside the border
                // reads as a second tap.
                data-tap={tap}
                cx={tip.x}
                cy={tip.y}
                r={DOT.radius}
                fill="none"
                stroke="var(--pad-lit)"
                strokeWidth={stillPad ? RING.rested.width : RING.width}
                opacity={stillPad ? RING.rested.opacity : 0}
                style={{
                  ...aboutItsCentre,
                  ...(stillPad && {
                    transform: `scale(${RING.rested.reach})`,
                  }),
                }}
              />
            )),
          )}
        </g>
        {tips.map((tip, finger) => (
          <circle
            key={finger}
            data-dot=""
            cx={tip.x}
            cy={tip.y}
            r={DOT.radius - DOT.edgeWidth / 2}
            fill="var(--pad-lit)"
            fillOpacity={DOT.fill}
            style={aboutItsCentre}
          />
        ))}
        {tips.map((tip, finger) => (
          <circle
            key={finger}
            data-dot=""
            cx={tip.x}
            cy={tip.y}
            r={DOT.radius}
            fill="none"
            stroke="var(--pad-lit)"
            strokeOpacity={DOT.edge}
            strokeWidth={DOT.edgeWidth}
            style={aboutItsCentre}
          />
        ))}
      </g>
    </svg>
  );
});

export default Pad;
