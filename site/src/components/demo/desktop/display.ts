export const DISPLAY = { width: 1440, height: 900 } as const;

export interface Frame {
  x: number;
  y: number;
  width: number;
  height: number;
}

export const px = (display: number) => `calc(${display} * var(--px))`;
