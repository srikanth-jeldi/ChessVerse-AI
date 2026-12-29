import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';

const adapter = readFileSync(new URL('../mobile/web/startup.js', import.meta.url), 'utf8');
const url = 'https://api.chessverseai.com/api/v1/health';

test('portal requests the SDK before graphics detection and probes once', () => {
  const source = readFileSync(new URL('../mobile/web/zoko-preview.js', import.meta.url), 'utf8');
  for (const supported of [true, false]) {
    let probes = 0;
    let released = 0;
    let script;
    const window = {};
    window.parent = window;
    vm.runInNewContext(source, {
      window,
      document: {
        head: { appendChild(node) { script = node; } },
        createElement(type) {
          if (type === 'script') return {};
          return {
            getContext() {
              probes++;
              return supported ? {
                getExtension: () => ({ loseContext() { released++; } }),
              } : null;
            },
          };
        },
      },
    });
    assert.match(script.src, /zokogames-sdk/);
    assert.equal(probes, 0);
    assert.equal(window.chessverseReduceBoardEffects, !supported);
    assert.equal(window.chessverseReduceBoardEffects, !supported);
    assert.equal(probes, 1);
    assert.equal(released, Number(supported));
  }
});

function load(entries) {
  let notify;
  class PerformanceObserver {
    static supportedEntryTypes = ['resource'];
    constructor(callback) { notify = callback; }
    observe() {}
  }
  const window = { PerformanceObserver, clearTimeout() {} };
  window.parent = window;
  vm.runInNewContext(adapter, {
    window, PerformanceObserver,
    performance: { now: () => 100, getEntriesByName: () => entries },
    document: { getElementById: () => ({}), createElement: () => ({}), head: { appendChild() {} } },
  });
  return {
    read: () => window.chessverseProbeDuration(url, window.chessverseProbeStart()),
    observe: entry => notify({ getEntries: () => [entry] }),
  };
}

test('ignores stale probes and uses completed network time despite delayed callbacks', () => {
  const entries = [{ startTime: 90, duration: 3000 }];
  const probe = load(entries);
  assert.equal(probe.read(), -1);
  entries.push({ startTime: 101, duration: 97 });
  assert.equal(probe.read(), 97);
});

test('a real slow response still counts when the resource buffer fills', () => {
  const probe = load([]);
  probe.observe({ name: url + '/other', startTime: 105, duration: 50 });
  assert.equal(probe.read(), -1);
  probe.observe({ name: url, startTime: 108, duration: 3150 });
  assert.equal(probe.read(), 3150);
});
