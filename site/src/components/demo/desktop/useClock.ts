import { useEffect, useState } from "react";

export function useClock() {
  const [now, setNow] = useState(() => new Date());

  useEffect(() => {
    let waiting: number;

    const untilTheMinute = () => {
      const at = new Date();
      waiting = window.setTimeout(
        () => {
          setNow(new Date());
          untilTheMinute();
        },
        60_000 - (at.getSeconds() * 1000 + at.getMilliseconds()),
      );
    };

    untilTheMinute();
    return () => clearTimeout(waiting);
  }, []);

  return now;
}
