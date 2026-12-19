import Darwin
import Foundation
import Observation

/// Watches for remote desktop sessions and screen sharing so the panel can hide
/// clipboard contents from a remote viewer.
///
/// macOS has no public API that reports screen capture, so two signals are polled
/// once a second (see `wiki/topics/remote-desktop.md`):
/// - SkyLight's private `SLSIsScreenWatcherPresent`, which turns on while any app
///   streams the screen (AnyDesk, screen sharing, recorders). Looked up at run
///   time, so a future macOS without it only loses this signal.
/// - An AnyDesk process started with `--backend`, which AnyDesk launches for each
///   incoming session as soon as the request arrives, before it is accepted.
///
/// A session counts as started as soon as one signal is on, and as ended only
/// after both have been off for `offChecksNeeded` checks in a row, so a brief
/// flicker does not reveal contents.
@MainActor
@Observable
final class ScreenShareMonitor {
    /// Whether the screen is currently being shared or remotely viewed.
    private(set) var isScreenShared = false

    /// Consecutive checks with no signal; the session ends when this reaches `offChecksNeeded`.
    @ObservationIgnored private var offChecks = 0
    /// Checks in a row without a signal needed before a session counts as ended.
    @ObservationIgnored private let offChecksNeeded = 2
    /// The polling timer, kept so it is not deallocated.
    @ObservationIgnored private var timer: Timer?

    /// SkyLight's screen watcher query, if this macOS provides it.
    @ObservationIgnored private let screenWatcherPresent: (@convention(c) () -> Bool)? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",
                                  RTLD_NOW),
              let symbol = dlsym(handle, "SLSIsScreenWatcherPresent") else { return nil }
        return unsafeBitCast(symbol, to: (@convention(c) () -> Bool).self)
    }()

    /// Starts polling immediately and then once a second.
    init() {
        check()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Reads both signals once and updates `isScreenShared`.
    private func check() {
        let detected = (screenWatcherPresent?() ?? false) || Self.anyDeskSessionRunning()
        if detected {
            offChecks = 0
            if !isScreenShared { isScreenShared = true }
        } else if isScreenShared {
            offChecks += 1
            if offChecks >= offChecksNeeded {
                isScreenShared = false
                offChecks = 0
            }
        }
    }

    /// Whether an AnyDesk session process (`AnyDesk --backend`) is running.
    /// AnyDesk keeps `--control`, `--frontend` and `--local-service` processes
    /// running while idle; only the backend comes and goes with a session.
    /// - Returns: `true` if a backend process was found.
    private static func anyDeskSessionRunning() -> Bool {
        let capacity = Int(proc_listallpids(nil, 0)) + 64
        var pids = [pid_t](repeating: 0, count: max(capacity, 64))
        let count = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size)))
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        for pid in pids.prefix(max(count, 0)) where pid > 0 {
            guard proc_pidpath(pid, &path, UInt32(path.count)) > 0,
                  String(cString: path).hasSuffix("/AnyDesk") else { continue }
            if arguments(of: pid).contains("--backend") { return true }
        }
        return false
    }

    /// Reads a process's command-line arguments (`KERN_PROCARGS2`).
    /// - Parameter pid: The process identifier.
    /// - Returns: The arguments after the executable, or an empty array if they cannot be read.
    private static func arguments(of pid: pid_t) -> [String] {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return [] }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0 else { return [] }
        // Layout: argc (Int32), executable path, NUL padding, then argc NUL-terminated arguments.
        let argc = buffer.withUnsafeBytes { $0.load(as: Int32.self) }
        var index = MemoryLayout<Int32>.size
        while index < size, buffer[index] != 0 { index += 1 }   // executable path
        while index < size, buffer[index] == 0 { index += 1 }   // padding
        var args: [String] = []
        var start = index
        while index < size, args.count < Int(argc) {
            if buffer[index] == 0 {
                args.append(String(decoding: buffer[start..<index], as: UTF8.self))
                start = index + 1
            }
            index += 1
        }
        return Array(args.dropFirst())   // argv[0] is the program itself
    }
}
