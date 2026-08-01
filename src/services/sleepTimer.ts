let timerHandle: ReturnType<typeof setTimeout> | null = null;

/** Starts (or replaces) a sleep timer that calls onFire once, after `minutes`. */
export function startSleepTimer(minutes: number, onFire: () => void): void {
  clearSleepTimer();
  timerHandle = setTimeout(onFire, minutes * 60_000);
}

export function clearSleepTimer(): void {
  if (timerHandle) {
    clearTimeout(timerHandle);
    timerHandle = null;
  }
}

export function secondsRemaining(endsAt: number | null): number {
  if (!endsAt) return 0;
  return Math.max(0, Math.round((endsAt - Date.now()) / 1000));
}
