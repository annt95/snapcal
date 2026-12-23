import { LOOKUP_SCRIPT, REMEMBER_SCRIPT, STALE_SCRIPT } from '../src/entitlement.js';
import { FINISH_SCRIPT, RESERVE_SCRIPT, SESSION_SCRIPT } from '../src/quota.js';
import type { Store } from '../src/store.js';

/**
 * In-memory stand-in for Redis. It does NOT run the Lua: it mirrors the
 * scripts in TypeScript, so these tests cover the handler and the arguments,
 * not the scripts themselves. Each call is atomic, like a Redis script.
 */
export class FakeStore implements Store {
  values = new Map<string, number>();
  ttls = new Map<string, number>();
  calls: Array<{ script: string; keys: string[]; args: number[] }> = [];
  /** Cached plan answers, which unlike the counters here do expire. */
  plans = new Map<string, { plan: 'pro' | 'free'; until: number }>();
  now: () => number = () => 0;
  /** Last-known-Pro keys and when they expire. */
  stale = new Map<string, number>();
  /** Which calls throw, as an unreachable store would. */
  failing: (script: string) => boolean = () => false;

  /** The one key containing every given part; 0 when there is none. */
  get(...parts: string[]): number {
    const found = [...this.values].filter(([k]) => parts.every((p) => k.includes(p)));
    if (found.length > 1) throw new Error(`ambiguous: ${parts.join(' ')}`);
    return found[0]?.[1] ?? 0;
  }

  async eval(script: string, keys: string[], args: number[]): Promise<unknown> {
    await Promise.resolve();
    this.calls.push({ script, keys, args });
    if (this.failing(script)) throw new Error('store down');
    const count = (i: number): number => this.values.get(keys[i]!) ?? 0;
    const add = (i: number, n: number): void => {
      this.values.set(keys[i]!, count(i) + n);
    };
    if (script === SESSION_SCRIPT) {
      const [limit, ttl] = args as [number, number];
      if (count(0) >= limit) return 'ip';
      add(0, 1);
      this.ttls.set(keys[0]!, ttl);
      return 'ok';
    }
    if (script === LOOKUP_SCRIPT) {
      const hit = this.plans.get(keys[0]!);
      if (hit && hit.until > this.now()) return hit.plan;
      const [limit, ttl] = args as [number, number];
      if (count(1) >= limit) return (this.stale.get(keys[2]!) ?? 0) > this.now() ? 'ip_stale' : 'ip';
      add(1, 1);
      this.ttls.set(keys[1]!, ttl);
      return 'miss';
    }
    if (script === REMEMBER_SCRIPT) {
      const [pro, ms, staleMs] = args as [number, number, number];
      if (pro === 1) this.stale.set(keys[1]!, this.now() + staleMs);
      else this.stale.delete(keys[1]!);
      this.plans.set(keys[0]!, { plan: pro === 1 ? 'pro' : 'free', until: this.now() + ms });
      return 'ok';
    }
    if (script === STALE_SCRIPT) return (this.stale.get(keys[0]!) ?? 0) > this.now() ? 1 : 0;
    if (script === RESERVE_SCRIPT) {
      const [day, month, ip, cap, cost, dayTtl, monthTtl] = args as [
        number, number, number, number, number, number, number,
      ];
      if (count(0) >= day) return 'day';
      if (month >= 0 && count(1) >= month) return 'month';
      if (count(2) >= ip) return 'ip';
      if (count(3) + cost > cap) return 'spend';
      const writes: Array<[number, number, number]> = [
        [0, 1, dayTtl],
        [2, 1, dayTtl],
        [3, cost, dayTtl],
      ];
      if (month >= 0) writes.push([1, 1, monthTtl]);
      for (const [i, n, ttl] of writes) {
        add(i, n);
        this.ttls.set(keys[i]!, ttl);
      }
      return 'ok';
    }
    if (script === FINISH_SCRIPT) {
      const [refund, delta] = args as [number, number];
      for (let i = 0; i < refund; i++) if (count(i) > 0) add(i, -1);
      if (delta !== 0 && this.values.has(keys[2]!)) add(2, delta);
      return 'ok';
    }
    throw new Error('unknown script');
  }
}
