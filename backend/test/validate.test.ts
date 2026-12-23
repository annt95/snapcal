import assert from 'node:assert/strict';
import { test } from 'node:test';
import { isWire, validateModelOutput } from '../src/validate.js';
import { item } from './helpers.js';

const ok = (items: unknown[], extra: object = {}) => ({ is_food: true, confidence: 'medium', items, ...extra });

test('good outputs convert to wire pairs', () => {
  const w = validateModelOutput(ok([item('Rice')]));
  assert.deepEqual(w, {
    v: 1, status: 'ok', confidence: 'medium',
    items: [{ name: 'Rice', grams: [100, 200], kcal: [150, 250], protein: [5, 9], carbs: [20, 30], fat: [3, 6] }],
  });
  assert.ok(isWire(w));
});

test('swapped pair is passed through, not reordered', () => {
  const swapped = { ...item('A'), kcal_low: 300, kcal_high: 100 };
  const w = validateModelOutput(ok([swapped]));
  assert.ok(isWire(w) && w.status === 'ok');
  if (w.status === 'ok') assert.deepEqual(w.items[0]!.kcal, [300, 100]);
});

test('names are trimmed, control characters removed, cut at 80', () => {
  const w = validateModelOutput(ok([item('  A\u0000b\nc  '), item('x'.repeat(200))]));
  assert.ok(isWire(w) && w.status === 'ok');
  if (w.status === 'ok') {
    assert.equal(w.items[0]!.name, 'Abc');
    assert.equal(w.items[1]!.name.length, 80);
  }
});

test('not food', () => {
  const nf = { v: 1, status: 'not_food' };
  assert.deepEqual(validateModelOutput(ok([], {})), nf);
  assert.deepEqual(validateModelOutput(ok([item('A')], { is_food: false })), nf);
  assert.deepEqual(validateModelOutput(ok([item('   ')])), nf);
});

const BAD: Array<[string, unknown]> = [
  ['null', null],
  ['array', []],
  ['is_food missing', { confidence: 'low', items: [] }],
  ['bad confidence', ok([item('A')], { confidence: 'sure' })],
  ['items not array', ok([item('A')], { items: 'x' })],
  ['negative', ok([{ ...item('A'), kcal_low: -1 }])],
  ['NaN as string', ok([{ ...item('A'), kcal_low: 'NaN' }])],
  ['null number', ok([{ ...item('A'), kcal_low: null }])],
  ['missing field', ok([{ ...item('A'), fat_high: undefined }])],
  ['kcal 6000', ok([{ ...item('A'), kcal_high: 6000 }])],
  ['grams 3001', ok([{ ...item('A'), grams_high: 3001 }])],
  ['macro 501', ok([{ ...item('A'), carbs_high: 501 }])],
  ['13 items', ok(Array.from({ length: 13 }, (_, i) => item(`i${i}`)))],
  ['name not string', ok([{ ...item('A'), name: 5 }])],
];
for (const [label, input] of BAD) {
  test(`rejected: ${label}`, () => {
    assert.deepEqual(validateModelOutput(input), { code: 'bad_model_output' });
  });
}

test('12 items and boundary values are accepted', () => {
  const edge = { ...item('A'), kcal_high: 5000, grams_high: 3000, fat_high: 500 };
  assert.ok(isWire(validateModelOutput(ok([edge, ...Array.from({ length: 11 }, (_, i) => item(`i${i}`))]))));
});
