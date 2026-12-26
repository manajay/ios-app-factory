import { createSignal, createEffect, createMemo, batch, Signal } from '../src/index';

describe('createSignal', () => {
  test('creates a signal with initial value', () => {
    const [count] = createSignal(0);
    expect(count()).toBe(0);
  });

  test('updates value with setter', () => {
    const [count, setCount] = createSignal(0);
    setCount(5);
    expect(count()).toBe(5);
  });

  test('supports functional updates', () => {
    const [count, setCount] = createSignal(10);
    setCount(prev => prev + 5);
    expect(count()).toBe(15);
  });

  test('handles string signals', () => {
    const [name, setName] = createSignal('hello');
    setName('world');
    expect(name()).toBe('world');
  });

  test('handles boolean signals', () => {
    const [active, setActive] = createSignal(false);
    setActive(true);
    expect(active()).toBe(true);
  });

  test('handles object signals', () => {
    const [data, setData] = createSignal({ x: 1 });
    setData({ x: 2 });
    expect(data()).toEqual({ x: 2 });
  });

  test('does not notify when value is the same', () => {
    const [count, setCount] = createSignal(5);
    const effectFn = jest.fn();
    createEffect(() => { effectFn(count()); });
    expect(effectFn).toHaveBeenCalledTimes(1);
    setCount(5); // same value
    expect(effectFn).toHaveBeenCalledTimes(1);
  });
});

describe('createEffect', () => {
  test('runs immediately', () => {
    const fn = jest.fn();
    createEffect(fn);
    expect(fn).toHaveBeenCalledTimes(1);
  });

  test('re-runs when dependency changes', () => {
    const [count, setCount] = createSignal(0);
    const values: number[] = [];
    createEffect(() => { values.push(count()); });
    expect(values).toEqual([0]);
    setCount(1);
    expect(values).toEqual([0, 1]);
    setCount(2);
    expect(values).toEqual([0, 1, 2]);
  });

  test('tracks multiple dependencies', () => {
    const [a, setA] = createSignal(1);
    const [b, setB] = createSignal(2);
    const sums: number[] = [];
    createEffect(() => { sums.push(a() + b()); });
    expect(sums).toEqual([3]);
    setA(10);
    expect(sums).toEqual([3, 12]);
    setB(20);
    expect(sums).toEqual([3, 12, 30]);
  });

  test('dispose stops the effect', () => {
    const [count, setCount] = createSignal(0);
    const values: number[] = [];
    const dispose = createEffect(() => { values.push(count()); });
    expect(values).toEqual([0]);
    setCount(1);
    expect(values).toEqual([0, 1]);
    dispose();
    setCount(2);
    expect(values).toEqual([0, 1]); // no more updates
  });

  test('cleans up old dependencies on re-run', () => {
    const [cond, setCond] = createSignal(true);
    const [a, setA] = createSignal(1);
    const [b, setB] = createSignal(2);
    const values: number[] = [];

    createEffect(() => {
      if (cond()) {
        values.push(a());
      } else {
        values.push(b());
      }
    });

    expect(values).toEqual([1]);
    setA(10);
    expect(values).toEqual([1, 10]);
    // Switch to else branch
    setCond(false);
    expect(values).toEqual([1, 10, 2]);
    // Now changing a should NOT trigger the effect
    setA(100);
    expect(values).toEqual([1, 10, 2]);
    // But changing b should
    setB(20);
    expect(values).toEqual([1, 10, 2, 20]);
  });
});

describe('createMemo', () => {
  test('computes derived value', () => {
    const [a, setA] = createSignal(2);
    const [b, setB] = createSignal(3);
    const sum = createMemo(() => a() + b());
    expect(sum()).toBe(5);
  });

  test('updates when dependencies change', () => {
    const [a, setA] = createSignal(2);
    const sum = createMemo(() => a() * 2);
    expect(sum()).toBe(4);
    setA(5);
    expect(sum()).toBe(10);
  });

  test('memo is lazy', () => {
    const fn = jest.fn(() => 42);
    const memo = createMemo(fn);
    // fn is called once during creation
    expect(fn).toHaveBeenCalledTimes(1);
    // Reading the memo returns cached value
    expect(memo()).toBe(42);
  });

  test('memo can be used in effects', () => {
    const [count, setCount] = createSignal(1);
    const doubled = createMemo(() => count() * 2);
    const values: number[] = [];
    createEffect(() => { values.push(doubled()); });
    expect(values).toEqual([2]);
    setCount(5);
    expect(values).toEqual([2, 10]);
  });
});

describe('batch', () => {
  test('groups updates into one flush', () => {
    const [a, setA] = createSignal(1);
    const [b, setB] = createSignal(2);
    const values: number[] = [];

    createEffect(() => { values.push(a() + b()); });
    expect(values).toEqual([3]);

    batch(() => {
      setA(10);
      setB(20);
    });

    // Effect should only run once more, seeing both updates
    expect(values).toEqual([3, 30]);
  });

  test('nested batches', () => {
    const [count, setCount] = createSignal(0);
    const values: number[] = [];

    createEffect(() => { values.push(count()); });
    expect(values).toEqual([0]);

    batch(() => {
      setCount(1);
      batch(() => {
        setCount(2);
      });
      // Inner batch doesn't flush because outer is still active
      setCount(3);
    });

    expect(values).toEqual([0, 3]);
  });
});

describe('Signal class', () => {
  test('peek does not track', () => {
    const signal = new Signal(42);
    const fn = jest.fn();
    createEffect(() => { fn(signal.peek()); });
    expect(fn).toHaveBeenCalledTimes(1);
    signal.set(100);
    // Effect should NOT re-run because peek doesn't track
    expect(fn).toHaveBeenCalledTimes(1);
  });
});
