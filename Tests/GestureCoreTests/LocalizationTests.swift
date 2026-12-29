import XCTest

final class LocalizationTests: XCTestCase {
    private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A forgotten translation would silently show English in the Russian interface.
    func testEveryStringIsTranslated() throws {
        let table = try XCTUnwrap(NSDictionary(contentsOf: root.appendingPathComponent("Resources/ru.lproj/Localizable.strings")) as? [String: String])
        let pattern = try NSRegularExpression(pattern: #"tr\("([^"]+)""#)
        var used = Set<String>()
        for file in try FileManager.default.contentsOfDirectory(at: root.appendingPathComponent("Sources/Glide"), includingPropertiesForKeys: nil)
        where file.pathExtension == "swift" && file.lastPathComponent != "Localization.swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            for m in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                used.insert(String(text[Range(m.range(at: 1), in: text)!]))
            }
        }
        XCTAssertGreaterThan(used.count, 40)
        XCTAssertEqual(used.subtracting(table.keys), [], "not translated")
        XCTAssertEqual(Set(table.keys).subtracting(used), [], "no longer used")
        for (key, value) in table {
            for spec in ["%@", "%d"] {
                XCTAssertEqual(key.components(separatedBy: spec).count, value.components(separatedBy: spec).count, key)
            }
        }
    }
}
