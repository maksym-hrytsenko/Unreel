import SwiftUI

/// Master switch and lock status, shown at the top of Home.
struct ProtectionSection: View {
    @Environment(AppModel.self) private var model
    @State private var isShowingLockSetup = false

    var body: some View {
        @Bindable var model = model

        Section {
            Toggle(isOn: $model.settings.protectionEnabled) {
                Label(L("protection.toggle"), systemImage: model.settings.protectionEnabled ? "checkmark.shield.fill" : "shield.slash")
            }
            .disabled(model.lockStatus.isLocked)

            TimelineView(.periodic(from: .now, by: 1)) { _ in
                lockRow(status: model.lockStatus)
            }
        } footer: {
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                Text(footer(status: model.lockStatus))
            }
        }
        .sheet(isPresented: $isShowingLockSetup) {
            LockSetupView()
                .environment(model)
        }
    }

    @ViewBuilder
    private func lockRow(status: LockStatus) -> some View {
        switch status {
        case .unlocked:
            Button {
                isShowingLockSetup = true
            } label: {
                Label(L("lock.start"), systemImage: "lock")
            }
        case let .locked(_, remaining, isTimeVerified):
            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text(remaining > 0 ? L("lock.active", LockFormat.remaining(remaining)) : L("lock.waitingForTime"))
                        .monospacedDigit()
                } icon: {
                    Image(systemName: "lock.fill").foregroundStyle(Theme.coral)
                }
                if !isTimeVerified, remaining > 0 {
                    Text(L("lock.unverified"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button(L("lock.extend")) { isShowingLockSetup = true }
                    .font(.subheadline)
            }
            .padding(.vertical, 4)
        }
    }

    private func footer(status: LockStatus) -> String {
        if case let .locked(endsAt, _, _) = status {
            return L("lock.footer.locked", LockFormat.date(endsAt))
        }
        return L(model.settings.protectionEnabled ? "protection.footer.on" : "protection.footer.off")
    }
}

/// Picks a lock period and confirms it.
struct LockSetupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    enum Period: String, CaseIterable, Identifiable {
        case hour, day, week, custom
        var id: String { rawValue }

        var duration: TimeInterval? {
            switch self {
            case .hour: 3600
            case .day: 86_400
            case .week: 604_800
            case .custom: nil
            }
        }
    }

    @State private var period: Period = .day
    @State private var customEnd = Date().addingTimeInterval(3 * 3600)
    @State private var isConfirming = false

    private static let maxDuration: TimeInterval = 366 * 86_400

    private var now: Date { SharedStore.shared.clock.now().date }

    private var existingEnd: Date? {
        if case let .locked(endsAt, _, _) = model.lockStatus { return endsAt }
        return nil
    }

    /// Chosen end; an existing lock is never shortened.
    private var endDate: Date {
        let chosen = period.duration.map { now.addingTimeInterval($0) } ?? customEnd
        return max(chosen, existingEnd ?? chosen)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(L("lock.setup.explain"))
                        .foregroundStyle(.secondary)
                }

                Section(L("lock.setup.period")) {
                    Picker(L("lock.setup.period"), selection: $period) {
                        ForEach(Period.allCases) { Text(L("lock.period.\($0.rawValue)")).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()

                    if period == .custom {
                        DatePicker(L("lock.setup.until"), selection: $customEnd,
                                   in: now.addingTimeInterval(300)...now.addingTimeInterval(Self.maxDuration))
                            .environment(\.locale, Localizer.locale)
                    }
                }

                Section {
                    LabeledContent(L("lock.setup.endsAt"), value: LockFormat.date(endDate))
                } footer: {
                    if existingEnd != nil { Text(L("lock.setup.extendNote")) }
                }

                Section {
                    Button(L("lock.setup.confirm"), role: .destructive) { isConfirming = true }
                } footer: {
                    Text(L("lock.setup.limitations"))
                }
            }
            .navigationTitle(L("lock.setup.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("common.cancel")) { dismiss() }
                }
            }
            .confirmationDialog(L("lock.confirm.title", LockFormat.date(endDate)), isPresented: $isConfirming, titleVisibility: .visible) {
                Button(L("lock.confirm.action"), role: .destructive) {
                    model.startLock(until: endDate)
                    dismiss()
                }
            }
        }
    }
}

enum LockFormat {
    static func remaining(_ interval: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = Localizer.locale
        formatter.calendar = calendar
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = [.day, .hour, .minute, .second]
        // Show the two largest units and truncate the rest, so "23 h 59 min" never rounds up to "1 d".
        let seconds = max(interval, 0).rounded(.down)
        let step: TimeInterval = seconds >= 86_400 ? 3600 : seconds >= 3600 ? 60 : 1
        formatter.maximumUnitCount = 2
        return formatter.string(from: (seconds / step).rounded(.down) * step) ?? ""
    }

    static func date(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Localizer.locale))
    }
}
