import SwiftUI

extension Color {
    static let daiQiPaper = Color(red: 247 / 255, green: 245 / 255, blue: 239 / 255)
    static let daiQiSurface = Color(red: 1, green: 253 / 255, blue: 248 / 255)
    static let daiQiInk = Color(red: 30 / 255, green: 40 / 255, blue: 34 / 255)
    static let daiQiGreen = Color(red: 49 / 255, green: 92 / 255, blue: 69 / 255)
    static let daiQiDeepGreen = Color(red: 23 / 255, green: 59 / 255, blue: 43 / 255)
    static let daiQiAmber = Color(red: 166 / 255, green: 106 / 255, blue: 36 / 255)
    static let daiQiRisk = Color(red: 155 / 255, green: 58 / 255, blue: 50 / 255)
}

struct DaiQiSectionTitle: View {
    let title: String
    let detail: String?

    init(_ title: String, detail: String? = nil) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.title3, design: .serif, weight: .bold))
                .foregroundStyle(Color.daiQiInk)
            Spacer()
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

