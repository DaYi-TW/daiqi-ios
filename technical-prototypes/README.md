# 「帶齊」Foundation Models／CloudKit 技術原型

> 建立日期：2026-07-22  
> 狀態：已納入 `DaiQiApp` target 作為 Apple API 共用模組；尚未在本 Windows 工作區編譯

## 1. 原型目的

這組程式碼驗證兩個高風險技術方向：

1. 使用 Apple Foundation Models 產生繁體中文、結構化且可審核的攜帶物品建議。
2. 使用 CloudKit Sharing 與 CKSyncEngine，讓一個活動能在不同 iCloud 使用者之間共享，並支援離線事件佇列。

此目錄保存可獨立驗證的 Apple API 邊界；正式 App 另在 `DaiQiApp/Sources` 注入 SwiftData Cloud store、同步服務與 SwiftUI 畫面。`PrototypeLocalStore` 只供 isolated spike 使用，App 執行時不使用記憶體 store。

## 2. 目錄

```text
technical-prototypes/
├── FoundationModels/
│   ├── RecommendationDomain.swift
│   ├── GeneratedPackingPlan.swift
│   ├── PackingKnowledgeTool.swift
│   ├── RuleBasedRecommendationService.swift
│   ├── AppleFoundationRecommendationService.swift
│   └── RecommendationRouter.swift
└── CloudKit/
    ├── CloudKitSchema.swift
    ├── PrototypeLocalStore.swift
    ├── ActivityCloudRepository.swift
    ├── ActivityShareCoordinator.swift
    ├── CloudSyncCoordinator.swift
    └── ShareAcceptanceDelegate.swift
```

## 3. 建議架構

```mermaid
flowchart TD
    UI[SwiftUI 待審建議] --> Router[Recommendation Router]
    Router -->|模型可用＋語言支援| FM[Apple Foundation Models]
    Router -->|不可用或失敗| Rules[固定規則＋人工範本]
    FM --> Review[待審建議]
    Rules --> Review
    Review --> Local[本機資料與 Operation Events]
    Local --> Private[Private CKSyncEngine]
    Local --> Shared[Shared CKSyncEngine]
    Private --> CK[CloudKit Activity Hierarchy]
    Shared --> CK
```

## 4. Xcode Spike 設定

建立一個 iOS App Target，加入上述 Swift 檔案後設定：

1. Signing & Capabilities
   - iCloud／CloudKit
   - Push Notifications
   - Background Modes／Remote notifications
   - Sign in with Apple

2. Info.plist
   - `CKSharingSupported` = `YES`

3. CloudKit
   - 建立專用 iCloud container。
   - Development schema 先包含 `Activity`、`PackingItem` 與 `OperationEvent`。
   - 每個活動使用自己的 custom record zone。

4. Foundation Models
   - 在支援 Apple Intelligence 的實機測試。
   - 分別測試可用、未開啟、裝置不支援、模型未準備與繁體中文 locale。
   - 不要讓整個 APP 的 deployment target 或啟動流程依賴模型可用。

### 三條 UX Flow 對應的程式入口

| UX Flow | 技術原型入口 | 關鍵行為 |
|---|---|---|
| 建立活動 | `RecommendationRouter.recommendations`、`ActivityCloudRepository.createActivity` | 先顯示待審建議，確認後建立 activity hierarchy |
| 裝載模式 | `ActivityCloudRepository.appendOperation` | 操作先進本機 append-only event，再由對應 database 的 sync engine 上傳 |
| 出發前總檢查 | `ActivityCloudRepository.appendOperation` | 複核或領隊略過都留下有時間與操作者的事件，不直接覆蓋單一布林值 |

分享由 `ActivityShareCoordinator.makeSharingController` 建立私密、可共同編輯的 `CKShare`；受邀者則由 `PrototypeSceneDelegate` 接收 metadata，再交給 `ShareAcceptanceCoordinator`。活動 hierarchy 已涵蓋物品、成員、代管對象、操作事件與使用者明確選為同行範圍的範本；個人範本不會放入同行者可讀的 share。

## 5. Foundation Models 驗證情境

輸入範例：

- 三天兩夜山區露營
- 4 位成人、1 隻狗、1 輛車
- 自駕
- 可能降雨、夜間 8°C
- 活動包含炊事與溪邊散步
- 曾經忘帶營繩，曾經帶太多折疊桌

驗證：

- 是否輸出繁體中文。
- 是否能保持 `@Generable` 結構。
- 是否把建議控制在 12 項以內。
- 是否提供簡短理由，而不是保證安全。
- 是否能透過工具查詢人工知識庫。
- 模型失敗時是否立即使用規則備援。
- 安全關鍵物品是否由固定規則兜底。

## 6. CloudKit 驗證情境

至少準備兩台實機與兩個不同 iCloud 帳號：

1. A 建立活動並產生 `CKShare`。
2. B 點分享連結、啟動 APP 並接受分享。
3. A 建立物品，B 應在 shared database 看到。
4. B 離線標記「已裝載」，恢復網路後 A 收到操作事件。
5. A、B 同時修改同一重要物品，確認不會靜默覆蓋複核紀錄。
6. B 登出 iCloud，確認本機資料與 UI 如何處理。
7. A 停止分享，確認 B 的 shared database 與本機快取行為。

## 7. 重要技術決策

- `Sign in with Apple` 與 `iCloud account` 是兩件事，錯誤訊息不能混用。
- CloudKit 不取代本機資料庫；本機先保存，再同步到 private／shared database。
- 每個活動一個 custom record zone，分享整個 zone 或活動 root hierarchy。
- 狀態更新使用 append-only `OperationEvent`，避免只同步一個容易互相覆蓋的布林值。
- `CKSyncEngine` 的 private 與 shared database 各自一個 instance。
- 模型輸出永遠先進待審區；正式清單、重要性、通知與複核仍由確定性邏輯控制。

## 8. 本工作區限制

目前工作區是 Windows，沒有 Apple SDK、iOS Simulator、Xcode signing、iCloud container 或 Foundation Models runtime，因此這裡只能完成：

- Swift 原型來源碼
- API 使用方式與資料邊界
- HTML UX 行為模擬
- 靜態與瀏覽器互動驗證

必須在 macOS、最新版 Xcode 與真實 iPhone 上完成編譯和整合測試。Foundation Models 文件仍包含 Beta／preliminary API，移入 Xcode 時應以當時 SDK 的 compiler diagnostics 為準。

可先在本工作區執行靜態契約檢查：

```powershell
node technical-prototypes/verify-prototypes.mjs
```

## 9. 官方參考

- [Foundation Models](https://developer.apple.com/documentation/foundationmodels/)
- [Generating Swift data structures with guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation)
- [Expanding generation with tool calling](https://developer.apple.com/documentation/foundationmodels/expanding-generation-with-tool-calling)
- [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5)
- [Shared Records](https://developer.apple.com/documentation/cloudkit/shared-records)
- [Sharing CloudKit Data with Other iCloud Users](https://developer.apple.com/documentation/cloudkit/sharing-cloudkit-data-with-other-icloud-users)
