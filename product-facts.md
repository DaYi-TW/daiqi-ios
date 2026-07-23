# 產品與技術事實基線

> 查核日期：2026-07-22  
> 用途：作為 UX、低保真原型與 Swift 技術原型的事實基線；不以模型記憶代替官方文件。

## Apple Foundation Models

- `SystemLanguageModel` 是 Apple Intelligence 的裝置端文字模型；呼叫前必須檢查 `availability`。
- 不可用原因包含裝置不符合資格、模型尚未就緒，以及其他系統狀態。因此智慧推薦一定要有非 AI 備援。
- `supportsLocale(_:)` 與 `supportedLanguages` 可在執行期間檢查語言支援；不支援的輸入可能拋出 `unsupportedLanguageOrLocale`。
- `@Generable` 與 `@Guide` 可把模型輸出限制成 Swift 型別，適合輸出「物品、數量、理由、重要性、是否需複核」等欄位。
- Generable schema 會占用 context window；原型應保持欄位精簡並限制建議項目數量。
- Apple 會隨作業系統更新模型；提示詞與輸出品質必須按模型版本回歸測試。
- 目前部分文件仍標示為 Beta／preliminary；首版技術原型避免使用 iOS 27 才新增的 Dynamic Profiles 或 Private Cloud Compute 必要能力。

技術決策：

- 智慧建議以 `SystemLanguageModel`、`LanguageModelSession` 和 Guided Generation 實作。
- 所有輸出先進入「待審建議」，不能直接建立正式任務、變更重要性或完成複核。
- 模型不可用時改用人工範本與固定條件規則。
- 首版技術原型以穩定 API 表面為主，iOS 27 Beta API 另行隔離。

官方來源：

- [SystemLanguageModel](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel)
- [Generable](https://developer.apple.com/documentation/foundationmodels/generable)
- [Generating Swift data structures with guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation)
- [Supporting languages and locales](https://developer.apple.com/documentation/foundationmodels/supporting-languages-and-locales-with-foundation-models)
- [Foundation Models updates](https://developer.apple.com/documentation/updates/foundationmodels)

## CloudKit

- CloudKit 是雲端傳輸與共享層，不應被當成本機資料庫；官方文件明確指出其離線快取能力有限。
- 分享資料必須位於自訂 record zone；default zone 不支援 CloudKit Sharing。
- `CKShare` 可分享一個 record hierarchy 或整個 record zone。
- 建立者的資料位於 private database；參與者接受邀請後，透過自己的 shared database 存取該分享。
- 接受 CloudKit share 需要有效的 iCloud 帳號；APP 還要設定 `CKSharingSupported`。
- `CKSyncEngine` 可以協助排程抓取與送出變更；private 和 shared database 應分別建立 sync engine。
- 若採最底層 `CKDatabase`／`CKOperation`，APP 必須自行處理 change token、衝突、帳號切換、通知與離線狀態，實作成本較高。

技術決策：

- 一個活動對應一個自訂 record zone 與一個 `CKShare`，活動內的物品、成員與操作事件都屬於該活動 hierarchy。
- 本機資料先寫入本地 store，再由同步層送往 CloudKit，確保離線勾選不遺失。
- private database 與 shared database 分開同步。
- 重要狀態採 append-only operation event，不只儲存最終布林值，避免離線衝突被靜默覆蓋。
- 首個 CloudKit spike 必須用兩台不同 iCloud 帳號的實機驗證邀請、接受、離線更新與衝突。

官方來源：

- [Deciding whether CloudKit is right for your app](https://developer.apple.com/documentation/cloudkit/deciding-whether-cloudkit-is-right-for-your-app)
- [Shared Records](https://developer.apple.com/documentation/cloudkit/shared-records)
- [Sharing CloudKit Data with Other iCloud Users](https://developer.apple.com/documentation/cloudkit/sharing-cloudkit-data-with-other-icloud-users)
- [CKShare](https://developer.apple.com/documentation/cloudkit/ckshare)
- [CKSyncEngine database](https://developer.apple.com/documentation/cloudkit/cksyncengine-4b4w9/database)

## 產品限制

- 首發只有 iPhone APP。
- 不製作 Android APP。
- 不製作可操作網頁版。
- 不提供免安裝訪客參與。
- 所有正式團體成員必須安裝 APP。
- 使用 Apple 登入負責 APP 帳號識別；CloudKit Sharing 另外依賴可用的 iCloud 帳號，兩者在 UX 與錯誤訊息中不能混為一談。

