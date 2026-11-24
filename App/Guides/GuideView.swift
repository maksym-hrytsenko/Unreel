import SwiftUI

/// Step-by-step help screens. Texts live in `Localizable.strings` under `guide.<id>.*`.
enum Guide: String, CaseIterable, Identifiable, Hashable {
    case nativeApps
    case chrome
    case links
    case redirect
    case screenTime
    case safariExtension
    case limitations

    var id: String { rawValue }

    var title: String { L("guide.\(rawValue).title") }
    var intro: String { L("guide.\(rawValue).intro") }

    var symbolName: String {
        switch self {
        case .nativeApps: "apps.iphone"
        case .chrome: "globe"
        case .links: "link"
        case .redirect: "arrow.triangle.branch"
        case .screenTime: "hourglass"
        case .safariExtension: "safari"
        case .limitations: "info.circle"
        }
    }

    struct GuideSection: Identifiable {
        let id: String
        let title: String?
        let steps: [String]
        var isNumbered = true
    }

    var sections: [GuideSection] {
        switch self {
        case .nativeApps:
            [
                GuideSection(id: "facebook", title: "Facebook", steps: steps("facebook", count: 3)),
                GuideSection(id: "youtube", title: "YouTube", steps: steps("youtube", count: 3)),
                GuideSection(id: "instagram", title: "Instagram", steps: steps("instagram", count: 3)),
            ]
        case .chrome:
            [GuideSection(id: "main", title: nil, steps: steps(count: 4))]
        case .links:
            [
                GuideSection(id: "where", title: L("guide.links.where.title"), steps: steps("where", count: 5), isNumbered: false),
                GuideSection(id: "blocker", title: L("guide.links.blocker.title"), steps: steps("blocker", count: 3)),
                GuideSection(id: "share", title: L("guide.links.share.title"), steps: steps("share", count: 3)),
                GuideSection(id: "screenTime", title: L("guide.links.screenTime.title"), steps: steps("screenTime", count: 3)),
            ]
        case .redirect:
            [GuideSection(id: "main", title: nil, steps: steps(count: 5))]
        case .screenTime:
            [GuideSection(id: "main", title: nil, steps: steps(count: 4))]
        case .safariExtension:
            [GuideSection(id: "main", title: nil, steps: steps(count: 4))]
        case .limitations:
            [GuideSection(id: "main", title: nil, steps: steps(count: 6), isNumbered: false)]
        }
    }

    /// Keys `guide.<id>[.<group>].step<N>`.
    private func steps(_ group: String? = nil, count: Int) -> [String] {
        let prefix = ["guide", rawValue, group].compactMap { $0 }.joined(separator: ".")
        return (1...count).map { L("\(prefix).step\($0)") }
    }

    var action: (title: String, url: URL)? {
        switch self {
        case .safariExtension, .screenTime, .links:
            (L("guide.action.settings"), URL(string: UIApplication.openSettingsURLString)!)
        case .redirect:
            (L("guide.action.shortcuts"), URL(string: "shortcuts://")!)
        case .nativeApps, .chrome, .limitations:
            nil
        }
    }
}

struct GuideView: View {
    let guide: Guide
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: guide.symbolName)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Theme.brandGradient)
                    Text(guide.title)
                        .font(.title2.weight(.bold))
                    Text(guide.intro)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            ForEach(guide.sections) { section in
                Section {
                    ForEach(Array(section.steps.enumerated()), id: \.offset) { index, step in
                        if section.isNumbered {
                            StepRow(number: index + 1, text: step)
                                .padding(.vertical, 4)
                        } else {
                            MarkdownText(step)
                                .padding(.vertical, 4)
                        }
                    }
                } header: {
                    if let title = section.title { Text(verbatim: title) }
                }
            }

            if let action = guide.action {
                Section {
                    Button(action.title) { openURL(action.url) }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}
