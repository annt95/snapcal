export type Pair = [number, number];
export interface WireItem {
  name: string;
  grams: Pair;
  kcal: Pair;
  protein: Pair;
  carbs: Pair;
  fat: Pair;
}
export type Wire =
  | { v: 1; status: 'not_food' }
  | {
      v: 1;
      status: 'ok';
      confidence: 'low' | 'medium' | 'high';
      items: WireItem[];
    };

export const MAX_ITEMS = 12;
export const MAX_NAME_LENGTH = 80;
// Per-item upper bounds; contract/estimate/README.md is the shared source.
const LIMITS = { grams: 3000, kcal: 5000, protein: 500, carbs: 500, fat: 500 };
const FIELDS = ['grams', 'kcal', 'protein', 'carbs', 'fat'] as const;
const CONFIDENCE = ['low', 'medium', 'high'];

function isRecord(x: unknown): x is Record<string, unknown> {
  return typeof x === 'object' && x !== null && !Array.isArray(x);
}

function inBounds(x: unknown, max: number): x is number {
  return typeof x === 'number' && Number.isFinite(x) && x >= 0 && x <= max;
}

function isPair(x: unknown, max: number): x is Pair {
  return (
    Array.isArray(x) && x.length === 2 && inBounds(x[0], max) && inBounds(x[1], max)
  );
}

/** Wire-format guard (the shape the app parser accepts). Order is not checked. */
export function isWire(x: unknown): x is Wire {
  if (!isRecord(x) || x['v'] !== 1) return false;
  if (x['status'] === 'not_food') return true;
  if (x['status'] !== 'ok') return false;
  if (typeof x['confidence'] !== 'string' || !CONFIDENCE.includes(x['confidence'])) {
    return false;
  }
  const items = x['items'];
  if (!Array.isArray(items) || items.length < 1 || items.length > MAX_ITEMS) {
    return false;
  }
  return items.every(
    (it) =>
      isRecord(it) &&
      typeof it['name'] === 'string' &&
      FIELDS.every((f) => isPair(it[f], LIMITS[f])),
  );
}

function cleanName(raw: string): string {
  // eslint-disable-next-line no-control-regex
  return raw.replace(/[\u0000-\u001f\u007f-\u009f]/g, '').trim().slice(0, MAX_NAME_LENGTH).trim();
}

/**
 * Checks what the model returned and converts it to the wire format. It does
 * not reorder or widen ranges: that is the app's job (contract README).
 */
export function validateModelOutput(json: unknown): Wire | { code: 'bad_model_output' } {
  const bad = { code: 'bad_model_output' } as const;
  if (!isRecord(json)) return bad;
  const { is_food, confidence, items } = json;
  if (typeof is_food !== 'boolean' || !Array.isArray(items)) return bad;
  if (items.length > MAX_ITEMS) return bad;
  if (typeof confidence !== 'string' || !CONFIDENCE.includes(confidence)) return bad;
  if (!is_food || items.length === 0) return { v: 1, status: 'not_food' };

  const out: WireItem[] = [];
  for (const it of items) {
    if (!isRecord(it) || typeof it['name'] !== 'string') return bad;
    const pairs: Partial<Record<(typeof FIELDS)[number], Pair>> = {};
    for (const f of FIELDS) {
      const lo = it[`${f}_low`];
      const hi = it[`${f}_high`];
      if (!inBounds(lo, LIMITS[f]) || !inBounds(hi, LIMITS[f])) return bad;
      pairs[f] = [lo, hi];
    }
    const name = cleanName(it['name']);
    if (name === '') continue; // blank names are dropped, as in the app parser
    out.push({
      name,
      grams: pairs.grams!,
      kcal: pairs.kcal!,
      protein: pairs.protein!,
      carbs: pairs.carbs!,
      fat: pairs.fat!,
    });
  }
  if (out.length === 0) return { v: 1, status: 'not_food' };
  return { v: 1, status: 'ok', confidence: confidence as 'low' | 'medium' | 'high', items: out };
}
