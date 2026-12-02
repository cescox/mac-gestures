import { AnimatePresence, m } from "motion/react";
import type { ComponentChildren } from "preact";
import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import { type Frame, px } from "./display";
import { seconds, TEMPO } from "./tempo";

const pill = "flex h-36 items-center rounded-full bg-mac-control shadow-mac-control";

function Toolbar({ children }: { children?: ComponentChildren }) {
  return <div className="flex w-full items-center gap-8 px-8 pb-8">{children}</div>;
}

export function ToolbarSpacer({ className, ...rest }: ComponentProps<"div">) {
  return <div {...rest} className={cn("h-8 min-w-px flex-1", className)} />;
}

export function ToolbarButton({ className, ...rest }: ComponentProps<"div">) {
  return <div {...rest} className={cn(pill, "min-w-36 p-4", className)} />;
}

export function ToolbarGroup({
  count = 3,
  className,
  ...rest
}: ComponentProps<"div"> & { count?: number }) {
  return (
    <div {...rest} className={cn(pill, "gap-4 p-4", className)}>
      {Array.from({ length: count }, (_, at) => (
        <div key={at} className="size-28 rounded-full" />
      ))}
    </div>
  );
}

export function ToolbarAddress({
  url,
  className,
  ...rest
}: ComponentProps<"div"> & { url: string }) {
  return (
    <div
      {...rest}
      className={cn(pill, "flex-1 justify-center gap-6 px-14 text-mac-label-dim", className)}
    >
      <svg
        viewBox="0 0 16 16"
        className="size-12 shrink-0"
        fill="none"
        stroke="currentColor"
        strokeWidth="1.5"
        aria-hidden="true"
      >
        <rect x="3.4" y="7" width="9.2" height="6.4" rx="1.6" />
        <path d="M5.6 7V5.2a2.4 2.4 0 0 1 4.8 0V7" strokeLinecap="round" />
      </svg>
      <span className="text-mac-13/16 font-[510] whitespace-nowrap">{url}</span>
    </div>
  );
}

export function ToolbarSearch({
  placeholder = "Search",
  className,
  ...rest
}: ComponentProps<"div"> & { placeholder?: string }) {
  return (
    <div {...rest} className={cn(pill, "w-130 gap-6 px-10 text-mac-label-dim", className)}>
      <svg
        viewBox="0 0 16 16"
        className="size-16 shrink-0"
        fill="none"
        stroke="currentColor"
        strokeWidth="1.6"
        strokeLinecap="round"
        aria-hidden="true"
      >
        <circle cx="7" cy="7" r="4.4" />
        <path d="M10.3 10.3 L14 14" />
      </svg>
      <span className="text-mac-13/16 font-[510] whitespace-nowrap">{placeholder}</span>
    </div>
  );
}

function Tabs({ children }: { children?: ComponentChildren }) {
  return (
    <div className="flex w-full items-center gap-4 px-8 pb-8">
      <AnimatePresence initial={false}>{children}</AnimatePresence>
    </div>
  );
}

export function Tab({
  title,
  active,
  className,
  ...rest
}: Omit<ComponentProps<"div">, "title" | "style"> & {
  title: string;
  active?: boolean;
}) {
  return (
    <m.div
      {...rest}
      initial={{ opacity: 0, scaleX: TEMPO.rise.from }}
      animate={{ opacity: 1, scaleX: 1 }}
      exit={{ opacity: 0, scaleX: TEMPO.rise.from }}
      transition={{ duration: seconds(TEMPO.rise.duration), ease: "easeOut" }}
      style={{ transformOrigin: "left center" }}
      className={cn(
        "flex h-30 items-center gap-6 rounded-mac-8 px-10",
        active ? "bg-mac-control-on shadow-mac-control" : "text-mac-label-dim",
        className,
      )}
    >
      <span className="size-14 shrink-0 rounded-full bg-mac-label-dim opacity-60" />
      <span className="text-mac-12/15 font-[510] whitespace-nowrap text-mac-label">{title}</span>
    </m.div>
  );
}

const LIGHTS = {
  close: "bg-[#ff5f57]",
  minimise: "bg-[#febc2e]",
  zoom: "bg-[#28c840]",
} as const;

export interface WindowProps extends Omit<ComponentProps<"div">, "title" | "style"> {
  frame: Frame;
  front?: boolean;
  title?: string;
  toolbar?: ComponentChildren;
  tabs?: ComponentChildren;
}

export default function Window({
  frame,
  front,
  title,
  toolbar,
  tabs,
  children,
  className,
  ...rest
}: WindowProps) {
  return (
    <m.div
      {...rest}
      initial={{ opacity: 0, scale: TEMPO.rise.from }}
      animate={{ opacity: 1, scale: 1 }}
      exit={{ opacity: 0, scale: TEMPO.rise.from }}
      transition={{ duration: seconds(TEMPO.rise.duration), ease: "easeOut" }}
      className={cn(
        "absolute flex flex-col overflow-hidden rounded-mac-16 bg-mac-window",
        front ? "shadow-mac-window" : "shadow-mac-window-back",
        className,
      )}
      style={{
        left: px(frame.x),
        top: px(frame.y),
        width: px(frame.width),
        height: px(frame.height),
      }}
    >
      <div className="shrink-0 bg-mac-chrome shadow-mac-chrome backdrop-blur-[calc(12*var(--px))]">
        <div className="flex w-full items-center gap-16 p-8">
          <div className="flex shrink-0 items-center gap-9 pr-8">
            {(["close", "minimise", "zoom"] as const).map((light) => (
              <div
                key={light}
                className={cn(
                  "size-14 rounded-full border-[0.5px]",
                  front
                    ? cn("border-black/10", LIGHTS[light])
                    : "border-mac-light-edge bg-mac-light-off",
                )}
              />
            ))}
          </div>
          {title && (
            <span className="text-mac-13/15 font-bold whitespace-nowrap text-mac-label">
              {title}
            </span>
          )}
        </div>
        {toolbar && <Toolbar>{toolbar}</Toolbar>}
        {tabs && <Tabs>{tabs}</Tabs>}
      </div>

      <div className="min-h-px flex-1">{children}</div>
    </m.div>
  );
}
