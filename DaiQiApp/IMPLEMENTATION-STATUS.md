# 「帶齊」原生實作狀態

> 更新日期：2026-07-22  
> `已實作` 代表已有可編譯的 Swift 原始碼與靜態契約；Apple 服務仍須在 macOS、已簽署 Xcode 專案與實體 iPhone 驗證。

## 已完成的原始碼範圍

| 模組 | 狀態 | 內容 |
|---|---|---|
| 專案與品牌 | 已實作 | XcodeGen、Swift 6、iOS 18、iPhone-only、森野紙感 1024px App Icon |
| 帳號 | 已實作 | Sign in with Apple、Keychain 保存、啟動還原、撤銷狀態處理、刪除前重新驗證 |
| SwiftData | 已實作 | 13 個模型，涵蓋活動、物品、人員、事件、回顧、範本、偏好與 CloudKit 快取 |
| 建立與清單 | 已實作 | 活動建立／歷史、內建與自訂範本、智慧待審建議、物品新增／修改／刪除／排序 |
| 分工與代管 | 已實作 | 本機分工名稱、負責人、兒童／寵物／車輛代管、CloudKit 私人分享入口 |
| 裝載與複核 | 已實作 | 備妥、裝載、位置、問題、撤回、禁止自我複核、退回與重新分派 |
| 出發總檢查 | 已實作 | 重要物品阻擋、替代／不帶／仍出發、延後、完成後取消提醒 |
| 通知 | 已實作 | 分級本機排程、時間敏感層級、鎖屏隱私、快速開啟、15 分鐘稍後提醒、深層導頁 |
| 智慧推薦 | 已實作 | Apple Foundation Models guided generation、繁中待審、固定規則備援、WeatherKit 情境 |
| 旅後閉環 | 已實作 | 忘帶／臨時購買／未使用／數量回顧、逐項範本變更審核、歷史活動 |
| CloudKit | 已實作原始碼 | 專屬 custom zone、CKShare、private/shared CKSyncEngine、SwiftData system-field／state 保存、活動與事件上下載 |
| StoreKit 2 | 已實作原始碼 | 產品載入、交易驗證、訂閱權益、購買、取消、待處理與恢復購買 |
| 隱私資料 | 已實作 | JSON 匯出／ShareLink、歷史與學習刪除、私人 CloudKit zone 與本機帳號資料刪除 |
| 自動驗證 | 已實作 | Swift Testing 測試來源、360+ 項專案契約、72 項技術原型契約、完整 HTML Flow 回歸 |

## 無法在這台 Windows 電腦代替完成的發行工作

這些不是缺少 App 原始碼，而是需要 Apple 的簽署環境、帳號或真機：

1. 在 macOS 安裝對應 Xcode 與 XcodeGen，產生 `.xcodeproj`，執行 build／test。
2. 把 `com.example.DaiQi`、`iCloud.com.example.DaiQi` 與 Development Team 換成正式值。
3. 在 App Store Connect 建立月／年訂閱，將正式 Product ID 寫回 `Info.plist`，建立 StoreKit 測試設定。
4. 啟用 Sign in with Apple、CloudKit、WeatherKit、Push Notifications、Remote notifications capabilities。
5. 在 CloudKit Development 建立／驗證 schema，再部署到 Production。
6. 用兩個不同 iCloud 帳號的實體 iPhone 驗證邀請接受、停止分享、離線更新、帳號切換與衝突。
7. 在支援 Apple Intelligence 的實體 iPhone 驗證繁中推薦、模型不可用與規則備援。
8. 完成 VoiceOver、Dynamic Type、通知送達、StoreKit Sandbox、低網路與離線真機測試。

## 持續提醒的系統邊界

- App 已安排出發前分級提醒，以及出發後 15／30／60／120 分鐘有限升級；通知可再延後 15 分鐘。
- iOS 對 pending local notifications 有系統限制，App 也不能保證被終止後「無限一直跳」。
- 若產品要求跨裝置、長時間持續升級，仍須另外部署 APNs 後端，依 CloudKit 最新狀態決定推送；沒有後端網址、憑證與營運規則時不能假裝已部署。

## 完成判定

- Windows 靜態驗證通過只代表檔案、契約、編碼與原型互動一致。
- 發行完成必須再通過 `xcodebuild test`、Archive、App Store Connect 驗證與上述真機矩陣。
