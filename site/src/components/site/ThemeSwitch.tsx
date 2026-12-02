import { type ComponentProps, useEffect, useState } from "react";
import { cn } from "@/lib/cn";
import { THEME_KEY, THEMES, type Theme } from "@/lib/theme";

/** Writes `data-theme` on the root. `class` beside `className`: Astro passes `class`. */
export type ThemeSwitchProps = Omit<ComponentProps<"div">, "children"> & {
  class?: string;
};

function apply(choice: Theme) {
  const root = document.documentElement;
  if (choice === "system") delete root.dataset.theme;
  else root.dataset.theme = choice;
}

export default function ThemeSwitch({
  className,
  class: fromAstro,
  ...rest
}: ThemeSwitchProps) {
  const [theme, setTheme] = useState<Theme>("system");

  useEffect(() => {
    const stored = localStorage.getItem(THEME_KEY) as Theme | null;
    if (stored && THEMES.includes(stored)) setTheme(stored);
  }, []);

  const pick = (next: Theme) => {
    setTheme(next);
    apply(next);
    localStorage.setItem(THEME_KEY, next);
  };

  return (
    <div
      role="group"
      aria-label="Colour theme"
      {...rest}
      className={cn(
        "flex items-center gap-px rounded-full border border-hairline p-px",
        fromAstro,
        className,
      )}
    >
      {THEMES.map((option) => (
        <button
          key={option}
          type="button"
          onClick={() => pick(option)}
          aria-pressed={theme === option}
          className={cn(
            "rounded-full px-2.5 py-1 text-[12px] capitalize transition-colors",
            theme === option ? "bg-ink text-ground" : "text-muted hover:text-ink",
          )}
        >
          {option}
        </button>
      ))}
    </div>
  );
}
