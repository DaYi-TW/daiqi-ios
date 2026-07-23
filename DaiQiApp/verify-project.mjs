import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";

const root = path.dirname(fileURLToPath(import.meta.url));
const expectedFiles = [
  "project.yml",
  "Resources/Info.plist",
  "Resources/DaiQi.entitlements",
  "Resources/Assets.xcassets/Contents.json",
  "Resources/Assets.xcassets/AccentColor.colorset/Contents.json",
  "Resources/Assets.xcassets/LaunchBackground.colorset/Contents.json",
  "Resources/Assets.xcassets/AppIcon.appiconset/Contents.json",
  "Sources/App/DaiQiApp.swift",
  "Sources/App/AppState.swift",
  "Sources/App/AppDelegate.swift",
  "Sources/App/RootView.swift",
  "Sources/App/RootTabView.swift",
  "Sources/Domain/AppEnums.swift",
  "Sources/Domain/PackingWorkflow.swift",
  "Sources/Domain/BuiltInTemplates.swift",
  "Sources/Domain/ReviewWorkflow.swift",
  "Sources/Models/TripActivity.swift",
  "Sources/Models/PackingItem.swift",
  "Sources/Models/People.swift",
  "Sources/Models/OperationEvent.swift",
  "Sources/Models/PostTripModels.swift",
  "Sources/Models/UserPreferences.swift",
  "Sources/Models/CloudSyncModels.swift",
  "Sources/Persistence/AppModelContainer.swift",
  "Sources/Persistence/LocalActivityRepository.swift",
  "Sources/Persistence/PostTripRepository.swift",
  "Sources/Persistence/SwiftDataCloudStore.swift",
  "Sources/Persistence/SwiftDataPreferenceStore.swift",
  "Sources/Services/ServiceContracts.swift",
  "Sources/Services/ServiceContainer.swift",
  "Sources/Services/AppleCredentialStore.swift",
  "Sources/Services/LocalDataService.swift",
  "Sources/Services/StoreKitSubscriptionService.swift",
  "Sources/Services/WeatherKitContextService.swift",
  "Sources/Services/CloudKitActivitySyncService.swift",
  "Sources/Services/CloudKitActivitySharingService.swift",
  "Sources/Services/ReminderSchedule.swift",
  "Sources/Services/UserNotificationService.swift",
  "Sources/Design/AppTheme.swift",
  "Sources/Features/Activities/ActivityListView.swift",
  "Sources/Features/Activities/CreateActivityView.swift",
  "Sources/Features/Activities/ActivityDetailView.swift",
  "Sources/Features/Activities/PackingItemSummaryRow.swift",
  "Sources/Features/Activities/EditPackingItemView.swift",
  "Sources/Features/Activities/LoadingModeView.swift",
  "Sources/Features/Activities/DepartureCheckView.swift",
  "Sources/Features/Activities/ReminderSettingsView.swift",
  "Sources/Features/Activities/TemplatePickerView.swift",
  "Sources/Features/Activities/RecommendationReviewView.swift",
  "Sources/Features/Activities/MemberAssignmentView.swift",
  "Sources/Features/Activities/VerificationCenterView.swift",
  "Sources/Features/Activities/PostTripReviewView.swift",
  "Sources/Features/Activities/TemplateChangeReviewView.swift",
  "Sources/Features/Templates/TemplateListView.swift",
  "Sources/Features/Settings/SettingsRootView.swift",
  "Tests/LocalActivityRepositoryTests.swift",
  "Tests/ReminderScheduleTests.swift",
  "Tests/TemplateApplicationTests.swift",
  "Tests/MemberAssignmentTests.swift",
  "Tests/PostTripRepositoryTests.swift",
  "Tests/AppStateSessionTests.swift",
  "Tests/PreferenceStoreTests.swift",
  "../technical-prototypes/CloudKit/PrototypeLocalStore.swift",
  "../technical-prototypes/CloudKit/CloudSyncCoordinator.swift",
  "../technical-prototypes/CloudKit/ActivityCloudRepository.swift",
  "IMPLEMENTATION-STATUS.md",
  "QA-CHECKLIST.md",
  "README.md",
];

