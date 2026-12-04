/* Browser verification. Install playwright@1.58.2 and @axe-core/playwright in an external prefix. */
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {pathToFileURL} = require("node:url");
const {chromium} = require("playwright");
const {AxeBuilder} = require("@axe-core/playwright");

const base = path.join(__dirname, "..");
const screenshots = path.join(__dirname, "screenshots");
const registry = require("../evidence/benchmark-registry.json");
const address = pathToFileURL(path.join(base, "report/index.html")).href;

(async () => {
  fs.mkdirSync(screenshots, {recursive: true});
  const browser = await chromium.launch();
  const context = await browser.newContext({
    offline: true,
    permissions: ["clipboard-read", "clipboard-write"],
  });
  const page = await context.newPage();
  const errors = [];
  const requests = [];
  page.on("pageerror", (error) => errors.push(error.message));
  page.on("request", (request) => {
    if (/^https?:/.test(request.url())) requests.push(request.url());
  });
  for (const width of [390, 768, 1024, 1440]) {
    await page.setViewportSize({width, height: width < 800 ? 900 : 1000});
    await page.goto(address);
    assert.equal(await page.locator("details.wp").count(), 16);
    assert.equal(await page.locator("figure.chart").count(), registry.charts.length);
    assert.equal(await page.locator("#toc").evaluate((element) => element.open), width > 780);
    const dimensions = () => document.documentElement.scrollWidth <= document.documentElement.clientWidth;
    assert(await page.evaluate(dimensions), "document width " + width);
    await page.screenshot({path: path.join(screenshots, "report-" + width + ".png")});
    await page.locator("#selection-matrix > summary").click();
    const container = page.locator("#selection-matrix .table-wrap");
    assert(await container.evaluate((node) => node.scrollWidth > node.clientWidth), "matrix needs independent horizontal scroll");
    assert(await page.evaluate(dimensions), "matrix width " + width);
    assert.equal(await page.locator(".matrix thead th").count(), 20);
    await page.goto(address + "#wp-08");
    assert(await page.locator("#wp-08").evaluate((node) => node.open));
    assert(await page.evaluate(dimensions), "open method width " + width);
  }

  await page.goto(address);
  await page.locator("#search").fill("forest oak");
  assert(await page.locator("#wp-07").isVisible());
  assert(!(await page.locator("#wp-04").isVisible()));
  await page.locator("#status-filter").selectOption("advisory");
  assert(!(await page.locator("#wp-07").isVisible()));
  await page.locator("#clear").click();
  await page.locator("#search").fill("ShakeUnlock");
  assert(await page.locator("#wp-09").isVisible());
  await page.locator("#search").fill("piche");
  assert(await page.locator("#wp-03").isVisible());
  await page.locator("#clear").click();
  assert.equal(await page.locator("details.wp:visible").count(), 16);
  for (const id of ["wp03-nis-tolerance", "wp06-oracle-tolerance"]) {
    const value = page.locator("#" + id);
    assert.equal(await value.count(), 1);
    assert.match(await value.textContent(), /1e-10/);
  }

  await page.goto(address + "#gnss-position-rmse");
  await page.locator("#gnss-position-rmse .bar-row a").first().click();
  const target = await page.evaluate(() => document.getElementById(location.hash.slice(1))?.closest("details.wp")?.open);
  assert.equal(target, true);
  await page.screenshot({path: path.join(screenshots, "benchmark-deep-link.png")});

  await page.goto(address + "#wp-01");
  const reproduction = page.locator("#wp-01 summary").filter({hasText: "Reproduction and original protocol"});
  await reproduction.click();
  const command = page.locator("#wp-01 .command").first();
  const transcript = await command.locator("code").textContent();
  await command.getByRole("button", {name: "Copy command"}).click();
  assert(
    await page.evaluate(async (expected) => {
      if (window.getSelection().toString() === expected) return true;
      try { return await navigator.clipboard.readText() === expected; } catch { return false; }
    }, transcript)
  );

  await page.goto(address);
  await page.keyboard.press("Tab");
  assert.equal(await page.evaluate(() => document.activeElement.textContent), "Skip to report");
  await page.keyboard.press("Enter");
  assert.equal(await page.evaluate(() => document.activeElement.id), "main");
  await page.locator("#theme").click();
  assert.equal(await page.locator("html").getAttribute("data-theme"), "dark");
  await page.reload();
  assert.equal(await page.locator("html").getAttribute("data-theme"), "dark");
  await page.screenshot({path: path.join(screenshots, "report-dark.png")});
  const dark = await new AxeBuilder({page}).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
  await page.locator("#theme").click();
  const light = await new AxeBuilder({page}).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
  for (const result of [dark, light]) assert.deepEqual(result.violations.map((v) => v.id), []);
  await page.emulateMedia({reducedMotion: "reduce"});
  assert(await page.evaluate(() => matchMedia("(prefers-reduced-motion: reduce)").matches));
  const printPath = process.env.AETRON_REPORT_PRINT || "/tmp/aetron-scientific-report-a4.pdf";
  await page.evaluate(() => document.querySelectorAll("details.wp").forEach((detail) => { detail.open = false; }));
  await page.pdf({path: printPath, format: "A4", preferCSSPageSize: true, printBackground: true});
  assert.deepEqual(errors, []);
  assert.deepEqual(requests, []);

  const noScript = await browser.newPage({javaScriptEnabled: false, offline: true});
  await noScript.goto(address);
  assert.equal(await noScript.locator("details.wp").count(), 16);
  await noScript.locator("#wp-04 > summary").click();
  assert(await noScript.locator("#wp-04 .wp-body").isVisible());
  assert(await noScript.getByRole("link", {name: "Work package evidence"}).first().isVisible());
  await browser.close();
  console.log("Report QA verified offline rendering, four widths, 20-column matrix, links, copy, keyboard, no-JS, two axe modes, and A4 print.");
})().catch((error) => { console.error(error); process.exit(1); });
