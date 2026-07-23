# 「帶齊」發行前 QA 清單

## macOS 自動化

```bash
cd DaiQiApp
xcodegen generate
xcodebuild -project DaiQi.xcodeproj -scheme DaiQi \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' test
```

## 必測裝置

- iOS 18、不支援 Apple Intelligence：固定規則推薦必須完整可用。
- 支援 Apple Intelligence 的最新正式 iOS：繁體中文 guided generation 與失敗備援。
- 兩台使用不同 iCloud 帳號的 iPhone：建立邀請、接受、共同編輯、離線操作、恢復連線、停止分享。
- 通知允許／拒絕／時間敏感關閉三種狀態。

## 核心驗收

- 建立活動後可自行新增、編輯、刪除、排序清單，也可套範本或逐項採納建議。
- 重要物品需由非主要負責人複核；問題與退回會出現在領隊畫面。
- 未處理重要物品不能直接完成出發；三種領隊決策都留下事件。
- 完成後取消未來提醒；通知不得在隱私模式顯示物品名稱。
- WeatherKit／Foundation Models 不可用時不阻塞核心流程。
- StoreKit Sandbox 的購買、取消、Pending、恢復購買與權益到期皆正確。
- 匯出 JSON 可分享且內容可解析；刪除帳號需同一 Apple ID 重新驗證，離線時不得假裝刪除成功。

## 無障礙與品質

- Dynamic Type：Extra Extra Extra Large 與所有 Accessibility sizes。
- VoiceOver：活動進度、物品狀態、重要警示、勾選與按鈕順序。
- Reduce Motion、Increase Contrast、深色模式、粗體文字。
- 44×44 pt 點擊區、鍵盤避讓、空清單、長名稱、99 件數量、跨時區與日光節約時間。
- 飛航模式啟動／操作／退出、低電量、App 被終止後重新啟動。

## 發行阻擋條件

- 任一資料遺失、重複 CloudKit 事件、自我複核漏洞、提醒完成後仍持續、帳號刪除只刪 UI 不刪資料。
- Xcode build／test、Archive 或 App Store Connect 驗證失敗。
