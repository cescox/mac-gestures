import { domAnimation, LazyMotion, MotionConfig } from "motion/react";
import { type ComponentProps, useEffect, useRef, useState } from "react";
import Desktop from "./desktop/Desktop";
import { TEMPO } from "./desktop/tempo";
import { AT_REST, byName, type Example, shown } from "./examples";
import Pad, { type PadHandle } from "./pad/Pad";
import { Readout } from "./Readout";
import type { Scene } from "./scene";
import { cn } from "@/lib/cn";

const PACING = {
  naming: 120,
  dwell: 1200,
  rest: 600,
};

const WATCHED = 0.33;

export type GesturesDemoProps = Omit<ComponentProps<"div">, "children"> & {
  class?: string;
  /** Action names to cycle; names, not moments, because island props cross as JSON. */
  actions?: string[];
};

export default function GesturesDemo({
  className,
  class: fromAstro,
  actions,
  ...rest
}: GesturesDemoProps) {
  const moments = actions ? byName(actions) : shown;

  const [scene, setScene] = useState<Scene>(AT_REST);
  const [named, setNamed] = useState<Example | null>(null);

  const pad = useRef<PadHandle>(null);
  const performing = useRef<Example | null>(null);

  const stage = useRef<HTMLDivElement>(null);
  const [watched, setWatched] = useState(false);

  useEffect(() => {
    const element = stage.current;
    if (!element) return;
    const observer = new IntersectionObserver(
      ([entry]) => setWatched(entry.isIntersecting),
      { threshold: WATCHED },
    );
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    if (!watched) return;
    setScene(AT_REST);
    setNamed(null);

    let stopped = false;
    let waiting = 0;

    const sleep = (ms: number) =>
      new Promise<void>((go) => {
        waiting = window.setTimeout(go, ms);
      });
    const performed = (example: Example) =>
      new Promise<void>((go) => pad.current?.show(example.gesture, go));

    void (async () => {
      for (let at = 0; !stopped; at += 1) {
        const example = moments[at % moments.length];
        performing.current = example;

        await performed(example);
        if (stopped) return;
        await sleep(PACING.dwell);
        if (stopped) return;

        if ((at + 1) % moments.length === 0) {
          setScene(AT_REST);
          await sleep(TEMPO.back);
          if (stopped) return;
        }

        await sleep(PACING.rest);
      }
    })();

    return () => {
      stopped = true;
      clearTimeout(waiting);
    };
  }, [watched, actions?.join()]);

  return (
    <MotionConfig reducedMotion="user">
      <LazyMotion features={domAnimation} strict>
        <div
          ref={stage}
          {...rest}
          className={cn(
            "[--overhang:0px] pl-(--overhang) sm:[--overhang:9rem]",
            fromAstro,
            className,
          )}
        >
          <div className="relative mx-auto w-[86%] sm:w-full">
            <Desktop scene={scene} />
            <Pad
              ref={pad}
              onGesture={(gesture) => {
                if (!gesture) {
                  setNamed(null);
                  return;
                }
                const example = performing.current;
                if (!example) return;

                setScene(example.after ?? AT_REST);
                window.setTimeout(() => setNamed(example), PACING.naming);
              }}
              // `relative` is required: `Desktop` is positioned, so a static sibling paints
              // under it and the top fingertips vanish behind the screen.
              className="relative mx-auto mt-[-5%] w-[65%] sm:absolute sm:-bottom-8 sm:-left-(--overhang) sm:mt-0 sm:w-[65%]"
            />
          </div>

          <Readout example={named} className="text-center sm:text-right" />
        </div>
      </LazyMotion>
    </MotionConfig>
  );
}
