/**
 * FlexKit Signals — Fine-grained reactive state management.
 *
 * Inspired by Solid.js signals:
 * - `createSignal` — reactive value with automatic dependency tracking
 * - `createEffect` — side-effect that re-runs when dependencies change
 * - `createMemo` — derived/computed value that caches until deps change
 * - `batch` — group multiple signal updates into one flush
 */

// ─── Global tracking state ──────────────────────────────────────────────────

let currentTracker: Tracker | null = null;
let batchDepth = 0;
const pendingEffects = new Set<EffectHandle>();

// ─── Tracker interface ──────────────────────────────────────────────────────

interface Tracker {
  addDependency(signal: SignalInstance<any>): void;
}

// ─── EffectHandle ───────────────────────────────────────────────────────────

class EffectHandle implements Tracker {
  private fn: () => void;
  private deps = new Set<SignalInstance<any>>();
  private _disposed = false;

  constructor(fn: () => void) {
    this.fn = fn;
  }

  run(): void {
    if (this._disposed) return;
    // Clean old deps
    for (const d of this.deps) d.unsubscribe(this);
    this.deps.clear();

    const prev = currentTracker;
    currentTracker = this;
    try {
      this.fn();
    } finally {
      currentTracker = prev;
    }
  }

  addDependency(signal: SignalInstance<any>): void {
    this.deps.add(signal);
    signal.subscribe(this);
  }

  dispose(): void {
    this._disposed = true;
    for (const d of this.deps) d.unsubscribe(this);
    this.deps.clear();
  }

  get disposed(): boolean {
    return this._disposed;
  }
}

// ─── Signal ─────────────────────────────────────────────────────────────────

class SignalInstance<T> {
  private _value: T;
  private subs = new Set<EffectHandle>();

  constructor(initial: T) {
    this._value = initial;
  }

  get(): T {
    if (currentTracker) {
      currentTracker.addDependency(this);
    }
    return this._value;
  }

  set(next: T | ((prev: T) => T)): void {
    const resolved = typeof next === 'function'
      ? (next as (prev: T) => T)(this._value)
      : next;
    if (Object.is(this._value, resolved)) return;
    this._value = resolved;
    this.notify();
  }

  peek(): T {
    return this._value;
  }

  subscribe(effect: EffectHandle): void {
    this.subs.add(effect);
  }

  unsubscribe(effect: EffectHandle): void {
    this.subs.delete(effect);
  }

  private notify(): void {
    // Copy subscribers to avoid modification during iteration
    const subs = Array.from(this.subs);
    for (const sub of subs) {
      scheduleEffect(sub);
    }
  }
}

// ─── Scheduling ─────────────────────────────────────────────────────────────

function scheduleEffect(effect: EffectHandle): void {
  if (effect.disposed) return;
  if (batchDepth > 0) {
    pendingEffects.add(effect);
  } else {
    effect.run();
  }
}

function flushEffects(): void {
  const batch = new Set(pendingEffects);
  pendingEffects.clear();
  for (const effect of batch) {
    effect.run();
  }
}

// ─── Public API ─────────────────────────────────────────────────────────────

export type Getter<T> = () => T;
export type Setter<T> = (value: T | ((prev: T) => T)) => void;

/**
 * Creates a reactive signal.
 *
 * @example
 * ```ts
 * const [count, setCount] = createSignal(0);
 * setCount(prev => prev + 1);
 * ```
 */
export function createSignal<T>(initialValue: T): [Getter<T>, Setter<T>] {
  const signal = new SignalInstance<T>(initialValue);
  return [() => signal.get(), (v) => signal.set(v)];
}

/**
 * Creates a reactive effect that re-runs when its dependencies change.
 *
 * @returns A dispose function.
 */
export function createEffect(fn: () => void): () => void {
  const handle = new EffectHandle(fn);
  handle.run();
  return () => handle.dispose();
}

/**
 * Creates a memoized computed value.
 *
 * Re-evaluates eagerly when dependencies change and caches the result.
 */
export function createMemo<T>(fn: () => T): Getter<T> {
  const [value, setValue] = createSignal<T>(undefined as any);
  createEffect(() => {
    setValue(fn());
  });
  return () => value();
}

/**
 * Batches multiple signal updates so effects only run once at the end.
 */
export function batch(fn: () => void): void {
  batchDepth++;
  try {
    fn();
  } finally {
    batchDepth--;
    if (batchDepth === 0) {
      flushEffects();
    }
  }
}

/**
 * The Signal class, exported for advanced usage.
 */
export { SignalInstance as Signal };
