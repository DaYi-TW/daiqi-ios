#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
struct PackingKnowledgeTool: Tool {
    let name = "lookupPackingKnowledge"
    let description = "Looks up curated packing knowledge for camping and travel categories."

    @Generable
    struct Arguments {
        @Guide(description: "The packing category to look up")
        var category: String
    }

    private let curatedKnowledge: [String: [String]] = [
        "帳篷": ["帳篷本體與營柱應分開確認", "降雨時檢查外帳、防水布與營繩"],
        "安全": ["急救箱與必要處方藥應設為重要物品", "重要物品裝載後由另一位成員複核"],
        "證件": ["護照與必要票券應設為重要物品", "證件建議指定單一主要負責人"],
        "寵物": ["依天數準備飼料與飲水", "確認牽繩、名牌與必要藥品"],
        "車輛": ["出發前確認車鑰匙與充電／加油狀態", "大型裝備要標記後車廂放置位置"]
    ]

    func call(arguments: Arguments) async throws -> [String] {
        curatedKnowledge[arguments.category] ?? ["此分類沒有額外規則；只提出一般建議，不宣稱安全保證。"]
    }
}
#endif

