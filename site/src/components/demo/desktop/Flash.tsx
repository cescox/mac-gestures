import { m } from "motion/react";
import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import { seconds, TEMPO } from "./tempo";

const FLASH = {
  duration: 200,
  peakAt: 0.2,
  peak: 0.72,
};

export type FlashProps = Omit<ComponentProps<"div">, "style">;

export default function Flash({ className, ...rest }: FlashProps) {
  return (
    <m.div
      {...rest}
      className={cn("absolute inset-0 bg-white", className)}
      initial={{ opacity: 0 }}
      animate={{ opacity: [0, FLASH.peak, 0] }}
      exit={{ opacity: 0, transition: { duration: seconds(TEMPO.passing.out) } }}
      transition={{
        duration: seconds(FLASH.duration),
        times: [0, FLASH.peakAt, 1],
        ease: "easeOut",
      }}
    />
  );
}
