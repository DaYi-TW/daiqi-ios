import Foundation

struct PackingItemDraft: Sendable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let category: String
    let quantity: Int
    let unit: String
    let importance: ItemImportance
    let requiresPeerVerification: Bool
    let storageLocation: String
    let reason: String
    let source: ItemSource

    init(
        id: UUID = UUID(),
        name: String,
        category: String,
        quantity: Int = 1,
        unit: String = "件",
        importance: ItemImportance = .normal,
        requiresPeerVerification: Bool = false,
        storageLocation: String = "",
        reason: String,
        source: ItemSource
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.quantity = max(quantity, 1)
        self.unit = unit
        self.importance = importance
        self.requiresPeerVerification = requiresPeerVerification
        self.storageLocation = storageLocation
        self.reason = reason
        self.source = source
    }
}

struct BuiltInTemplateDefinition: Identifiable, Sendable, Equatable {
    let id: String
    let name: String
    let kind: TripActivityKind
    let summary: String
    let items: [PackingItemDraft]
}

struct BatchInsertResult: Sendable, Equatable {
    let insertedCount: Int
    let duplicateCount: Int
}

enum BuiltInTemplateCatalog {
    static let all: [BuiltInTemplateDefinition] = [camping, travel]

    static let camping = BuiltInTemplateDefinition(
        id: "builtin.camping.basic",
        name: "露營基礎範本",
        kind: .camping,
        summary: "住宿、炊事、照明、雨具與安全共 20 項",
        items: [
            critical("帳篷本體", "帳篷與營地", unit: "頂"),
            critical("營柱與營釘", "帳篷與營地", unit: "組"),
            normal("地布", "帳篷與營地", unit: "張"),
            normal("營繩與營槌", "帳篷與營地", unit: "組"),
            normal("睡袋", "寢具", unit: "個"),
            normal("睡墊", "寢具", unit: "張"),
            normal("卡式爐或炊事爐", "炊事用品", unit: "台"),
            critical("燃料", "炊事用品", unit: "組"),
            normal("鍋具與餐具", "炊事用品", unit: "組"),
            critical("飲用水", "食材與飲水", quantity: 2, unit: "公升"),
            normal("食材與保冷箱", "食材與飲水", unit: "組"),
            critical("頭燈或手電筒", "照明與電力", unit: "支"),
            normal("行動電源", "照明與電力", unit: "顆"),
            normal("雨衣與防水布", "衣物與雨具", unit: "組"),
            normal("保暖衣物", "衣物與雨具", unit: "套"),
            critical("急救包", "急救與安全", unit: "組"),
            critical("個人常用藥", "急救與安全", unit: "份"),
            normal("盥洗與清潔用品", "清潔與垃圾處理", unit: "組"),
            normal("垃圾袋", "清潔與垃圾處理", quantity: 3, unit: "個"),
            critical("車鑰匙與備用鑰匙", "車輛與裝載", unit: "組")
        ]
    )

    static let travel = BuiltInTemplateDefinition(
        id: "builtin.travel.basic",
        name: "旅遊基礎範本",
        kind: .travel,
        summary: "證件、付款、衣物、健康與電子用品共 18 項",
        items: [
            critical("身分證件或護照", "證件與票券", unit: "組"),
            critical("交通票券與訂位資料", "證件與票券", unit: "組"),
            normal("旅遊保險資料", "證件與票券", unit: "份"),
            critical("現金與付款卡", "金錢與付款工具", unit: "組"),
            normal("上衣與下著", "衣物與鞋類", unit: "套"),
            normal("內衣褲與襪子", "衣物與鞋類", unit: "套"),
            normal("步行鞋", "衣物與鞋類", unit: "雙"),
            normal("盥洗用品", "盥洗用品", unit: "組"),
            critical("個人常用藥", "藥品與健康用品", unit: "份"),
            normal("口罩與乾洗手", "藥品與健康用品", unit: "組"),
            critical("手機", "電子設備", unit: "支"),
            normal("充電線與充電器", "電子設備", unit: "組"),
            normal("行動電源", "電子設備", unit: "顆"),
            normal("轉接插頭", "電子設備", unit: "個"),
            normal("網路 SIM／eSIM 資料", "電子設備", unit: "份"),
            normal("行李箱與行李鎖", "行李與交通用品", unit: "組"),
            normal("折疊傘或雨衣", "行李與交通用品", unit: "件"),
            normal("水壺", "行李與交通用品", unit: "個")
        ]
    )

    private static func normal(
        _ name: String,
        _ category: String,
        quantity: Int = 1,
        unit: String
    ) -> PackingItemDraft {
        PackingItemDraft(
            name: name,
            category: category,
            quantity: quantity,
            unit: unit,
            reason: "內建\(category)基礎範本",
            source: .template
        )
    }

    private static func critical(
        _ name: String,
        _ category: String,
        quantity: Int = 1,
        unit: String
    ) -> PackingItemDraft {
        PackingItemDraft(
            name: name,
            category: category,
            quantity: quantity,
            unit: unit,
            importance: .important,
            requiresPeerVerification: true,
            reason: "內建安全關鍵規則",
            source: .template
        )
    }
}

extension PackingItemDraft {
    init(suggestion: PackingSuggestion) {
        self.init(
            name: suggestion.name,
            category: suggestion.category,
            quantity: suggestion.quantity,
            unit: suggestion.unit,
            importance: suggestion.importance == .important ? .important : .normal,
            requiresPeerVerification: suggestion.requiresPeerVerification,
            reason: suggestion.reason,
            source: suggestion.source == .appleFoundationModel
                ? .appleFoundationModel
                : .curatedFallback
        )
    }
}
