import Foundation

// One keyboard instance, memory only. A change of draft detaches the UI
// without losing an already submitted request when the user types A → B → A.
@MainActor
final class LiveTranslation {
    struct Key: Hashable {
        let source: String
        let target: String
        let style: String
        let tone: String
        let endpoint: String
        let protectedWords: [String]
    }

    enum Mode { case live, insert, clipboard }
    enum Response { case success(String), failure(String) }
    typealias Loader = @MainActor (Key) async -> Response
    typealias Delivery = @MainActor (Response) -> Void

    static let pause: Duration = .seconds(8)
    private var deadline: ContinuousClock.Instant?
    private var timer: Task<Void, Never>?
    private var generation = UUID()
    private var listener: (key: Key, valid: @MainActor () -> Bool, deliver: Delivery)?
    private var flights: [Key: (id: UUID, task: Task<Void, Never>)] = [:]
    private var results: [Key: Response] = [:]
    private var order: [Key] = []

    func keyPressed() {
        if deadline != nil { deadline = .now + Self.pause }
    }

    func invalidate() {
        timer?.cancel()
        timer = nil
        deadline = nil
        listener = nil
        generation = UUID()
    }

    func stop() {
        invalidate()
        for flight in flights.values { flight.task.cancel() }
        flights.removeAll()
    }

    func resetConnection() {
        stop()
        results.removeAll()
        order.removeAll()
    }

    func schedule(_ mode: Mode, editedAt: ContinuousClock.Instant = .now,
                  perform: @escaping @MainActor () -> Void) {
        invalidate()
        if mode == .insert { perform(); return }
        let revision = generation
        if mode == .live { deadline = editedAt + Self.pause }
        timer = Task { @MainActor [weak self] in
            do {
                if mode == .clipboard {
                    try await Task.sleep(for: .milliseconds(350))
                } else {
                    while let due = self?.deadline, ContinuousClock.now < due {
                        try await Task.sleep(until: due, tolerance: .zero, clock: .continuous)
                    }
                }
            } catch { return }
            guard !Task.isCancelled, let self, self.generation == revision else { return }
            self.timer = nil
            self.deadline = nil
            perform()
        }
    }

    func resolve(_ key: Key, mode: Mode, valid: @escaping @MainActor () -> Bool,
                 load: @escaping Loader, deliver: @escaping Delivery) {
        guard !key.source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, valid() else { return }
        if let result = results[key] {
            switch result {
            case .success: deliver(result); return
            case .failure where mode == .live: deliver(result); return
            case .failure: break // Only an explicit tap may retry a failed request.
            }
        }
        listener = (key, valid, deliver)
        guard flights[key] == nil else { return }
        let id = UUID()
        let task = Task { @MainActor [weak self] in
            guard !Task.isCancelled, self?.flights[key]?.id == id else { return }
            // A key press may have arrived between scheduling and dispatch.
            guard self?.listener?.key == key, self?.listener?.valid() == true else {
                self?.flights[key] = nil
                return
            }
            let response = await load(key)
            guard !Task.isCancelled, let self, self.flights[key]?.id == id else { return }
            self.flights[key] = nil
            self.remember(response, for: key)
            guard let current = self.listener, current.key == key else { return }
            self.listener = nil
            if current.valid() { current.deliver(response) }
        }
        flights[key] = (id, task)
    }

    private func remember(_ response: Response, for key: Key) {
        order.removeAll { $0 == key }
        order.append(key)
        results[key] = response
        if order.count > 32 { results[order.removeFirst()] = nil }
    }
}