const failures = [];
const sources = new Map();
let checks = 0;

for (const relativePath of expectedFiles) {
  checks += 1;
  const absolutePath = path.join(root, relativePath);
  if (!fs.existsSync(absolutePath)) {
    failures.push(`缺少檔案：${relativePath}`);
    continue;
  }
  sources.set(relativePath, fs.readFileSync(absolutePath, "utf8"));
}

function requireTerms(relativePath, terms) {
  const source = sources.get(relativePath) ?? "";
  for (const term of terms) {
    checks += 1;
    if (!source.includes(term)) failures.push(`${relativePath} 缺少契約：${term}`);
  }
}

requireTerms("project.yml", [
  "platform: iOS",
  'iOS: "18.0"',
  'TARGETED_DEVICE_FAMILY: "1"',
  "technical-prototypes/FoundationModels",
  "technical-prototypes/CloudKit",
  "DaiQiTests",
  "PRODUCT_MODULE_NAME: DaiQi",
]);
requireTerms("Resources/Assets.xcassets/AppIcon.appiconset/Contents.json", [
  "AppIcon-1024.png",
  '"size" : "1024x1024"',
]);
checks += 1;
if (!fs.existsSync(path.join(root, "Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"))) {
  failures.push("缺少 1024×1024 App Icon PNG。");
}
requireTerms("Resources/Info.plist", [
  "CKSharingSupported",
  "UIInterfaceOrientationPortrait",
  "remote-notification",
  "DaiQiSubscriptionProductIDs",
  "DaiQiCloudContainerIdentifier",
]);
requireTerms("Resources/DaiQi.entitlements", [
  "com.apple.developer.applesignin",
  "com.apple.developer.icloud-container-identifiers",
  "aps-environment",
  "com.apple.developer.weatherkit",
]);
requireTerms("Sources/App/AppState.swift", [
  "ASAuthorizationAppleIDRequest",
  "ASAuthorizationAppleIDCredential",
  "restoreAppleSignIn",
  "restorePreferences",
  "syncNow",
  "pendingRoute",
]);
requireTerms("Sources/App/AppDelegate.swift", [
  "PrototypeSceneDelegate.self",
  "configurationForConnecting",
  "DAIQI_OPEN_CHECK",
  "DAIQI_SNOOZE_15",
  "setNotificationCategories",
]);
requireTerms("Sources/Persistence/AppModelContainer.swift", [
  "TripActivity.self",
  "OperationEvent.self",
  "TemplateChange.self",
  "UserPreferences.self",
  "CloudRecordCache.self",
  "CloudSyncStateCache.self",
]);
requireTerms("Sources/Persistence/LocalActivityRepository.swift", [
  "context.insert(activity)",
  "context.insert(operation(",
  "markPrepared",
  "markLoaded",
  "peerVerify",
  "resolveAtDeparture",
  "confirmDeparture",
  "updateItem",
  "deleteItem",
  "reorderItems",
  "applyTemplate",
  "acceptSuggestions",
  "addDraftMember",
  "addManagedProfile",
  "assign(_ item",
  "rejectVerification",
  "OperationEvent(",
]);
requireTerms("Sources/Services/ServiceContainer.swift", [
  "RecommendationRouter()",
  "StoreKitSubscriptionService()",
  "UserNotificationService()",
  "WeatherKitContextService()",
  "CloudKitActivitySyncService(",
  "CloudKitActivitySharingService(",
  "SwiftDataPreferenceStore(",
]);
requireTerms("Sources/Services/AppleCredentialStore.swift", [
  "kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly",
  "getCredentialState",
]);
requireTerms("Sources/Services/StoreKitSubscriptionService.swift", [
  "Product.products",
  "Transaction.currentEntitlements",
  "product.purchase()",
  "AppStore.sync()",
]);
requireTerms("Sources/Services/WeatherKitContextService.swift", [
  "MKLocalSearch",
  "WeatherService.shared.weather",
  "precipitationChance",
]);
requireTerms("Sources/Services/LocalDataService.swift", [
  "JSONSerialization.data",
  "deletePrivateCloudActivities",
  "deleteRecordZone",
  "removeAllPendingNotificationRequests",
]);
requireTerms("Sources/Persistence/SwiftDataCloudStore.swift", [
  "NSKeyedArchiver.archivedData",
  "CKSyncEngine.State.Serialization",
  "mergeDomainRecord",
  "CloudRecordCache",
  "mergeActivityMember",
  "mergeManagedProfile",
  "mergePackingTemplate",
  "mergeTemplateItem",
]);
requireTerms("Sources/Services/CloudKitActivitySyncService.swift", [
  "pendingSnapshots",
  "saveActivitySnapshot",
  "appendOperation",
  "flushPrivateChanges",
  "memberDrafts",
  "profileDrafts",
  "templateDrafts",
  "templateItemDrafts",
]);
requireTerms("../technical-prototypes/CloudKit/ActivityCloudRepository.swift", [
  "activityMemberRecord",
  "managedProfileRecord",
  "packingTemplateRecord",
  "templateItemRecord",
  "activeRecordIDs",
]);
requireTerms("../technical-prototypes/CloudKit/PrototypeLocalStore.swift", [
  "protocol CloudSyncLocalStoring",
  "persistenceError",
]);
requireTerms("Sources/Services/ReminderSchedule.swift", [
  "important-72h",
  "loading-6h",
  "leader-1h",
  "overdue-",
  "hidesItemNames",
]);
requireTerms("Sources/Services/UserNotificationService.swift", [
  "UNUserNotificationCenter",
  "UNCalendarNotificationTrigger",
  "removePendingNotificationRequests",
  "categoryIdentifier",
]);
requireTerms("Sources/Features/Activities/ActivityListView.swift", ["@Query", "CreateActivityView"]);
requireTerms("Sources/Features/Activities/ActivityDetailView.swift", [
  "PackingItemSummaryRow",
  "LoadingModeView",
  "DepartureCheckView",
  "ReminderSettingsView",
  "TemplatePickerView",
  "RecommendationReviewView",
  "MemberAssignmentView",
  "markPrepared",
  "EditPackingItemView",
  "deleteItem",
  "reorderItems",
]);
requireTerms("Sources/Features/Activities/MemberAssignmentView.swift", [
  "尚未送出邀請",
  "AssignmentTargetView",
  "VerificationCenterView",
  "addManagedProfile",
  "透過 iCloud 邀請成員",
  "CloudSharingControllerHost",
]);
requireTerms("Sources/Features/Activities/VerificationCenterView.swift", [
  "ownerID != currentMember.id",
  "peerVerify",
  "rejectVerification",
  "主要負責人不能複核自己的物品",
]);
requireTerms("Sources/Persistence/PostTripRepository.swift", [
  "saveReview",
  "finalizeTemplateChanges",
  "reviewSaved",
  "templateChangeAccepted",
  "seedTemplate",
]);
requireTerms("Sources/Features/Activities/PostTripReviewView.swift", [
  "忘記攜帶",
  "途中臨時購買",
  "完全未使用",
  "數量不足",
  "TemplateChangeReviewView",
]);
requireTerms("Sources/Features/Activities/TemplateChangeReviewView.swift", [
  "每項調整都由你決定",
  "acceptedIDs",
  "finalizeTemplateChanges",
]);
requireTerms("Sources/Domain/BuiltInTemplates.swift", [
  "露營基礎範本",
  "旅遊基礎範本",
  "急救包",
  "身分證件或護照",
  "init(suggestion: PackingSuggestion)",
]);
requireTerms("Sources/Features/Activities/TemplatePickerView.swift", [
  "applyTemplate",
  "selectedDrafts",
  "清單已有",
]);
requireTerms("Sources/Features/Activities/RecommendationReviewView.swift", [
  "weather.context(",
  "tripContext(weatherSummary:",
  "Apple Foundation Models",
  "標準規則建議",
  "acceptSuggestions",
]);
requireTerms("Sources/Features/Activities/LoadingModeView.swift", [
  "markLoaded",
  "reportProblem",
  "resolveProblemAsPrepared",
]);
requireTerms("Sources/Features/Activities/DepartureCheckView.swift", [
  "resolveAtDeparture",
  "delayDeparture",
  "confirmDeparture",
]);
requireTerms("Sources/Features/Settings/SettingsRootView.swift", [
  "恢復購買",
  "選擇方案",
  "purchase(productIdentifier",
  "使用歷史活動改善建議",
  "phrase == \"刪除帳號\"",
  "ShareLink(item: exportURL)",
  "credential.user == appState.appleUserIdentifier",
]);
requireTerms("Tests/LocalActivityRepositoryTests.swift", ["@Test", "preparedStateCreatesAppendOnlyEvent"]);
requireTerms("Tests/ReminderScheduleTests.swift", [
  "fullRiskScheduleUsesUniqueIdentifiersAndEscalatesAfterDeparture",
  "privateNotificationBodyDoesNotExposeItemNames",
]);
requireTerms("Tests/TemplateApplicationTests.swift", [
  "builtInCatalogCoversCampingAndTravelSafetyBasics",
  "applyingTemplateSkipsDuplicatesAndKeepsSourceAndReason",
  "acceptedSuggestionPreservesModelProvenance",
]);
requireTerms("Tests/MemberAssignmentTests.swift", [
  "leaderCanVerifyImportantItemAssignedToAnotherMember",
  "rejectedVerificationBecomesVisibleProblem",
  "removingMemberReopensTheirAssignmentsAndProfilesAreManagedLocally",
]);
requireTerms("Tests/PostTripRepositoryTests.swift", [
  "reviewCreatesPendingChangesWithoutAutomaticallyEditingTemplates",
  "acceptedChangesCreateReusableTemplateAndRejectedChangesStayOut",
]);
requireTerms("Tests/AppStateSessionTests.swift", [
  "authorizedCredentialRestoresSession",
  "revokedCredentialIsDeletedAndSignsOut",
]);
requireTerms("Tests/PreferenceStoreTests.swift", [
  "preferencesRoundTripThroughSwiftData",
  "SwiftDataPreferenceStore",
]);

