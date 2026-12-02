// A diagram of a gesture, not a picture of a hand: evenly spaced, symmetric arch, thumb
// centred beneath. Ported from the app, so names and constants must match it.
const mostFingers = 5;

// In fingertip widths.
const arch = 0.576;

// The thumb's drop below the arch, in fingertip widths; without it five dots read as a row.
const thumbDrop = 2.239;

const gap = 1 / gaps(mostFingers);

function inTheArch(fingers: number): number {
  return fingers >= mostFingers ? fingers - 1 : fingers;
}

function gaps(fingers: number): number {
  return Math.max(1, inTheArch(fingers) - 1);
}

// Squared, so the arch is a parabola and the two middle fingertips of four sit level.
function fromApex(finger: number, across: number): number {
  if (across <= 1) return 0;
  const half = (across - 1) / 2;
  const offset = (finger - half) / half;
  return offset * offset;
}

function centre(values: number[]): number {
  if (values.length === 0) return 0;
  return (Math.min(...values) + Math.max(...values)) / 2;
}

export function fingertips(fingers: number): { dx: number; dy: number }[] {
  const across = inTheArch(fingers);
  const hand = Array.from({ length: across }, (_, finger) => ({
    dx: finger,
    dy: -arch * fromApex(finger, across),
  }));
  if (across < fingers) hand.unshift({ dx: (across - 1) / 2, dy: -thumbDrop });
  const right = centre(hand.map((h) => h.dx));
  const up = centre(hand.map((h) => h.dy));
  return hand.map((h) => ({ dx: (h.dx - right) * gap, dy: (h.dy - up) * gap }));
}
