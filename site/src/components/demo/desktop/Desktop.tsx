import { AnimatePresence, m } from "motion/react";
import { type ComponentProps, useEffect, useState } from "react";
import { cn } from "@/lib/cn";
import { DISPLAY } from "./display";
import LockScreen from "./LockScreen";
import MenuBar from "./MenuBar";
import { seconds, TEMPO, type Tempo } from "./tempo";
import type { Scene } from "../scene";

export interface DesktopProps
  extends Omit<ComponentProps<"div">, "style" | "children"> {
  scene: Scene;
  tempo?: Tempo;
}

export default function Desktop({
  scene,
  tempo = TEMPO,
  className,
  ...rest
}: DesktopProps) {
  const locked = scene.locked ?? false;

  const [passing, setPassing] = useState(scene.passing);
  useEffect(() => {
    setPassing(scene.passing);
    if (!scene.passing) return;
    const going = window.setTimeout(
      () => setPassing(undefined),
      tempo.passing.stays,
    );
    return () => clearTimeout(going);
  }, [scene.passing, tempo.passing.stays]);

  return (
    <div
      aria-hidden="true"
      {...rest}
      className={cn(
        "@container relative overflow-hidden shadow-mac-display",
        className,
      )}
      style={{
        ["--display-width" as string]: DISPLAY.width,
        aspectRatio: `${DISPLAY.width} / ${DISPLAY.height}`,
        borderRadius: `calc(20 * 100% / ${DISPLAY.width})`,
      }}
    >
      <div
        className="absolute inset-0 bg-wallpaper font-['SF_Pro_Text',-apple-system,BlinkMacSystemFont,'Helvetica_Neue',sans-serif]"
        style={{
          // Not on the container above: a container query unit measures the nearest
          // container above the element.
          ["--px" as string]: "calc(100cqw / var(--display-width))",
          ["--spacing" as string]: "var(--px)",
        }}
      >
        <m.div
          className="absolute inset-0"
          animate={{ opacity: locked ? 0 : 1, scale: locked ? 0.98 : 1 }}
          transition={{
            duration: seconds(locked ? tempo.lock.out : tempo.back),
            ease: "easeOut",
          }}
        >
          <MenuBar app={scene.app} />
          <AnimatePresence mode="wait">{scene.showing}</AnimatePresence>
          <AnimatePresence>{passing}</AnimatePresence>
        </m.div>

        <AnimatePresence>
          {locked && <LockScreen key="lock" tempo={tempo} />}
        </AnimatePresence>
      </div>
    </div>
  );
}
