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
if (!completeModuleRoot) throw new Error("找不到完整的 Playwright 安裝。請先執行 npx playwright --version。");

const { chromium } = require(path.join(completeModuleRoot, "playwright"));
const prototypePath = path.resolve("prototype", "帶齊-高保真-iOS-Flow-Demo.html");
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

async function openFresh() {
  await page.goto(pageUrl, { waitUntil: "networkidle" });
  await page.locator("[data-testid='app-phone']").waitFor();
}

async function reachRecommendationScreen() {
  await page.locator("[data-testid='create-activity']").click();
  await page.locator("[data-testid='type-next']").click();
  await page.locator("[data-testid='details-next']").click();
  await page.locator("[data-testid='people-next']").click();
  await page.locator("[data-testid='smart-recommend']").click();
  await page.locator("[data-testid='recommendations-next']").waitFor({ timeout: 5000 });
}

try {
  await openFresh();

  await check("待審建議可修改並自行新增", async () => {
    await reachRecommendationScreen();
    await page.locator("[data-testid='edit-suggestion-tent']").click();
    await page.locator("[data-testid='item-plus']").click();
    await page.screenshot({ path: path.join(artifactDir, "hifi-item-editor-sheet.png"), fullPage: true });
    await page.locator("[data-testid='item-save']").click();
    await page.locator("[data-testid='add-suggestion-item']").click();
    await page.locator("[data-testid='item-name-input']").fill("保溫瓶");
    await page.locator("[data-testid='item-category-input']").fill("飲食與炊事");
    await page.locator("[data-testid='item-save']").click();
    await page.getByText("保溫瓶", { exact: true }).waitFor();
  });

  await check("活動後清單可新增、修改、排序與刪除", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-checklist']").click();
    await page.locator("[data-testid='add-checklist-item']").click();
    await page.locator("[data-testid='item-name-input']").fill("防蚊液");
    await page.locator("[data-testid='item-category-input']").fill("個人防護");
    await page.locator("[data-testid='item-plus']").click();
    await page.locator("[data-testid='item-important']").click();
    await page.locator("[data-testid='item-save']").click();
    await page.locator("[data-testid^='checklist-item-custom-']").filter({ hasText: "防蚊液" }).waitFor();

    await page.locator("[data-testid='edit-item-tent']").click();
    await page.locator("[data-testid='item-plus']").click();
    await page.locator("[data-testid='item-save']").click();
    await page.locator("[data-testid='checklist-item-tent']").getByText("2 頂", { exact: false }).waitFor();
    await page.locator("[data-testid='move-down-tent']").click();
    await page.locator(".checklist-item .checklist-name").first().filter({ hasText: "營柱與營釘" }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-checklist-editor.png"), fullPage: true });

    const customRow = page.locator(".checklist-item").filter({ hasText: "防蚊液" });
    await customRow.getByText("編輯", { exact: true }).click();
    await page.locator("[data-testid='item-delete']").click();
    await page.getByText("防蚊液", { exact: true }).waitFor({ state: "detached" });
  });

  await check("通知權限、鎖定畫面快速操作與問題改派", async () => {
    await openFresh();
    await page.locator("[data-testid='toggle-notifications']").click();
    await page.locator("[data-testid='flow-reminder']").click();
    await page.getByText("通知尚未開啟；活動與清單仍可正常使用。", { exact: true }).waitFor();
    await page.waitForTimeout(250);
    await page.screenshot({ path: path.join(artifactDir, "hifi-reminder-permission.png"), fullPage: true });
    await page.locator("[data-testid='enable-reminders']").click();
    await page.locator("[data-testid='preview-reminder']").click();
    await page.locator("[data-testid='lock-notification']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-reminder-lock-screen.png"), fullPage: true });
    await page.locator("[data-testid='reminder-problem']").click();
    await page.locator("[data-testid='problem-reassign']").click();
    await page.getByText("已請求領隊改派", { exact: true }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-reminder-problem-resolved.png"), fullPage: true });
  });

  await check("稍後提醒、提醒設定與領隊逾時升級", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-reminder']").click();
    await page.locator("[data-testid='enable-reminders']").click();
    await page.locator("[data-testid='reminder-settings']").click();
    await page.locator("[data-testid='setting-private']").click();
    await page.locator("[data-testid='setting-private']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-reminder-settings.png"), fullPage: true });
    if (await page.locator("[data-testid='setting-private']").getAttribute("aria-pressed") !== "true") {
      throw new Error("鎖定畫面隱私設定沒有更新");
    }
    await page.getByLabel("返回").click();
    await page.locator("[data-testid='preview-reminder']").click();
    await page.locator("[data-testid='reminder-snooze']").click();
    await page.locator("[data-testid='snooze-60']").click();
    await page.getByText("已延後 1 小時", { exact: true }).waitFor();
    await page.locator("[data-testid='back-reminder-plan']").click();
    await page.locator("[data-testid='preview-escalation']").click();
    await page.locator("[data-testid='escalation-card']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-reminder-escalation.png"), fullPage: true });
    await page.locator("[data-testid='leader-handle']").click();
    await page.locator("[data-testid='leader-reassign']").click();
    await page.getByText("已重新指派給林怡君", { exact: true }).waitFor();
  });

  await check("領隊指派與成員自行認領", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-team']").click();
    await page.locator("[data-testid='claim-chairs']").click();
    await page.locator("[data-testid='assignment-chairs']").filter({ hasText: "林怡君" }).waitFor();
    await page.locator("[data-testid='assign-table']").click();
    await page.locator("[data-testid='assign-chen']").click();
    await page.locator("[data-testid='assignment-table']").filter({ hasText: "陳柏翰" }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-team-assignment.png"), fullPage: true });
  });

  await check("禁止自我複核並完成他人物品確認", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-team']").click();
    await page.locator("[data-testid='open-verification-center']").click();
    if (!await page.locator("[data-testid='self-verification-blocked']").isDisabled()) {
      throw new Error("主要負責人仍可複核自己的重要物品");
    }
    await page.screenshot({ path: path.join(artifactDir, "hifi-verification-center.png"), fullPage: true });
    await page.locator("[data-testid='verify-item-poles']").click();
    await page.locator("[data-testid='verification-detail']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-verification-detail.png"), fullPage: true });
    await page.locator("[data-testid='verification-confirm']").click();
    await page.getByText("複核完成", { exact: true }).waitFor();
    await page.locator("[data-testid='back-verification-center']").click();
    await page.locator("[data-testid='verify-item-poles']").filter({ hasText: "已複核" }).waitFor();
  });

  await check("複核數量不符時退回負責人", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-team']").click();
    await page.locator("[data-testid='assignment-to-verification']").click();
    await page.locator("[data-testid='verify-item-lamp']").click();
    await page.locator("[data-testid='verification-problem']").click();
    await page.locator("[data-testid='verification-quantity-issue']").click();
    await page.getByText("數量不符，已退回負責人", { exact: true }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-verification-issue.png"), fullPage: true });
    await page.locator("[data-testid='back-verification-center']").click();
    await page.locator("[data-testid='verify-item-lamp']").filter({ hasText: "數量不符" }).waitFor();
  });

  await openFresh();

  await check("建立活動、審核建議與分享成功", async () => {
    await reachRecommendationScreen();
    await page.screenshot({ path: path.join(artifactDir, "hifi-create-suggestions.png"), fullPage: true });
    await page.locator("[data-testid='recommendations-next']").click();
    await page.locator("[data-testid='assign-next']").click();
    await page.locator("[data-testid='create-confirm']").click();
    await page.locator("[data-testid='invite-members']").click();
    await page.locator("[data-testid='share-success']").click();
    await page.locator("[data-testid='dashboard-to-loading']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-dashboard.png"), fullPage: true });
  });

  await check("裝載重要物品與離線等待同步", async () => {
    await page.locator("[data-testid='flow-loading']").click();
    await page.locator("[data-testid='start-loading']").click();
    await page.locator("[data-testid='toggle-offline']").click();
    await page.getByText("目前離線", { exact: true }).waitFor();
    await page.locator("[data-testid='load-tent']").click();
    await page.locator("[data-testid='load-lamp']").click();
    await page.locator("[data-testid='finish-loading']").click();
    await page.locator("[data-testid='to-departure']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-loading-done.png"), fullPage: true });
  });

  await check("出發前總檢查與三種領隊決策", async () => {
    await page.locator("[data-testid='to-departure']").click();
    await page.locator("[data-testid='start-departure-check']").click();
    for (const [item, decision] of [["tent", "override"], ["poles", "substitute"], ["water", "waive"]]) {
      await page.locator(`[data-testid='departure-item-${item}']`).click();
      await page.locator(`[data-testid='decision-${decision}']`).click();
    }
    await page.locator("[data-testid='departure-summary']").click();
    await page.locator("[data-testid='confirm-departure']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-departure-summary.png"), fullPage: true });
    await page.locator("[data-testid='confirm-departure']").click();
    await page.getByText("已完成出發確認").waitFor();
  });

  await check("Foundation Models 不可用時切換固定規則", async () => {
    await openFresh();
    await page.locator("[data-testid='toggle-ai']").click();
    await reachRecommendationScreen();
    await page.getByText("已切換標準建議").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-ai-fallback.png"), fullPage: true });
  });

  await check("通知未授權狀態可見", async () => {
    await page.locator("[data-testid='toggle-notifications']").click();
    await page.locator("[data-testid='flow-loading']").click();
    await page.getByText("通知尚未開啟").waitFor();
  });

  await check("CloudKit 分享失敗時保留個人模式", async () => {
    await openFresh();
    await page.locator("[data-testid='toggle-shareFailure']").click();
    await reachRecommendationScreen();
    await page.locator("[data-testid='recommendations-next']").click();
    await page.locator("[data-testid='assign-next']").click();
    await page.locator("[data-testid='create-confirm']").click();
    await page.locator("[data-testid='invite-members']").click();
    await page.getByText("目前無法建立邀請").waitFor();
    await page.locator("[data-testid='share-retry']").waitFor();
  });

  await check("旅後回顧只套用使用者確認的範本調整", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-posttrip']").click();
    await page.locator("[data-testid='start-posttrip']").click();
    await page.locator("[data-testid='review-forgotten-rope']").click();
    await page.locator("[data-testid='review-purchased-water']").click();
    await page.locator("[data-testid='posttrip-forgotten-next']").click();
    await page.locator("[data-testid='review-unused-table']").click();
    await page.locator("[data-testid='posttrip-unused-next']").click();
    await page.locator("[data-testid='quantity-water-insufficient']").click();
    await page.locator("[data-testid='quantity-chairs-right']").click();
    await page.locator("[data-testid='quantity-table-too-much']").click();
    await page.locator("[data-testid='posttrip-quantity-next']").click();
    await page.screenshot({ path: path.join(artifactDir, "hifi-posttrip-template-review.png"), fullPage: true });
    await page.locator("[data-testid='accept-proposal-rope']").click();
    await page.locator("[data-testid='accept-proposal-table']").click();
    if (await page.locator("[data-testid='accept-proposal-water']").innerText() !== "採納") {
      throw new Error("未確認的飲用水調整被錯誤採納");
    }
    await page.locator("[data-testid='template-scope-team']").click();
    await page.locator("[data-testid='save-posttrip']").click();
    await page.locator("[data-testid='posttrip-resolution']").filter({ hasText: "只有你採納的 2 項調整" }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-posttrip-done.png"), fullPage: true });
  });

  await check("歷史活動可查看回顧依據並建立活動副本", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-posttrip']").click();
    await page.locator("[data-testid='posttrip-history']").click();
    await page.locator("[data-testid='open-history-sunmoon']").click();
    await page.getByText("防水背包套", { exact: true }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-history-detail.png"), fullPage: true });
    await page.locator("[data-testid='reuse-history']").click();
    await page.locator("[data-testid='history-copy-resolution']").filter({ hasText: "先複製，再重新確認" }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-history-copied.png"), fullPage: true });
  });

  await check("Apple 帳號資料可編輯並恢復 App Store 購買", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-settings']").click();
    await page.locator("[data-testid='settings-account']").click();
    await page.locator("[data-testid='account-name']").fill("林小君");
    await page.locator("[data-testid='save-account-profile']").click();
    await page.getByText("林小君", { exact: true }).waitFor();
    await page.locator("[data-testid='settings-subscription']").click();
    await page.getByText("價格將由 App Store 顯示", { exact: true }).waitFor();
    await page.locator("[data-testid='restore-purchase']").click();
    await page.locator("[data-testid='mock-restore-purchase']").click();
    await page.locator("[data-testid='subscription-resolution']").filter({ hasText: "購買已恢復" }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-subscription-restored.png"), fullPage: true });
    await page.locator("[data-testid='back-subscription']").click();
    await page.getByText("帶齊・完整功能", { exact: true }).waitFor();
  });

  await check("隱私偏好、歷史刪除與資料匯出由使用者控制", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-settings']").click();
    await page.locator("[data-testid='settings-privacy']").click();
    await page.locator("[data-testid='privacy-history']").click();
    await page.locator("[data-testid='privacy-notification-names']").click();
    if (await page.locator("[data-testid='privacy-history']").getAttribute("aria-pressed") !== "false") {
      throw new Error("歷史個人化偏好沒有關閉");
    }
    if (await page.locator("[data-testid='privacy-notification-names']").getAttribute("aria-pressed") !== "true") {
      throw new Error("鎖定畫面名稱隱藏偏好沒有開啟");
    }
    await page.screenshot({ path: path.join(artifactDir, "hifi-privacy-controls.png"), fullPage: true });
    await page.locator("[data-testid='delete-history']").click();
    await page.locator("[data-testid='confirm-delete-history']").click();
    await page.locator("[data-testid='delete-history']").filter({ hasText: "已刪除" }).waitFor();
    await page.locator("[data-testid='export-data']").click();
    await page.locator("[data-testid='export-history']").click();
    await page.locator("[data-testid='create-export']").click();
    await page.locator("[data-testid='export-resolution']").waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-export-ready.png"), fullPage: true });
    await page.locator("[data-testid='share-export']").click();
    await page.locator("[data-testid='finish-share-export']").click();
  });

  await check("刪除帳號需要確認文字與 Apple 重新驗證", async () => {
    await openFresh();
    await page.locator("[data-testid='flow-settings']").click();
    await page.locator("[data-testid='settings-privacy']").click();
    await page.locator("[data-testid='delete-account']").click();
    if (!await page.locator("[data-testid='confirm-delete-account']").isDisabled()) {
      throw new Error("未輸入確認文字時仍可刪除帳號");
    }
    await page.locator("[data-testid='delete-account-phrase']").fill("刪除");
    if (!await page.locator("[data-testid='confirm-delete-account']").isDisabled()) {
      throw new Error("錯誤確認文字仍可刪除帳號");
    }
    await page.locator("[data-testid='delete-account-phrase']").fill("刪除帳號");
    await page.screenshot({ path: path.join(artifactDir, "hifi-delete-account-confirm.png"), fullPage: true });
    await page.locator("[data-testid='confirm-delete-account']").click();
    await page.locator("[data-testid='reauth-delete-account']").click();
    await page.locator("[data-testid='delete-account-resolution']").filter({ hasText: "帳號資料已移除" }).waitFor();
    await page.screenshot({ path: path.join(artifactDir, "hifi-delete-account-done.png"), fullPage: true });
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
await writeFile(path.join(artifactDir, "hifi-flow-verification.json"), JSON.stringify(report, null, 2), "utf8");
if (!report.passed) {
  process.stderr.write(`${JSON.stringify(report, null, 2)}\n`);
  process.exit(1);
}
process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
