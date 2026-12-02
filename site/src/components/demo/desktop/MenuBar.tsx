import type { ComponentProps } from "react";
import { cn } from "@/lib/cn";
import { px } from "./display";
import StatusIcon from "./StatusIcon";
import { useClock } from "./useClock";

const menuText = "text-mac-13/16 whitespace-nowrap";

const menuItem = "px-9 py-4 rounded-mac-4";

const DAY = new Intl.DateTimeFormat(undefined, {
  weekday: "short",
  day: "numeric",
  month: "short",
});
const TIME = new Intl.DateTimeFormat(undefined, {
  hour: "numeric",
  minute: "2-digit",
});

function WiFi() {
  return (
    <svg
      viewBox="0 0 34.5 20"
      className="h-20 w-34.5 shrink-0"
      fill="currentColor"
      aria-hidden="true"
    >
      <path d="M9.34914 8.64484C9.77287 9.06528 10.4085 8.9952 10.9331 8.53472C12.6684 7.00313 14.8375 6.20229 17.2487 6.20229C19.66 6.20229 21.8392 7.01314 23.5644 8.53472C24.0789 9.00521 24.7246 9.05527 25.1483 8.64484C25.5821 8.21439 25.6326 7.56371 25.1988 7.11324C23.3727 5.28133 20.3662 4 17.2487 4C14.1313 4 11.1248 5.28133 9.30878 7.11324C8.86487 7.5537 8.91532 8.20438 9.35923 8.64484H9.34914ZM12.3657 11.648C12.8399 12.1084 13.4553 12.0584 13.99 11.6279C14.8678 10.9372 16.0482 10.4767 17.2487 10.4868C18.4493 10.4868 19.6196 10.9472 20.5074 11.638C21.0421 12.0684 21.6878 12.0884 22.1418 11.638C22.5958 11.1775 22.6765 10.4868 22.1923 10.0563C21.0119 9.00521 19.2161 8.27445 17.2487 8.27445C15.2814 8.27445 13.4856 9.01522 12.3153 10.0563C11.8915 10.4367 11.8108 11.0974 12.3657 11.658V11.648ZM16.4416 15.6321C16.9662 16.1226 17.511 16.1226 18.0457 15.6321L19.0345 14.6911C19.5692 14.1906 19.6701 13.5499 19.0748 13.1195C18.5805 12.7791 17.9449 12.5389 17.2487 12.5389C16.5526 12.5389 15.9069 12.7691 15.4226 13.1195C14.8274 13.5399 14.9384 14.1806 15.4731 14.6811L16.4416 15.6221V15.6321Z" />
    </svg>
  );
}

// Tailwind spacing takes multiples of 0.25 only: `h-21.41` silently generates no rule.
function ControlCentre() {
  return (
    <svg
      viewBox="0 0 31.1504 21.4102"
      className="h-21.5 w-31.25 shrink-0"
      fill="currentColor"
      aria-hidden="true"
    >
      <path d="M19.0898 11.5205C20.7998 11.5205 22.1504 12.72 22.1504 14.46C22.1504 16.2 20.7998 17.4102 19.0898 17.4102H12.0596C10.3498 17.41 9 16.1898 9 14.46C9.00003 12.7301 10.3498 11.5207 12.0596 11.5205H19.0898ZM17.1797 12.8604C16.2599 12.8605 15.5303 13.5201 15.5303 14.46C15.5303 15.3999 16.2598 16.0594 17.1797 16.0596H19.2002C20.1201 16.0595 20.8496 15.3999 20.8496 14.46C20.8496 13.5201 20.1201 12.8604 19.2002 12.8604H17.1797ZM18.79 4C20.69 4.00002 22.1396 5.30025 22.1396 7.24023C22.1395 9.18009 20.6899 10.4805 18.79 10.4805H12.3496C10.4499 10.4803 9.00012 9.17997 9 7.24023C9 5.30037 10.4498 4.00018 12.3496 4H18.79ZM12.3496 5.37012C11.2598 5.3703 10.4102 6.13013 10.4102 7.25C10.4102 8.36987 11.2598 9.1297 12.3496 9.12988H18.79C19.88 9.12986 20.7305 8.36999 20.7305 7.25C20.7305 6.13001 19.88 5.37014 18.79 5.37012H12.3496ZM14.2598 5.78027C15.0998 5.78027 15.7705 6.38023 15.7705 7.24023C15.7704 8.10012 15.0997 8.7002 14.2598 8.7002H12.3496C11.5099 8.7 10.84 8.09998 10.8398 7.24023C10.8398 6.38038 11.5098 5.78047 12.3496 5.78027H14.2598Z" />
    </svg>
  );
}

function Spotlight() {
  return (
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
  );
}

export interface MenuBarProps extends Omit<ComponentProps<"div">, "style"> {
  app?: string;
  titles?: string[];
}

export default function MenuBar({
  app = "Finder",
  titles = ["File", "Edit", "View", "Item", "Window", "Help"],
  className,
  ...rest
}: MenuBarProps) {
  const now = useClock();

  return (
    <div
      {...rest}
      className={cn(
        "absolute inset-x-0 top-0 flex h-34 items-center justify-between pr-20 pl-10 text-mac-menu-ink",
        className,
      )}
      style={{ paddingBlock: px(5) }}
    >
      <div className="flex items-center">
        <span className="h-24 w-33 shrink-0" />
        <span className={cn(menuText, menuItem, "pr-9 pl-11 font-[860]")}>
          {app}
        </span>
        {titles.map((title) => (
          <span key={title} className={cn(menuText, menuItem, "font-[590]")}>
            {title}
          </span>
        ))}
      </div>

      <div className="flex items-center justify-end">
        <span className={cn(menuItem, "flex items-center")}>
          <StatusIcon />
        </span>
        <WiFi />
        <span className={cn(menuItem, "flex items-center")}>
          <Spotlight />
        </span>
        <ControlCentre />
        <span className={cn(menuText, "flex gap-8 pl-9 font-[590]")}>
          <span>{DAY.format(now)}</span>
          <span>{TIME.format(now)}</span>
        </span>
      </div>
    </div>
  );
}
