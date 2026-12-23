// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// The permission macOS needs before a MacBook may stay awake with its lid closed: a rule for sudo that lets this user
/// run exactly two commands without a password. NOTICE.md describes it for the user.
enum LidPermission {
    static let tool = "/usr/bin/pmset"
    static let folder = "/etc/sudoers.d", name = "night-off"
    static var file: String { folder + "/" + name }

    static func arguments(_ isOn: Bool) -> [String] { ["-a", "disablesleep", isOn ? "1" : "0"] }

    /// The user is named by number: a name may have characters that mean something to sudo.
    static func rule(uid: uid_t) -> String {
        "#\(uid) ALL=(root) NOPASSWD: " + [false, true].map { ([tool] + arguments($0)).joined(separator: " ") }.joined(separator: ", ")
    }

    /// Puts the rule in its place only after visudo has found it right. The text travels inside the script, never through a file
    /// another program could change; the draft lies in a folder only root can write to, and sudo skips names with a dot.
    static func installScript(uid: uid_t, folder: String = folder, owner: String = "root:wheel") -> String {
        let file = quoted(folder + "/" + name), text = quoted(rule(uid: uid))
        return """
        /bin/mkdir -p \(quoted(folder)) || exit 1; \
        new=$(/usr/bin/mktemp \(quoted(folder + "/." + name + ".XXXXXX"))) || exit 1; \
        printf '%s\\n' '# Night Off: a MacBook that stays awake with its lid closed' \(text) > "$new" \
        && /usr/sbin/chown \(owner) "$new" && /bin/chmod 0440 "$new" \
        && /usr/sbin/visudo -cf "$new" > /dev/null && /bin/mv -f "$new" \(file) \
        || { /bin/rm -f "$new"; exit 1; }
        """
    }

    static let resetScript = ([tool] + arguments(false)).joined(separator: " ")
    static let removeScript = "/bin/rm -f " + file

    private static func quoted(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    /// macOS shows its own window for the password. False: the user has said no, or the script has failed.
    static func runAsAdministrator(_ script: String, prompt: String) async -> Bool {
        func text(_ string: String) -> String {
            "\"" + string.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
        }
        let source = "do shell script \(text(script)) with prompt \(text(prompt)) with administrator privileges"
        // Not on the main thread: the window may stay open for long, and a timer must go on.
        return await Task.detached {
            var error: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&error)
            if let error { journal("sudo: " + (error[NSAppleScript.errorMessage] as? String ?? "?")) }
            return error == nil
        }.value
    }
}
