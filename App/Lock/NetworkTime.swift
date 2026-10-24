import Foundation

/// Reads the current time from HTTPS response headers, independent of the device clock.
enum NetworkTime {
    private static let sources = [
        URL(string: "https://www.apple.com/")!,
        URL(string: "https://www.google.com/generate_204")!,
    ]

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()

    static func fetch() async -> Date? {
        for url in sources {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 10)
            request.httpMethod = "HEAD"
            let started = TrustedClock.monotonicNanos()
            guard let (_, response) = try? await URLSession.shared.data(for: request),
                  let header = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Date"),
                  let date = formatter.date(from: header) else { continue }
            // Compensate half of the round trip; the header has one-second precision anyway.
            let roundTrip = Double(TrustedClock.monotonicNanos() - started) / 1_000_000_000
            return date.addingTimeInterval(roundTrip / 2)
        }
        return nil
    }
}
