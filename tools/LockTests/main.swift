// Unit tests for the protection lock and settings tightening (Foundation only).
// Usage: ./tools/run_lock_tests.sh

import Foundation

var failures = 0
func expect(_ condition: Bool, _ name: String) {
    print("\(condition ? "✓" : "✗") \(name)")
    if !condition { failures += 1 }
}

func freshDefaults() -> UserDefaults {
    let suite = "unreel.tests.\(UUID().uuidString)"
    return UserDefaults(suiteName: suite)!
}

// MARK: Tightening

do {
    var floor = FilterSettings()
    floor.youtube.shortsAsRegularVideo = false
    var attempt = floor
    attempt.protectionEnabled = false
    attempt.instagram.enabled = false
    attempt.instagram.blockInMessages = false
    attempt.facebook.followingFeedOnly = false
    attempt.youtube.shortsAsRegularVideo = true
    attempt.facebook.hideAds = false
    attempt.facebook.hideVerticalVideos = false
    let result = attempt.tightened(toAtLeast: floor)
    expect(result.protectionEnabled, "lock keeps protection on")
    expect(result.instagram.enabled && result.instagram.blockInMessages, "lock keeps Instagram rules on")
    expect(result.facebook.followingFeedOnly, "lock keeps following-only feed on")
    expect(!result.youtube.shortsAsRegularVideo, "lock refuses loosening Shorts to regular videos")
    expect(result.facebook.hideAds && result.facebook.hideVerticalVideos, "lock keeps Facebook ad and video rules on")

    var stricter = floor
    stricter.youtube.shortsAsRegularVideo = false
    floor.youtube.shortsAsRegularVideo = true
    floor.facebook.hideInFeed = false
    stricter.facebook.hideInFeed = true
    let tightened = stricter.tightened(toAtLeast: floor)
    expect(tightened.facebook.hideInFeed && !tightened.youtube.shortsAsRegularVideo, "making settings stricter is allowed while locked")
}

// MARK: Migration

do {
    let v1 = #"{"instagram":{"enabled":true,"hideExplore":false}}"#
    let settings = try! JSONDecoder().decode(FilterSettings.self, from: Data(v1.utf8))
    expect(settings.instagram.hideExplore && settings.instagram.followingFeedOnly && settings.instagram.blockInMessages,
           "v1 settings migrate to Explore blocked and new rules on")
    expect(settings.protectionEnabled && settings.schemaVersion == FilterSettings.currentSchemaVersion, "migration sets master switch and version")
}

// MARK: Trusted clock

do {
    let clock = TrustedClock(defaults: freshDefaults())
    let fakeStart = Date(timeIntervalSince1970: 1_000_000)  // far from the real wall clock
    clock.anchor(at: fakeStart)
    let now = clock.now()
    expect(now.isVerified, "same boot session is verified")
    expect(abs(now.date.timeIntervalSince(fakeStart)) < 1, "time follows the anchor, not the wall clock (clock changes have no effect)")

    let lock = ProtectionLock(startedAt: fakeStart, endsAt: fakeStart.addingTimeInterval(3600))
    if case let .locked(_, remaining, verified) = LockStatus.of(lock, clock: clock) {
        expect(verified && remaining > 3590 && remaining <= 3600, "fresh lock reports about an hour remaining")
    } else {
        expect(false, "fresh lock is active")
    }

    // Lock that ended according to the anchored timeline.
    let ended = ProtectionLock(startedAt: fakeStart.addingTimeInterval(-7200), endsAt: fakeStart.addingTimeInterval(-60))
    expect(LockStatus.of(ended, clock: clock) == .unlocked, "verified time past the end unlocks")
}

do {
    // Simulate a reboot: anchor from another boot session; wall clock moved far into the future.
    let defaults = freshDefaults()
    let clock = TrustedClock(defaults: defaults)
    let anchorDate = Date().addingTimeInterval(-60)
    clock.anchor = TrustedClock.Anchor(date: anchorDate, monotonicNanos: 0, bootSession: "previous-boot")
    let now = clock.now()
    expect(!now.isVerified, "after a reboot the time is unverified")

    let lock = ProtectionLock(startedAt: anchorDate, endsAt: Date().addingTimeInterval(-1))  // already over by the wall clock
    if case let .locked(_, remaining, verified) = LockStatus.of(lock, clock: clock) {
        expect(!verified && remaining == 0, "an unverified clock never ends a lock early (waits for network time)")
    } else {
        expect(false, "lock stays on after reboot until verified")
    }

    // Wall clock set back before the anchor: time never goes backwards.
    clock.anchor = TrustedClock.Anchor(date: Date().addingTimeInterval(86_400), monotonicNanos: 0, bootSession: "previous-boot")
    expect(clock.now().date >= Date().addingTimeInterval(86_399), "time never goes back before the last trusted point")
}

do {
    let a = ProtectionLock(startedAt: Date(), endsAt: Date().addingTimeInterval(3600))
    let b = ProtectionLock(startedAt: Date(), endsAt: Date().addingTimeInterval(60))
    expect(b.merged(with: a).endsAt == a.endsAt, "a lock can't be shortened by merging a shorter one")
}

expect(!TrustedClock.bootSessionID().isEmpty, "boot session id is available")

print(failures == 0 ? "\n✅ Lock tests passed" : "\n❌ \(failures) lock tests failed")
exit(failures == 0 ? 0 : 1)
