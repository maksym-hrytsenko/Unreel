import Darwin
import Foundation

/// A period during which protection can't be turned off or loosened.
struct ProtectionLock: Codable, Equatable, Sendable {
    var startedAt: Date
    var endsAt: Date

    /// Two locks merge into the longer one: a lock can be extended, never shortened.
    func merged(with other: ProtectionLock?) -> ProtectionLock {
        guard let other else { return self }
        return ProtectionLock(startedAt: min(startedAt, other.startedAt), endsAt: max(endsAt, other.endsAt))
    }
}

enum LockStatus: Equatable, Sendable {
    case unlocked
    /// `isTimeVerified == false` means the current time can't be trusted (e.g. after a reboot while
    /// offline); the lock then stays on until the time is verified, even if `remaining` is zero.
    case locked(endsAt: Date, remaining: TimeInterval, isTimeVerified: Bool)

    var isLocked: Bool {
        if case .locked = self { return true }
        return false
    }

    static func of(_ lock: ProtectionLock?, clock: TrustedClock) -> LockStatus {
        guard let lock else { return .unlocked }
        let now = clock.now()
        let remaining = lock.endsAt.timeIntervalSince(now.date)
        if remaining > 0 {
            return .locked(endsAt: lock.endsAt, remaining: remaining, isTimeVerified: now.isVerified)
        }
        return now.isVerified ? .unlocked : .locked(endsAt: lock.endsAt, remaining: 0, isTimeVerified: false)
    }
}

/// Time source that ignores changes to the system clock.
///
/// It keeps an anchor (a trusted date + a monotonic counter + the boot session). Within the same
/// boot, time is the anchor date plus monotonic time elapsed, so moving the clock in Settings has no
/// effect. After a reboot the monotonic counter restarts and the time is unverified until the app
/// re-anchors to a server date (see `NetworkTime`).
final class TrustedClock: @unchecked Sendable {
    struct Anchor: Codable, Equatable {
        var date: Date
        var monotonicNanos: UInt64
        var bootSession: String
    }

    private let defaults: UserDefaults
    private let key = "trustedClockAnchor"

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var anchor: Anchor? {
        get { defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Anchor.self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: key) }
    }

    func now() -> (date: Date, isVerified: Bool) {
        let monotonic = Self.monotonicNanos()
        if let anchor, anchor.bootSession == Self.bootSessionID(), monotonic >= anchor.monotonicNanos {
            return (anchor.date.addingTimeInterval(Double(monotonic - anchor.monotonicNanos) / 1_000_000_000), true)
        }
        // Unknown boot: the wall clock may have been moved, but never go back before the last trusted point.
        return (max(Date(), anchor?.date ?? .distantPast), false)
    }

    /// Starts a monotonic timeline at `date` (a server date, or the current best guess when starting a lock).
    func anchor(at date: Date) {
        anchor = Anchor(date: date, monotonicNanos: Self.monotonicNanos(), bootSession: Self.bootSessionID())
    }

    /// Nanoseconds since an arbitrary point; keeps counting while the device sleeps and ignores clock changes.
    static func monotonicNanos() -> UInt64 {
        clock_gettime_nsec_np(CLOCK_MONOTONIC)
    }

    /// Identifier that changes on every reboot.
    static func bootSessionID() -> String {
        var size = 0
        if sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 0 {
            var buffer = [CChar](repeating: 0, count: size)
            if sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0 {
                return String(cString: buffer)
            }
        }
        var bootTime = timeval()
        var length = MemoryLayout<timeval>.size
        sysctlbyname("kern.boottime", &bootTime, &length, nil, 0)
        return "boot-\(bootTime.tv_sec)"
    }
}
