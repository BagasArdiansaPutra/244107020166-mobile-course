/*
 * Menjalankan aplikasi web hasil `flutter build web --profile` di Chrome,
 * menangkap log `PERF_*` dari Dart, lalu menyimpan screenshot + metrik.
 *
 * Pemakaian (dari root project):
 *   node tool/capture_profile.js before
 *   node tool/capture_profile.js after
 *
 * Prasyarat: build/web sudah berisi build profile untuk main_perf.dart dan
 * server statis berjalan di http://127.0.0.1:8080.
 */
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const label = process.argv[2] || 'run';
const root = path.resolve(__dirname, '..');
const outDir = path.join(root, 'screenshots');
const metricsDir = path.join(root, 'docs', 'metrics');
const url = process.env.PERF_URL || 'http://127.0.0.1:8080/';
fs.mkdirSync(outDir, { recursive: true });
fs.mkdirSync(metricsDir, { recursive: true });

const logs = [];
const result = { label, screenshots: [], metrics: {} };

function log(line) {
  console.log(line);
  logs.push(line);
}

(async () => {
  const browser = await chromium.launch({
    channel: 'chrome',
    headless: true,
    args: [
      '--enable-precise-memory-info',
      '--js-flags=--expose-gc',
      '--disable-background-timer-throttling',
      '--disable-renderer-backgrounding',
    ],
  });
  const context = await browser.newContext({
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 1,
  });
  const page = await context.newPage();
  page.on('console', (msg) => {
    const text = msg.text();
    log(`[console:${msg.type()}] ${text}`);
    handle(text).catch((error) => console.error('handler error', error));
  });
  page.on('pageerror', (error) => log(`[pageerror] ${error.message}`));

  const client = await context.newCDPSession(page);
  await client.send('Performance.enable');

  async function cdpMetrics({ collectGarbage = false } = {}) {
    if (collectGarbage) {
      try {
        await client.send('HeapProfiler.collectGarbage');
        await page.waitForTimeout(250);
      } catch (error) {
        log(`[warn] GC: ${error.message}`);
      }
    }
    const { metrics } = await client.send('Performance.getMetrics');
    return Object.fromEntries(metrics.map((m) => [m.name, m.value]));
  }

  async function screenshot(name) {
    const file = path.join(outDir, name);
    await page.screenshot({ path: file });
    result.screenshots.push(name);
    log(`[screenshot] ${name}`);
  }

  let finished;
  const done = new Promise((resolve) => {
    finished = resolve;
  });

  async function handle(text) {
    if (text.includes('PERF_INTERACTIVE_READY')) {
      await page.waitForTimeout(800);
      await screenshot(`${label}-app.png`);
      finished();
      return;
    }
    if (text.includes('PERF_READY_LIST')) {
      await page.waitForTimeout(500);
      result.metrics.beforeScroll = await cdpMetrics();
      await screenshot(`${label}-app.png`);
      return;
    }
    if (text.includes('PERF_CHECKPOINT_SCROLLED')) {
      await page.waitForTimeout(150);
      await screenshot(`${label}-scrolled.png`);
      return;
    }
    if (text.includes('PERF_CHECKPOINT_DETAIL')) {
      await page.waitForTimeout(700);
      await screenshot(`${label}-detail.png`);
      result.metrics.detail = await cdpMetrics();
      return;
    }
    if (text.includes('PERF_COLD_START ')) {
      const json = text.slice(text.indexOf('{'));
      try {
        result.coldStart = JSON.parse(json);
      } catch (error) {
        result.coldStart = { parseError: `${error}`, raw: json };
      }
      return;
    }
    if (text.includes('PERF_RESULT ')) {
      const json = text.slice(text.indexOf('{'));
      try {
        result.profile = JSON.parse(json);
      } catch (error) {
        result.profile = { parseError: `${error}`, raw: json };
      }
      return;
    }
    if (text.includes('PERF_PHASE ')) {
      const json = text.slice(text.indexOf('{'));
      try {
        const phase = JSON.parse(json);
        result.phases = result.phases || {};
        result.phases[phase.phase] = phase;
      } catch (error) {
        result.phases = result.phases || {};
        result.phases.unparsed = { parseError: `${error}`, raw: json };
      }
      return;
    }
    if (text.includes('PERF_MEMORY_BEFORE_NAV')) {
      result.metrics.memoryBeforeNav = await cdpMetrics({ collectGarbage: true });
      return;
    }
    if (text.includes('PERF_MEMORY_AFTER_NAV')) {
      await page.waitForTimeout(500);
      result.metrics.memoryAfterNav = await cdpMetrics({ collectGarbage: true });
      return;
    }
    if (text.includes('PERF_SCENARIO_DONE')) {
      await screenshot(`${label}-after-scenario.png`);
      finished();
    }
  }

  log(`[open] ${url}`);
  await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 120000 });
  await Promise.race([
    done,
    new Promise((_, reject) =>
      setTimeout(() => reject(new Error('timeout waiting PERF_SCENARIO_DONE')), 240000),
    ),
  ]);

  result.console = logs;
  fs.writeFileSync(
    path.join(metricsDir, `${label}-metrics.json`),
    JSON.stringify(result, null, 2),
  );
  log(`[saved] docs/metrics/${label}-metrics.json`);
  await browser.close();
})().catch(async (error) => {
  console.error(error);
  process.exitCode = 1;
});