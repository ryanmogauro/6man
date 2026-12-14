import Foundation
import Combine

// Envelope that wraps every message from /ws/games.
// type is either "snapshot" (on connect) or "games_update" (on each changed tick).
// payload is always an array of GameGeneral — same shape as the REST /games endpoint
// so no separate model is needed.
private struct WSEnvelope: Decodable {
    let type: String
    let payload: [GameGeneral]
}

class GamesWebSocketService {
    // Publishers the ViewModel subscribes to.
    // snapshot fires once on connect with the full current state.
    // update fires on each tick that contains changed games.
    let onSnapshot = PassthroughSubject<[GameGeneral], Never>()
    let onUpdate   = PassthroughSubject<[GameGeneral], Never>()

    private var task: URLSessionWebSocketTask?
    private let baseURL: String
    private var isConnected = false

    init(baseURL: String) {
        self.baseURL = baseURL
    }

    // MARK: - Connect / Disconnect

    func connect() {
        guard !isConnected else { return }

        // Use URLComponents to safely swap the scheme rather than string replacement.
        // This handles https/http and trailing slashes correctly.
        guard var components = URLComponents(string: baseURL) else {
            Log.error(.webSocket, "Could not parse baseURL: \(baseURL)")
            return
        }

        components.scheme = components.scheme == "https" ? "wss" : "ws"
        components.path = "/ws/games"

        guard let url = components.url else {
            Log.error(.webSocket, "Could not build WebSocket URL from components")
            return
        }

        Log.debug(.webSocket, "Connecting to \(url)")
        task = URLSession.shared.webSocketTask(with: url)
        task?.resume()
        isConnected = true
        listen()
    }

    func disconnect() {
        guard isConnected else { return }
        Log.debug(.webSocket, "Disconnecting")
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        isConnected = false
    }

    // MARK: - Listen loop

    // URLSessionWebSocketTask requires you to call receive() again after each
    // message — it doesn't call back continuously. This recursive call keeps
    // the loop alive for the connection lifetime.
    private func listen() {
        task?.receive { [weak self] result in
            guard let self = self, self.isConnected else { return }

            switch result {
            case .success(let message):
                if case .string(let text) = message,
                   let data = text.data(using: .utf8) {
                    self.handle(data: data)
                }
                self.listen()

            case .failure(let error):
                Log.error(.webSocket, "Receive failed: \(error.localizedDescription)")
                self.isConnected = false
                // Connection dropped — could add exponential backoff retry here later.
            }
        }
    }

    // MARK: - Message handling

    private func handle(data: Data) {
        do {
            let envelope = try JSONDecoder().decode(WSEnvelope.self, from: data)
            DispatchQueue.main.async {
                switch envelope.type {
                case "snapshot":
                    self.onSnapshot.send(envelope.payload)
                case "games_update":
                    self.onUpdate.send(envelope.payload)
                default:
                    break
                }
            }
        } catch {
            Log.error(.webSocket, "Decode failed: \(error)")
        }
    }
}
