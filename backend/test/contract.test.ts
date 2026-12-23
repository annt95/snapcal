import assert from 'node:assert/strict';
import { readdirSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { isWire } from '../src/validate.js';
import { fixture } from './helpers.js';

const files = readdirSync(join(process.cwd(), '..', 'contract', 'estimate'));

for (const f of files.filter((n) => /^(ok_.*|not_food)\.json$/.test(n))) {
  test(`fixture ${f} round-trips through the wire guard`, () => {
    const parsed = fixture(f);
    assert.ok(isWire(parsed));
    assert.deepEqual(JSON.parse(JSON.stringify(parsed)), parsed);
  });
}

for (const f of files.filter((n) => /^bad_.*\.json$/.test(n))) {
  test(`off-contract fixture ${f} is rejected by the wire guard`, () => {
    assert.ok(!isWire(fixture(f)));
  });
}

test('fixtures were found', () => {
  assert.ok(files.length >= 8);
});
