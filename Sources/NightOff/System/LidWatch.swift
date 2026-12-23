// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// A small child process in case Night Off disappears without a goodbye. It waits for the other end of a pipe to close,
/// which happens with any end of the app, and then runs its script. Nothing is polled.
final class LidWatch {
    private let channel: Int32
    private let child: pid_t

    /// "script" is for sh and gets the arguments as $1, $2…
    init?(script: String, arguments: [String]) {
        var ends: [Int32] = [-1, -1]
        guard pipe(&ends) == 0 else { return nil }
        // The channel closes with this app only when no other child process has inherited it.
        for end in ends { _ = fcntl(end, F_SETFD, FD_CLOEXEC) }
        _ = fcntl(ends[1], F_SETNOSIGPIPE, 1)

        var files: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&files)
        defer { posix_spawn_file_actions_destroy(&files) }
        posix_spawn_file_actions_adddup2(&files, ends[0], STDIN_FILENO)
        for output in [STDOUT_FILENO, STDERR_FILENO] { posix_spawn_file_actions_addopen(&files, output, "/dev/null", O_WRONLY, 0) }
        var traits: posix_spawnattr_t?
        posix_spawnattr_init(&traits)
        defer { posix_spawnattr_destroy(&traits) }
        // A session of its own: whatever ends the app does not reach the child.
        posix_spawnattr_setflags(&traits, Int16(POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT))

        let whole = "trap '' HUP INT TERM\nIFS= read -r word\n[ \"$word\" = off ] && exit 0\n" + script
        var words = (["/bin/sh", "-c", whole, "night-off"] + arguments).map { strdup($0) } + [nil]
        var environment = [strdup("PATH=/usr/bin:/bin:/usr/sbin:/sbin"), nil]
        defer { (words + environment).forEach { free($0) } }
        var pid: pid_t = 0
        let result = posix_spawn(&pid, "/bin/sh", &files, &traits, &words, &environment)
        close(ends[0])
        guard result == 0 else {
            close(ends[1])
            return nil
        }
        channel = ends[1]
        child = pid
    }

    /// Everything is as it was: the child has nothing left to do.
    func dismiss() {
        _ = "off\n".withCString { write(channel, $0, 4) }
        hangUp()
    }

    /// Without a word, as when the app has crashed. The tests use it too.
    func hangUp() {
        close(channel)
        let child = child
        DispatchQueue.global(qos: .utility).async {
            var status: Int32 = 0
            waitpid(child, &status, 0)
        }
    }
}
