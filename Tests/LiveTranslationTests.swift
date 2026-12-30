import Foundation

@main @MainActor
struct LiveTranslationTests {
    typealias Key = LiveTranslation.Key

    static func main() async throws {
        let engine = LiveTranslation()
        var calls: [Key] = []
        var starts: [ContinuousClock.Instant] = []
        var shown: [String] = []
        var valid = true
        var waits: [String: CheckedContinuation<LiveTranslation.Response, Never>] = [:]
        func key(_ source: String, _ target: String = "en", _ style: String = "Manchester Slang", _ tone: String = "Natürlich") -> Key {
            Key(source: source, target: target, style: style, tone: tone, endpoint: "https://example.invalid", protectedWords: [])
        }
        let load: LiveTranslation.Loader = { input in
            calls.append(input)
            starts.append(.now)
            if input.source.hasPrefix("hold") {
                return await withCheckedContinuation { waits[input.source] = $0 }
            }
            if input.source == "fail" { return .failure("offline") }
            return .success(input.source)
        }
        func request(_ input: Key, _ mode: LiveTranslation.Mode, since: ContinuousClock.Instant = .now) {
            engine.schedule(mode, editedAt: since) {
                engine.resolve(input, mode: mode, valid: { valid }, load: load) { result in
                    if case let .success(text) = result { shown.append(text) }
                }
            }
        }
        func tick() async throws { try await Task.sleep(for: .milliseconds(50)) }
        precondition(LiveTranslation.pause == .seconds(8))
        request(key("   \n"), .insert)
        request(key(""), .live, since: .now - .seconds(9))
        try await tick()
        precondition(calls.isEmpty)

        // Near-expired timers must be reset by a key, edits and deletions.
        request(key("typing"), .live, since: .now - .milliseconds(7900))
        engine.keyPressed()
        try await Task.sleep(for: .milliseconds(160))
        precondition(calls.isEmpty)
        request(key("abcdef"), .live, since: .now - .milliseconds(7900))
        request(key("abc"), .live, since: .now - .milliseconds(7900))
        let edited = ContinuousClock.now
        try await Task.sleep(for: .milliseconds(80))
        request(key("a🐝c"), .live, since: edited)
        try await Task.sleep(until: edited + .milliseconds(7800), clock: .continuous)
        precondition(calls.isEmpty)
        try await Task.sleep(until: edited + .milliseconds(8250), clock: .continuous)
        precondition(calls == [key("a🐝c")] && shown == ["a🐝c"])
        let delay = edited.duration(to: starts[0])
        print("Live delay:", delay)
        precondition(delay >= .seconds(8))
        request(key("a🐝c"), .insert)
        precondition(calls.count == 1 && shown.count == 2)

        request(key("hold1"), .live)
        request(key("hold1"), .insert)
        try await tick()
        precondition(calls.count == 2)
        request(key("hold1"), .insert)
        request(key("hold1"), .insert)
        waits.removeValue(forKey: "hold1")!.resume(returning: .success("one"))
        try await tick()
        precondition(calls.count == 2 && shown == ["a🐝c", "a🐝c", "one"])

        request(key("hold2"), .live, since: .now - .seconds(9))
        try await tick()
        request(key("hold2"), .insert)
        request(key("next"), .insert)
        try await tick()
        waits.removeValue(forKey: "hold2")!.resume(returning: .success("old"))
        try await tick()
        precondition(calls.count == 4 && shown.last == "next" && !shown.contains("old"))
        request(key("hold2"), .insert)
        precondition(calls.count == 4 && shown.last == "old")

        request(key("hold3"), .insert)
        try await tick()
        valid = false
        waits.removeValue(forKey: "hold3")!.resume(returning: .success("stale"))
        try await tick()
        precondition(!shown.contains("stale"))
        valid = true
        for k in [key("next","de"),key("next","en","Formell"),key("next","en","Formell","Banter")] {
            request(k, .insert)
            try await tick()
        }
        precondition(calls.count == 8)
        request(key("fail"), .insert)
        try await tick()
        request(key("fail"), .live, since: .now - .seconds(9))
        try await tick()
        precondition(calls.count == 9)
        request(key("hidden"), .live, since: .now - .seconds(9))
        engine.stop()
        try await tick()
        precondition(calls.count == 9)
        print("Live translation timing, request sharing, stale responses, cache and cancellation passed.")
    }
}