let modelCount = 0;
for (const [relativePath, source] of sources) {
  checks += 2;
  if (relativePath.endsWith(".swift")) {
    modelCount += (source.match(/@Model\s/g) ?? []).length;
    const openings = (source.match(/\{/g) ?? []).length;
    const closings = (source.match(/\}/g) ?? []).length;
    if (openings !== closings) failures.push(`${relativePath} 的大括號數量不平衡。`);
  }
  if (source.includes("�")) failures.push(`${relativePath} 含有無法解碼字元。`);
}

checks += 1;
if (modelCount < 13) failures.push(`SwiftData 模型不足：預期至少 13，實際 ${modelCount}。`);

const allSwift = [...sources.entries()]
  .filter(([name]) => name.endsWith(".swift"))
  .map(([, source]) => source)
  .join("\n");
checks += 1;
if (/android|kotlin|react native/i.test(allSwift)) {
  failures.push("iPhone 專案不應包含 Android 或跨平台實作。 ");
}

const report = {
  checkedAt: new Date().toISOString(),
  files: sources.size,
  swiftDataModels: modelCount,
  checks,
  passed: failures.length === 0,
  failures,
  note: "這是 Windows 來源碼契約檢查，不等同 Xcode build、Simulator 或真機測試。",
};

console.log(JSON.stringify(report, null, 2));
process.exitCode = report.passed ? 0 : 1;
