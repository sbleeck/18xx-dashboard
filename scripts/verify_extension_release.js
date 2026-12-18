#!/usr/bin/env node
/**
 * Full Opal/Node compatibility & fixture replay audit for 18xx-extension/.
 *
 * Verifies every game registered in Engine::GAME_METAS against the exact
 * compiled 18xx-extension/main.js and 18xx-extension/assets/g_*.js bundles:
 *   - 0 missing bundles
 *   - 0 script LoadErrors (e.g. stale Opal.load('engine/game/...'))
 *   - 0 require_tree / Engine.game_by_title failures
 *   - 0 player_value failures across all playable titles
 *   - 0 round.description failures across all playable titles
 *   - 0 fixture replay errors (all 1856 fixtures replayed to completion +
 *     representative fixtures across all other games)
 */

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const repoRoot = path.resolve(__dirname, '..');
const mainPath = path.join(repoRoot, '18xx-extension', 'main.js');
const depsPath = path.join(repoRoot, 'public', 'assets', 'deps.js');
const gameDir = path.join(repoRoot, '18xx-extension', 'assets');

for (const req of [depsPath, mainPath]) {
  if (!fs.existsSync(req)) {
    console.error(`ERROR: Missing required bundle: ${req}`);
    process.exit(1);
  }
}

function createRuntime() {
  const ctx = {
    console: { log: () => {}, warn: () => {}, error: console.error.bind(console), debug: () => {} },
    setTimeout,
    clearTimeout,
    setInterval,
    clearInterval,
    requestAnimationFrame: (fn) => setTimeout(fn, 0),
    cancelAnimationFrame: (id) => clearTimeout(id),
    performance: { now: () => Date.now() },
    URL,
    URLSearchParams,
    TextEncoder,
    TextDecoder,
    localStorage: { getItem: () => null, setItem: () => {}, removeItem: () => {} },
    sessionStorage: { getItem: () => null, setItem: () => {}, removeItem: () => {} },
    matchMedia: () => ({ matches: false, addEventListener: () => {} }),
    addEventListener: () => {},
    removeEventListener: () => {},
    innerWidth: 1920,
    innerHeight: 1080,
    history: { pushState: () => {}, replaceState: () => {} },
  };
  ctx.window = ctx;
  ctx.self = ctx;
  ctx.globalThis = ctx;
  ctx.navigator = { userAgent: 'node' };
  ctx.document = {
    createElement: () => ({ style: {}, setAttribute: () => {}, appendChild: () => {}, classList: { add: () => {}, remove: () => {} } }),
    getElementById: () => null,
    querySelector: () => null,
    querySelectorAll: () => [],
    addEventListener: () => {},
    head: { appendChild: () => {} },
    body: { appendChild: () => {}, style: {}, classList: { add: () => {}, remove: () => {} } },
    documentElement: { style: {}, classList: { add: () => {}, remove: () => {} } },
  };
  ctx.location = { href: 'https://18xx.games/', protocol: 'https:', host: '18xx.games', pathname: '/', search: '' };
  vm.createContext(ctx);
  vm.runInContext(fs.readFileSync(depsPath, 'utf8'), ctx, { filename: 'deps.js' });
  vm.runInContext(fs.readFileSync(mainPath, 'utf8'), ctx, { filename: 'main.js' });
  return ctx;
}

const ctx = createRuntime();
const Opal = ctx.Opal;
Opal.load('engine');
const Engine = Opal.Engine;
const metas = Engine.$$.GAME_METAS;

const results = {
  total: metas.length,
  abstractSkipped: [],
  missingBundle: [],
  scriptLoadErrors: [],
  requireErrors: [],
  initErrors: [],
  playerValueErrors: [],
  roundDescErrors: [],
  fixtureErrors: [],
  fixturesReplayed: 0,
  passed: [],
};

const loadedFiles = new Set();

function loadGameMeta(meta) {
  const title = String(meta.$title());
  const fsName = String(meta.$fs_name());
  const depTitle = meta.$$.DEPENDS_ON;
  if (depTitle && depTitle !== Opal.nil) {
    const depMeta = Engine.$meta_by_title(depTitle);
    const depRes = loadGameMeta(depMeta);
    if (!depRes.ok) return depRes;
  }

  const bundleFile = `${fsName}.js`;
  const bundlePath = path.join(gameDir, bundleFile);
  if (!fs.existsSync(bundlePath)) {
    return { ok: false, kind: 'missing', title, fsName };
  }

  if (!loadedFiles.has(bundleFile)) {
    loadedFiles.add(bundleFile);
    try {
      vm.runInContext(fs.readFileSync(bundlePath, 'utf8'), ctx, { filename: bundleFile });
    } catch (e) {
      results.scriptLoadErrors.push({ title, fsName, error: `${e.name}: ${e.message}` });
      return { ok: false, kind: 'script', title, fsName, error: `${e.name}: ${e.message}` };
    }
  }

  try {
    Opal.Kernel.$require_tree(`engine/game/${fsName}`);
    const gameClass = Engine.$game_by_title(title);
    if (!gameClass || gameClass === Opal.nil) {
      throw new Error(`Engine.game_by_title("${title}") returned nil`);
    }
    return { ok: true, gameClass };
  } catch (e) {
    return { ok: false, kind: 'require', title, fsName, error: `${e.name}: ${e.message}` };
  }
}

