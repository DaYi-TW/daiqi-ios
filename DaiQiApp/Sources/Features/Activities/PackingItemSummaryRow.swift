import SwiftUI

struct PackingItemSummaryRow: View {
    let item: PackingItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: statusIcon)
                .font(.title3)
                .foregroundStyle(statusColor)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.body.weight(.semibold))
                    if item.importance == .important {
                        Text("重要")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Color.daiQiRisk)
                    }
                }
                Text("\(item.quantity) \(item.unit)・\(item.category)・\(item.workflowLabel)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !item.storageLocation.isEmpty {
                    Label(item.storageLocation, systemImage: "shippingbox")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.name)，\(item.workflowLabel)")
    }

    private var statusIcon: String {
        switch item.status {
        case .prepared: "checkmark.square.fill"
        case .loaded: "shippingbox.fill"
        case .waitingForVerification: "person.badge.clock.fill"
        case .verified: "checkmark.shield.fill"
        case .problem: "exclamationmark.triangle.fill"
        case .waivedAtDeparture: "checkmark.seal.fill"
        default: "square"
        }
    }

    private var statusColor: Color {
        switch item.status {
        case .problem: .daiQiRisk
        case .waitingForVerification: .daiQiAmber
        case .prepared, .loaded, .verified, .waivedAtDeparture: .daiQiGreen
        default: .secondary
        }
    }
}
