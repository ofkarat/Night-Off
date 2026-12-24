// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

// Runs every automatic test: Scripts/test.sh
// The Command Line Tools have no XCTest, so this is a small runner of its own. The tests never lock the screen,
// put the Mac to sleep, send Pause or touch the user's settings: everything goes to a temporary folder.

let testRoot = FileManager.default.temporaryDirectory.appendingPathComponent("NightOffTests-\(getpid())", isDirectory: true)
AppPaths.root = testRoot
// test.sh builds the resources first; they are the same as in the app.
let repository = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
Loc.resources = Bundle(path: CommandLine.arguments[1])!

var checks = 0
var failures: [String] = []
private var currentTest = ""

func expect(_ condition: Bool, _ message: @autoclosure () -> String = "", file: String = #file, line: Int = #line) {
    checks += 1
    if !condition { failures.append("\(currentTest): \((file as NSString).lastPathComponent):\(line) \(message())") }
}

func equal<T: Equatable>(_ a: T, _ b: T, _ message: @autoclosure () -> String = "", file: String = #file, line: Int = #line) {
    expect(a == b, "\(message()) got \(a), expected \(b)", file: file, line: line)
}

/// What the code says in quotes after the given words.
func quoted(after start: String) throws -> Set<String> {
    let pattern = try NSRegularExpression(pattern: "(?:\(start))\"((?:[^\"\\\\]|\\\\.)*)\"")
    let files = FileManager.default.enumerator(at: repository.appendingPathComponent("Sources"), includingPropertiesForKeys: nil)!
    var found: Set<String> = []
    for case let file as URL in files where file.pathExtension == "swift" {
        let code = try String(contentsOf: file, encoding: .utf8)
        for match in pattern.matches(in: code, range: NSRange(code.startIndex..., in: code)) {
            found.insert(code[Range(match.range(at: 1), in: code)!].replacingOccurrences(of: "\\\"", with: "\""))
        }
    }
    return found
}

@MainActor func test(_ name: String, _ body: () async throws -> Void) async {
    currentTest = name
    let before = failures.count
    do { try await body() } catch { failures.append("\(name): threw \(error)") }
    print(failures.count == before ? "  ok    \(name)" : "  FAIL  \(name)")
}

print("Exact time")
await scheduleTests()
await clockChoiceTests()
print("Timer")
await timerTests()
print("Caffeine")
await caffeineTests()
print("Closed lid")
await closedLidTests()
print("Night routine")
await routineTests()
print("Giving back")
await restorerTests()
print("After waking up")
await quietWatchTests()
print("Low battery")
await batteryTests()
print("Settings")
await settingsTests()
await migrationTests()
await actionSetTests()
await quitRuleTests()
print("Menu bar")
await panelTests()
print("Windows")
await windowTests()
await closeTests()
print("Updates")
await updateTests()
print("Languages")
await languageTests()
print("Addresses")
await addressTests()
print("Themes")
await themeTests()

try? FileManager.default.removeItem(at: testRoot)

if failures.isEmpty {
    print("\nAll tests passed (\(checks) checks)")
    exit(0)
}
print("\n\(failures.count) failure(s):")
failures.forEach { print("  " + $0) }
exit(1)
