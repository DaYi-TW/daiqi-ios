#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable(description: "A short list of packing suggestions for one trip")
struct GeneratedPackingPlan {
    @Guide(description: "Packing suggestions that are relevant to the provided trip", .maximumCount(12))
    var items: [GeneratedPackingItem]
}

@available(iOS 26.0, *)
@Generable(description: "One packing suggestion")
struct GeneratedPackingItem {
    @Guide(description: "A concise item name in Traditional Chinese")
    var name: String

    @Guide(description: "A concise category in Traditional Chinese")
    var category: String

    @Guide(description: "A positive quantity", .range(1...50))
    var quantity: Int

    @Guide(description: "A short unit in Traditional Chinese")
    var unit: String

    @Guide(description: "One short factual reason in Traditional Chinese")
    var reason: String

    var importance: GeneratedImportance
    var requiresPeerVerification: Bool
}

@available(iOS 26.0, *)
@Generable
enum GeneratedImportance {
    case normal
    case important
}
#endif

