# 「帶齊」SwiftUI iPhone 專案

這是「帶齊」的原生 iPhone App 原始碼。它以 SwiftUI、SwiftData 與 Apple 原生服務完成建立活動、清單、分工、裝載、複核、總檢查、旅後回顧、訂閱與隱私資料閉環；不包含 Android 或可操作網頁版。

## 目前可用範圍

- iPhone-only SwiftUI 專案設定
- SwiftData 本機資料模型與活動 repository
- 活動列表、建立／刪除活動、活動詳情與進度摘要
- 物品新增、編輯、刪除、拖曳排序、備妥與取消備妥
- 裝載模式、問題回報、撤回裝載與重要物品複核佇列
- 出發前總檢查、延後出發、重新分派、替代／不攜帶／仍要出發決定
- UserNotifications 權限、72／24／6／2／1 小時、30 分鐘、出發時與有限逾時升級排程
- 露營 20 項與旅遊 18 項內建範本，可逐項選擇、略過重複並保留來源
- Foundation Models 待審建議；不可用時自動使用標準規則，未勾選不會加入
- WeatherKit 出發日情境、MapKit 目的地解析
- 成員、代管對象、物品指派、禁止自我複核、CloudKit 私人邀請
- SwiftData-backed CKSyncEngine state／record cache、private/shared database 同步
- StoreKit 2 產品、權益、購買與恢復購買
- Keychain 登入保存、偏好保存、JSON 匯出、歷史／帳號資料刪除
- 旅後回顧、逐項範本調整與歷史活動
- 1024×1024 森野紙感 App Icon
- 單元測試與 Windows 靜態契約檢查

## 在 macOS 產生 Xcode 專案

本專案使用 `project.yml` 保存可 review 的專案設定。請在安裝 XcodeGen 的 macOS 執行：

```bash
cd DaiQiApp
xcodegen generate
open DaiQi.xcodeproj
```

產生前必須先修改：

1. `project.yml` 的 `PRODUCT_BUNDLE_IDENTIFIER`。
2. `Resources/DaiQi.entitlements` 內的 iCloud container。
3. Xcode 的 Development Team 與 Signing。
4. `Resources/Info.plist` 的 CloudKit container 與 StoreKit Product ID。

目前把最低版本暫設為 iOS 18；Foundation Models 以 iOS 26 availability 隔離。最低支援版本仍是 Beta 前產品決策，只需修改 `project.yml` 的 `deploymentTarget.iOS`。

## Apple Capabilities

在真實 Developer Team 下確認以下能力：

- Sign in with Apple
- iCloud／CloudKit
- Push Notifications
- Background Modes／Remote notifications
- WeatherKit
- In-App Purchase

App Icon 已放入 Asset Catalog；送審前仍應以實機主畫面、深色桌布與小尺寸進行品牌確認。

## 驗證

Windows 可先執行：

```powershell
node DaiQiApp/verify-project.mjs
node technical-prototypes/verify-prototypes.mjs
```

這些是來源碼與專案契約檢查，不等同 Xcode build。正式編譯、StoreKit、CloudKit、Foundation Models、通知送達與真機測試仍需 macOS、對應 Xcode SDK、Developer Team 與實體 iPhone。

出發後無限期、跨裝置的持續提醒不能只靠有限數量的本機通知，仍需另行部署 APNs 後端與營運規則。目前本機版採出發後 15、30、60、120 分鐘升級、15 分鐘稍後提醒，並在完成總檢查時取消。

完整交付與真機矩陣見 `IMPLEMENTATION-STATUS.md` 與 `QA-CHECKLIST.md`。
