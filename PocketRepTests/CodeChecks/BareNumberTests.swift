import Foundation
import Testing

/// Every number with a meaning has a name. This reports a new one that does not.
struct BareNumberTests {
    private static let folders = [ProjectFolder.app, ProjectFolder.widgets, ProjectFolder.activity, ProjectFolder.package]
    private static let numbersThatNeedNoName: Set<String> = ["0", "1", "0.0", "1.0"]

    private struct Finding: Equatable, CustomStringConvertible {
        let file: String, line: Int, code: String
        var description: String { "\(file):\(line) \(code)" }
    }

    /// Code only: no texts and no comments.
    private func code(in line: String) -> String {
        line.replacing(#/"(?:[^"\\]|\\.)*"/#, with: "").replacing(#///.*/#, with: "")
    }

    /// A named constant, a named default of a type, or a saved case.
    private func givesAName(_ code: String) -> Bool {
        let constant = #/^\s*((private|public|nonisolated|@MainActor) )*static (let|var) \w+/#
        let valueOfAType = #/^    (    public |public )?var \w+(: \w+)? = [\d(]/#
        let savedCase = #/^\s*case \w+ = /#
        return code.contains(constant) || code.contains(valueOfAType) || code.contains(savedCase)
    }

    private func bareNumbers(in source: String, file: String) -> [Finding] {
        var openBrackets = 0
        return source.split(separator: "\n", omittingEmptySubsequences: false).enumerated().compactMap { index, line in
            let code = code(in: String(line))
            defer { openBrackets = max(openBrackets, 0) }
            guard openBrackets == 0, !givesAName(code) else {
                openBrackets += code.count { "([{".contains($0) } - code.count { ")]}".contains($0) }
                return nil
            }
            // Halves, doubles and "every second one" are clear where they stand.
            let withoutHalves = code.replacing(#/[*/] 2\b(?!\.)/#, with: "").replacing("isMultiple(of: 2)", with: "")
            let numbers = withoutHalves.matches(of: #/(?:^|[^\w.$])(\d[\d_]*(?:\.\d+)?)\b/#).map { String($0.1) }
            return numbers.allSatisfy(Self.numbersThatNeedNoName.contains)
                ? nil : Finding(file: file, line: index + 1, code: code.trimmingCharacters(in: .whitespaces))
        }
    }

    private func isOneNamedValue(_ code: String) -> Bool { bareNumbers(in: code, file: "").isEmpty }

    @Test func everyNumberHasAName() throws {
        for folder in Self.folders {
            let files = try #require(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
                .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
            #expect(!files.isEmpty)
            for file in files {
                let found = bareNumbers(in: try String(contentsOf: file, encoding: .utf8), file: file.lastPathComponent)
                #expect(found.isEmpty, "\(found)")
            }
        }
    }

    @Test(arguments: ["let rest = 90", "wait(for: 45)", "count > 7 ? 1 : 0", "weight * 0.9"])
    func aBareNumberIsFound(code: String) { #expect(!isOneNamedValue("        " + code)) }

    @Test(arguments: [
        "static let restInSeconds = 90", "    static let steps = [\n        2.5, 5\n    ]", "width / 2", "sets.count > 1", "// waits 45 s",
        "Text(\"45\")",
    ])
    func aNamedOrPlainNumberIsAccepted(code: String) { #expect(isOneNamedValue(code)) }
}
