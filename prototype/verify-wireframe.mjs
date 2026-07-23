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

const prototypePath = path.resolve("prototype", "帶齊-低保真-Wireframe.html");
const artifactDir = path.resolve("prototype", "artifacts");
const pageUrl = pathToFileURL(prototypePath).href;

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 1280, height: 900 }, deviceScaleFactor: 1 });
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
  await page.locator("[data-testid='create-activity']").waitFor();

  await check("建立活動主路徑", async () => {
    await page.locator("[data-testid='create-activity']").click();
    await page.locator("[data-testid='type-next']").click();
    await page.locator("[data-testid='details-next']").click();
    await page.locator("[data-testid='people-next']").click();
    await page.locator("[data-testid='smart-recommend']").click();
    await page.locator("[data-testid='recommendations-next']").waitFor({ timeout: 5000 });
    await page.locator("[data-testid='recommendations-next']").click();
    await page.locator("[data-testid='assign-next']").click();
    await page.locator("[data-testid='create-confirm']").click();
    await page.locator("[data-testid='invite-members']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "wireframe-created.png"), fullPage: true });
  });

  await check("裝載模式與重要物品交接", async () => {
    await page.locator("[data-testid='flow-loading']").click();
    await page.locator("[data-testid='start-loading']").click();
    await page.locator("[data-testid='load-tent']").click();
    await page.locator("[data-testid='load-lamp']").click();
    await page.locator("text=等待複核").first().waitFor();
    await page.screenshot({ path: path.join(artifactDir, "wireframe-loading.png"), fullPage: true });
    await page.locator("[data-testid='finish-loading']").click();
    await page.locator("[data-testid='to-departure']").waitFor();
  });

  await check("出發前總檢查與領隊決策", async () => {
    await page.locator("[data-testid='flow-departure']").click();
    await page.locator("[data-testid='start-departure-check']").click();

    for (const [item, decision] of [["tent", "override"], ["poles", "substitute"], ["water", "waive"]]) {
      const itemButton = page.locator(`[data-testid='departure-item-${item}']`);
      if (await itemButton.isEnabled()) {
        await itemButton.click();
        await page.locator(`[data-testid='decision-${decision}']`).click();
      }
    }

    await page.locator("[data-testid='departure-summary']").click();
    await page.locator("[data-testid='confirm-departure']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "wireframe-departure-summary.png"), fullPage: true });
    await page.locator("[data-testid='confirm-departure']").click();
    await page.getByText("已完成出發確認").waitFor();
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

await writeFile(path.join(artifactDir, "wireframe-verification.json"), JSON.stringify(report, null, 2), "utf8");

if (!report.passed) {
  process.stderr.write(`${JSON.stringify(report, null, 2)}\n`);
  process.exit(1);
}

process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
