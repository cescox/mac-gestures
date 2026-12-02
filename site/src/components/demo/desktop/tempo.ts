export interface Tempo {
  after: number;
  back: number;
  lock: {
    out: number;
    scrim: number;
    clockAfter: number;
    clock: number;
  };
  passing: {
    // Counted from arrival: it must outlast the arrival or the panel leaves mid-entrance.
    stays: number;
    out: number;
  };

  rise: {
    duration: number;
    from: number;
  };
}

export const TEMPO: Tempo = {
  after: 0,
  back: 700,
  lock: { out: 240, scrim: 320, clockAfter: 120, clock: 340 },
  passing: { stays: 1000, out: 320 },
  rise: { duration: 260, from: 0.96 },
};

export const seconds = (ms: number) => ms / 1000;
