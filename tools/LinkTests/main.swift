// Link classification tests: `ShortFormLink` and the content blocker rules against tools/fixtures/links.json,
// plus a real WebKit compile of the generated rule list. The JS side is checked by tools/test_filters.swift.
// Usage: ./tools/run_link_tests.sh

import Foundation
import WebKit

var failures = 0
func expect(_ condition: Bool, _ name: String) {
    if !condition { print("✗ \(name)") }
    if !condition { failures += 1 }
}

struct LinkCase: Decodable {
    let url: String
    let platform: String?
    let blocked: Bool
    let alternative: String?
}

let fixtures = URL(fileURLWithPath: CommandLine.arguments[1])
let cases = try! JSONDecoder().decode([LinkCase].self, from: Data(contentsOf: fixtures))

func ruleRegexes(_ rules: [[String: Any]]) -> [NSRegularExpression] {
    rules.compactMap { rule in
        let filter = (rule["trigger"] as? [String: Any])?["url-filter"] as? String
        return filter.flatMap { try? NSRegularExpression(pattern: $0, options: .caseInsensitive) }
    }
}

func matchesAny(_ regexes: [NSRegularExpression], _ url: String) -> Bool {
    regexes.contains { $0.firstMatch(in: url, range: NSRange(url.startIndex..., in: url)) != nil }
}

let defaultRules = ShortFormLink.contentBlockerRules(for: FilterSettings())
let defaultRegexes = ruleRegexes(defaultRules)
expect(defaultRegexes.count == defaultRules.count, "every content blocker rule is a valid regular expression")

for test in cases {
    let url = URL(string: test.url)!
    expect(ShortFormLink.platform(forHost: url.host)?.rawValue == test.platform, "platform of \(test.url)")
    expect((ShortFormLink.platform(of: url) != nil) == test.blocked, "\(test.blocked ? "blocks" : "keeps") \(test.url)")
    expect(matchesAny(defaultRegexes, test.url) == test.blocked, "content blocker \(test.blocked ? "blocks" : "keeps") \(test.url)")
}

do {
    var off = FilterSettings()
    off.protectionEnabled = false
    let regexes = ruleRegexes(ShortFormLink.contentBlockerRules(for: off))
    expect(regexes.count == 1 && !cases.contains { matchesAny(regexes, $0.url) }, "protection off: content blocker blocks nothing")

    var noInstagram = FilterSettings()
    noInstagram.instagram.blockPages = false
    let partial = ruleRegexes(ShortFormLink.contentBlockerRules(for: noInstagram))
    expect(!matchesAny(partial, "https://www.instagram.com/reel/C1a2B3c4D5e/") && matchesAny(partial, "https://m.youtube.com/shorts/dQw4w9WgXcQ"),
           "blockPages off for one platform removes only its rules")
}

// WebKit's content rule syntax is narrower than NSRegularExpression: compile the real list.
let json = String(decoding: try! JSONSerialization.data(withJSONObject: defaultRules), as: UTF8.self)
let storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("unreel-link-tests-\(UUID().uuidString)")
try? FileManager.default.createDirectory(at: storeURL, withIntermediateDirectories: true)
var compiled: Result<Void, Error>?
DispatchQueue.main.async {
    WKContentRuleListStore(url: storeURL).compileContentRuleList(forIdentifier: "links", encodedContentRuleList: json) { list, error in
        compiled = list != nil ? .success(()) : .failure(error ?? NSError(domain: "unreel", code: 1))
    }
}
let deadline = Date().addingTimeInterval(30)
while compiled == nil && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
switch compiled {
case .success: break
case .failure(let error): expect(false, "WebKit compiles the content blocker rules: \(error)")
case nil: expect(false, "WebKit compiles the content blocker rules: timed out")
}
try? FileManager.default.removeItem(at: storeURL)

print(failures == 0 ? "✅ Link tests passed (\(cases.count) links, \(defaultRules.count) content rules)" : "\n❌ \(failures) link checks failed")
exit(failures == 0 ? 0 : 1)
