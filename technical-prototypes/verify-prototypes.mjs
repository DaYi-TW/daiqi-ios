import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";

const root = path.dirname(fileURLToPath(import.meta.url));
const expectedFiles = [
  "FoundationModels/RecommendationDomain.swift",
  "FoundationModels/GeneratedPackingPlan.swift",
  "FoundationModels/PackingKnowledgeTool.swift",
  "FoundationModels/RuleBasedRecommendationService.swift",
  "FoundationModels/AppleFoundationRecommendationService.swift",
  "FoundationModels/RecommendationRouter.swift",
  "CloudKit/CloudKitSchema.swift",
  "CloudKit/PrototypeLocalStore.swift",
  "CloudKit/CloudSyncCoordinator.swift",
  "CloudKit/ActivityCloudRepository.swift",
  "CloudKit/ActivityShareCoordinator.swift",
  "CloudKit/ShareAcceptanceDelegate.swift",
];

const failures = [];
const sources = new Map();
let checkCount = 0;

for (const relativePath of expectedFiles) {
  checkCount += 1;
  const absolutePath = path.join(root, relativePath);
  if (!fs.existsSync(absolutePath)) {
    failures.push(`缺少檔案：${relativePath}`);
    continue;
  }
  sources.set(relativePath, fs.readFileSync(absolutePath, "utf8"));
}

function requireText(relativePath, terms) {
  const source = sources.get(relativePath) ?? "";
  for (const term of terms) {
    checkCount += 1;
    if (!source.includes(term)) {
      failures.push(`${relativePath} 缺少契約：${term}`);
    }
  }
}

requireText("FoundationModels/GeneratedPackingPlan.swift", ["@Generable", ".maximumCount(12)"]);
requireText("FoundationModels/PackingKnowledgeTool.swift", ["struct PackingKnowledgeTool: Tool", "func call(arguments:"]);
requireText("FoundationModels/AppleFoundationRecommendationService.swift", [
  "SystemLanguageModel.default",
  "model.availability",
  "model.supportsLocale(locale)",
  "LanguageModelSession(",
  "generating: GeneratedPackingPlan.self",
  "fallbackResult",
]);
requireText("FoundationModels/RecommendationRouter.swift", ["RuleBasedRecommendationService", "#if canImport(FoundationModels)"]);

requireText("CloudKit/CloudKitSchema.swift", ["Activity", "PackingItem", "OperationEvent", "record.parent"]);
requireText("CloudKit/CloudSyncCoordinator.swift", [
  "CKSyncEngineDelegate",
  "stateSerialization",
  ".saveRecord",
  ".deleteRecord",
  "nextRecordZoneChangeBatch",
  ".fetchedRecordZoneChanges",
  ".sentRecordZoneChanges",
]);
requireText("CloudKit/ActivityCloudRepository.swift", [
  "container.privateCloudDatabase",
  "container.sharedCloudDatabase",
  "CKRecordZone(zoneName:",
  "appendOperation",
]);
requireText("CloudKit/ActivityShareCoordinator.swift", ["CKShare(rootRecord:", "UICloudSharingController", ".allowPrivate"]);
requireText("CloudKit/ShareAcceptanceDelegate.swift", [
  "CKAcceptSharesOperation",
  "perShareResultBlock",
  "acceptSharesResultBlock",
  "cloudKitShareMetadata",
  "userDidAcceptCloudKitShareWith",
]);

const allSource = [...sources.values()].join("\n");
checkCount += 1;
if (/android|kotlin|react native/i.test(allSource)) {
  failures.push("Swift 原型不應包含 Android／跨平台實作。");
}

for (const [relativePath, source] of sources) {
  checkCount += 2;
  const openingBraces = (source.match(/\{/g) ?? []).length;
  const closingBraces = (source.match(/\}/g) ?? []).length;
  if (openingBraces !== closingBraces) {
    failures.push(`${relativePath} 的大括號數量不平衡。`);
  }
  if (source.includes("�")) {
    failures.push(`${relativePath} 含有無法解碼的字元。`);
  }
}

const report = {
  checkedAt: new Date().toISOString(),
  swiftFiles: sources.size,
  checks: checkCount,
  passed: failures.length === 0,
  failures,
  note: "這是來源碼契約檢查，不等同 Xcode 編譯或實機整合測試。",
};

console.log(JSON.stringify(report, null, 2));
process.exitCode = report.passed ? 0 : 1;
