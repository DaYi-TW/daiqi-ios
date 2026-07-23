import Foundation

extension PackingItem {
    var isPreparedForLoading: Bool {
        switch status {
        case .prepared, .loaded, .waitingForVerification, .verified, .waivedAtDeparture:
            true
        default:
            false
        }
    }

    var isLoaded: Bool {
        loadedAt != nil || [.loaded, .waitingForVerification, .verified].contains(status)
    }

    var isLoadingComplete: Bool {
        switch status {
        case .loaded, .waitingForVerification, .verified, .waivedAtDeparture:
            true
        default:
            false
        }
    }

    var isDepartureResolved: Bool {
        if status == .waivedAtDeparture { return true }
        if requiresPeerVerification { return status == .verified }
        return status == .loaded || status == .verified
    }

    var workflowLabel: String {
        switch status {
        case .suggested: "待審建議"
        case .accepted: "待準備"
        case .preparing: "準備中"
        case .prepared: "已備妥"
        case .loaded: "已裝載"
        case .waitingForVerification: "等待複核"
        case .verified: "複核完成"
        case .problem: problemNote.isEmpty ? "需要處理" : problemNote
        case .waivedAtDeparture: departureResolution?.title ?? "已有出發決定"
        }
    }
}

struct ActivityProgress: Equatable, Sendable {
    let total: Int
    let prepared: Int
    let loaded: Int
    let unresolvedImportant: Int
    let problems: Int
    let waitingForVerification: Int

    var preparedFraction: Double {
        total == 0 ? 0 : Double(prepared) / Double(total)
    }

    var loadedFraction: Double {
        total == 0 ? 0 : Double(loaded) / Double(total)
    }

    static func calculate(items: [PackingItem]) -> ActivityProgress {
        ActivityProgress(
            total: items.count,
            prepared: items.filter(\.isPreparedForLoading).count,
            loaded: items.filter(\.isLoadingComplete).count,
            unresolvedImportant: items.filter { $0.importance == .important && !$0.isDepartureResolved }.count,
            problems: items.filter { $0.status == .problem }.count,
            waitingForVerification: items.filter { $0.status == .waitingForVerification }.count
        )
    }
}
