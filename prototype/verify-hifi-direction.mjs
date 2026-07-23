import { createRequire } from "node:module";
import { writeFile } from "node:fs/promises";
import { existsSync, readdirSync } from "node:fs";
import { pathToFileURL } from "node:url";
import path from "node:path";

const require = createRequire(import.meta.url);
const npxCacheRoot = "C:\\Users\\Administrator\\AppData\\Local\\npm-cache\\_npx";
const playwrightRoots = existsSync(npxCacheRoot)
  ? readdirSync(npxCacheRoot).map((entry) => path.join(npxCacheRoot, entry, "node_modules"))
  : [];
const completeModuleRoot = playwrightRoots.find((root) =>
  existsSync(path.join(root, "playwright")) && existsSync(path.join(root, "playwright-core"))
);

if (!completeModuleRoot) {
  throw new Error("找不到完整的 Playwright 安裝。請先執行 npx playwright --version。");
}

const { chromium } = require(path.join(completeModuleRoot, "playwright"));
const prototypePath = path.resolve("prototype", "帶齊-高保真-方向預覽.html");
const artifactDir = path.resolve("prototype", "artifacts");
const pageUrl = pathToFileURL(prototypePath).href;
const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 1360, height: 960 }, deviceScaleFactor: 1 });
const errors = [];
const checks = [];

page.on("pageerror", (error) => errors.push(`pageerror: ${error.message}`));
page.on("console", (message) => {
  if (message.type() === "error") errors.push(`console: ${message.text()}`);
});

async function check(name, action) {
  try {
    await action();
    checks.push({ name, status: "passed" });
  } catch (error) {
    checks.push({ name, status: "failed", error: error.message });
    throw error;
  }
}

try {
  await page.goto(pageUrl, { waitUntil: "networkidle" });
  await page.locator("[data-testid='dashboard']").waitFor();

  for (const [id, label] of [["forest", "森野紙感"], ["airy", "系統清爽"], ["alert", "風險聚焦"]]) {
    await check(`切換${label}`, async () => {
      await page.locator(`[data-testid='theme-${id}']`).click();
      await page.locator("[data-testid='active-theme']").filter({ hasText: label }).waitFor();
      await page.waitForTimeout(240);
      await page.screenshot({ path: path.join(artifactDir, `hifi-direction-${id}.png`), fullPage: true });
    });
  }

  await check("代表性主要動作可點擊", async () => {
    await page.locator("[data-testid='next-action']").click();
  });
} finally {
  await browser.close();
}

const report = {
  generatedAt: new Date().toISOString(),
  prototype: prototypePath,
  checks,
  consoleErrors: errors,
  passed: checks.every((item) => item.status === "passed") && errors.length === 0,
};

await writeFile(path.join(artifactDir, "hifi-direction-verification.json"), JSON.stringify(report, null, 2), "utf8");

if (!report.passed) {
  process.stderr.write(`${JSON.stringify(report, null, 2)}\n`);
  process.exit(1);
}

process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
