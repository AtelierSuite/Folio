#if os(macOS)
import Foundation
import MCP
import Network
import Planner

/// One request and its response. Cancelling the task that serves it closes the connection.
nonisolated struct MCPConnection: Sendable {
    /// How long a request may take to arrive, and each part of a response to be taken.
    private static let patience = Duration.seconds(30)
    /// How much more is read after a refused request, so the client gets to see why.
    private static let refusedPatience = Duration.seconds(2)
    private static let largestLeftover = 2 * HTTPRequestReader.largestBody

    let connection: NWConnection
    let queue: DispatchQueue

    func serve(_ respond: @escaping MCPHTTPListener.Responder) async {
        await withTaskCancellationHandler {
            connection.start(queue: queue)
            defer { connection.cancel() }
            do {
                guard let request = try await withinPatience({ try await receiveRequest() }) else { return }
                try await answer(request, respond)
            } catch let error as HTTPRequestError {
                try? await send(HTTPResponse(statusCode: error.statusCode))
                try? await within(Self.refusedPatience) { try await discardLeftovers() }
            } catch {}
        } onCancel: {
            connection.cancel()
        }
    }

    /// Stops working on the answer when the client leaves. One that has only finished sending still gets it.
    private func answer(_ request: HTTPRequestMessage, _ respond: @escaping MCPHTTPListener.Responder) async throws {
        let probe = MCPClientProbe(connection: connection)
        let answering = Task {
            let response = await respond(request)
            probe.stop()
            try Task.checkCancellation()
            try await send(response, probe)
        }
        let watching = Task {
            do {
                try await discardLeftovers()
                // Older clients don't take interim responses. A stream's own keep-alives show if they left.
                while request.version == "HTTP/1.1" {
                    try await Task.sleep(for: MCPClientProbe.interval)
                    try await withinPatience { try await probe.send() }
                }
            } catch {
                answering.cancel()
            }
        }
        defer { watching.cancel() }
        try await withTaskCancellationHandler {
            try await answering.value
        } onCancel: {
            answering.cancel()
        }
    }

    private func receiveRequest() async throws -> HTTPRequestMessage? {
        var reader = HTTPRequestReader()
        while let data = try await receive() {
            if let request = try reader.append(data) { return request }
        }
        return nil
    }

    /// Returns once the client has finished sending.
    private func discardLeftovers() async throws {
        var count = 0
        while let data = try await receive() {
            count += data.count
            guard count <= Self.largestLeftover else { throw HTTPRequestError.tooLarge }
        }
    }

    /// Returns nil once the client has nothing more to send.
    private func receive() async throws -> Data? {
        try await withCheckedThrowingContinuation { continuation in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { data, _, _, error in
                if let data, !data.isEmpty {
                    continuation.resume(returning: data)
                } else if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func send(_ response: HTTPResponse, _ probe: MCPClientProbe? = nil) async throws {
        var headers = response.headers.filter {
            !["connection", "content-length", "transfer-encoding"].contains($0.key.lowercased())
        }
        headers["Connection"] = "close"
        let body = response.bodyData ?? Data()
        let events: AsyncThrowingStream<Data, any Error>? = if case .stream(let events) = response.body {
            events
        } else {
            nil
        }
        // A stream has no length and ends with the connection.
        if events == nil {
            headers["Content-Length"] = "\(body.count)"
        }
        let head = "HTTP/1.1 \(response.statusCode) \(Self.reasons[response.statusCode] ?? "Status")\r\n"
            + headers.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)\r\n" }.joined()
            + "\r\n"
        try await write(Data(head.utf8) + body)
        if let events {
            probe?.startStreaming()
            for try await event in events {
                try await write(event)
            }
        }
        probe?.stop()
        try await write(nil)
    }

    private static let reasons = [
        200: "OK", 202: "Accepted", 400: "Bad Request", 401: "Unauthorized", 403: "Forbidden", 404: "Not Found",
        405: "Method Not Allowed", 406: "Not Acceptable", 413: "Content Too Large", 415: "Unsupported Media Type",
        421: "Misdirected Request", 500: "Internal Server Error", 503: "Service Unavailable"
    ]

    /// Writing nil ends the response.
    private func write(_ data: Data?) async throws {
        try await withinPatience {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                connection.send(
                    content: data,
                    contentContext: data == nil ? .finalMessage : .defaultMessage,
                    isComplete: data == nil,
                    completion: .contentProcessed { error in
                        if let error { continuation.resume(throwing: error) } else { continuation.resume() }
                    }
                )
            }
        }
    }

    private func withinPatience<Value: Sendable>(
        _ operation: @Sendable () async throws -> Value
    ) async throws -> Value {
        try await within(Self.patience, operation)
    }

    private func within<Value: Sendable>(
        _ patience: Duration, _ operation: @Sendable () async throws -> Value
    ) async throws -> Value {
        let deadline = Task {
            try await Task.sleep(for: patience)
            connection.cancel()
        }
        defer { deadline.cancel() }
        return try await operation()
    }
}
#endif