for (const meta of metas) {
  const title = String(meta.$title());
  const fsName = String(meta.$fs_name());
  const loadRes = loadGameMeta(meta);
  if (!loadRes.ok) {
    if (loadRes.kind === 'missing') {
      results.missingBundle.push({ title, fsName });
    } else if (loadRes.kind === 'require') {
      results.requireErrors.push({ title, fsName, error: loadRes.error });
    }
    continue;
  }

  const { gameClass } = loadRes;

  // Abstract parent game classes (e.g. 18ZOO base class) have PLAYER_RANGE = nil on Game.
  const pr = gameClass.$$.PLAYER_RANGE;
  if (!pr || pr === Opal.nil || typeof pr[0] !== 'number') {
    results.abstractSkipped.push(title);
    continue;
  }

  const minP = pr[0];
  const maxP = typeof pr[1] === 'number' ? pr[1] : minP;
  const count = minP <= maxP ? Math.min(Math.max(minP, 3), maxP) : minP;

  let game = null;
  try {
    const players = vm.runInContext(`Array.from({ length: ${count} }, (_, i) => "P" + (i + 1))`, ctx);
    game = gameClass.$new(players);
  } catch (e) {
    results.initErrors.push({ title, fsName, error: `${e.name}: ${e.message}` });
    continue;
  }

  let hasErr = false;
  try {
    for (const p of game.$players()) {
      game.$player_value(p);
    }
  } catch (e) {
    hasErr = true;
    results.playerValueErrors.push({ title, fsName, error: `${e.name}: ${e.message}` });
  }

  try {
    const desc = String(game.$round().$description());
    if (!desc) throw new Error('Empty round description');
  } catch (e) {
    hasErr = true;
    results.roundDescErrors.push({ title, fsName, error: `${e.name}: ${e.message}` });
  }

  // Fixture replay: replay all 1856 fixtures to full completion, and 1 fixture (up to 80 actions) per other game.
  const fixtureDir = path.join(repoRoot, 'spec', 'fixtures', title);
  if (fs.existsSync(fixtureDir)) {
    const fixtures = fs.readdirSync(fixtureDir).filter((f) => f.endsWith('.json')).sort();
    const toTest = title === '1856' ? fixtures : fixtures.slice(0, 1);
    for (const f of toTest) {
      try {
        const rawStr = fs.readFileSync(path.join(fixtureDir, f), 'utf8');
        const fullReplay = title === '1856';
        const info = vm.runInContext(`(function(s, full) {
          var raw = Opal.JSON.$parse(s);
          var opts = full ? Opal.hash({}) : Opal.hash({ at_action: Math.min((raw['$[]']('actions') ? raw['$[]']('actions').$length() : 0), 80) });
          var g = Opal.Engine.$$.Game.$load(raw, opts);
          var exc = g.$exception();
          var fin = Boolean(g['$finished']());
          if (!fin) { String(g.$round().$description()); }
          g.$players().forEach(function(p) { g.$player_value(p); });
          return { exc: exc === Opal.nil ? null : String(exc.$message()) };
        })`, ctx)(rawStr, fullReplay);
        if (info.exc) {
          throw new Error(`game.exception = ${info.exc}`);
        }
        results.fixturesReplayed += 1;
      } catch (e) {
        hasErr = true;
        results.fixtureErrors.push({ title, fsName, fixture: f, error: `${e.name}: ${e.message}` });
      }
    }
  }

  if (!hasErr) {
    results.passed.push(title);
  }
}

const playableTotal = results.total - results.abstractSkipped.length;
console.log('18xx Extension Release Compatibility Audit');
console.log('==========================================');
console.log(`Total GAME_METAS:        ${results.total} (${playableTotal} playable, ${results.abstractSkipped.length} abstract base)`);
console.log(`Playable games passed:   ${results.passed.length} / ${playableTotal}`);
console.log(`Fixtures replayed:       ${results.fixturesReplayed}`);
console.log(`Missing bundles:         ${results.missingBundle.length}`);
console.log(`Script LoadErrors:       ${results.scriptLoadErrors.length}`);
console.log(`Require errors:          ${results.requireErrors.length}`);
console.log(`Init errors:             ${results.initErrors.length}`);
console.log(`player_value errors:     ${results.playerValueErrors.length}`);
console.log(`round.description errs:  ${results.roundDescErrors.length}`);
console.log(`Fixture replay errors:   ${results.fixtureErrors.length}`);

const failureCount =
  results.missingBundle.length +
  results.scriptLoadErrors.length +
  results.requireErrors.length +
  results.initErrors.length +
  results.playerValueErrors.length +
  results.roundDescErrors.length +
  results.fixtureErrors.length;

if (failureCount > 0) {
  for (const [label, list] of [
    ['Missing bundles', results.missingBundle],
    ['Script LoadErrors', results.scriptLoadErrors],
    ['Require errors', results.requireErrors],
    ['Init errors', results.initErrors],
    ['player_value errors', results.playerValueErrors],
    ['round.description errors', results.roundDescErrors],
    ['Fixture replay errors', results.fixtureErrors],
  ]) {
    if (list.length) {
      console.error(`\n--- ${label} ---`);
      for (const item of list.slice(0, 20)) {
        console.error(`  ${item.title} (${item.fsName})${item.fixture ? ` [${item.fixture}]` : ''}: ${item.error || 'missing'}`);
      }
    }
  }
  process.exit(1);
}

console.log('PASS: All playable games and fixtures verified cleanly against 18xx-extension/.');
