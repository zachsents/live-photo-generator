import Foundation

struct GenerationOutput {
    let stillData: Data
    let videoURL: URL
}

actor GenerationAPI {
    static let shared = GenerationAPI()

    private let baseURL: URL
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init() {
        let configured = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String
        baseURL = URL(string: configured ?? "http://127.0.0.1:3000")!
    }

    func generate(
        photo: PreparedPhoto,
        editPrompt: String?,
        motionPrompt: String?,
        signedTransaction: String?
    ) async throws -> GenerationOutput {
        let body = StartRequest(
            editPrompt: editPrompt?.nilIfBlank,
            imageBase64: photo.data.base64EncodedString(),
            mimeType: "image/jpeg",
            motionPrompt: motionPrompt?.nilIfBlank,
            orientation: photo.orientation,
            signedTransaction: signedTransaction
        )
        var request = URLRequest(url: baseURL.appending(path: "api/generations"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)

        let start: StartResponse = try await send(request)
        let result = try await waitForResult(runID: start.runId)
        guard let still = Data(base64Encoded: result.stillBase64) else {
            throw APIError.message("The server returned a damaged image.")
        }

        var components = URLComponents(
            url: baseURL.appending(path: "api/media"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "token", value: result.videoToken)]
        let (temporaryURL, response) = try await URLSession.shared.download(from: components.url!)
        try Self.validate(response)
        let savedURL = FileManager.default.temporaryDirectory
            .appending(path: "veo-\(UUID().uuidString).mp4")
        try FileManager.default.moveItem(at: temporaryURL, to: savedURL)
        return GenerationOutput(stillData: still, videoURL: savedURL)
    }

    private func waitForResult(runID: String) async throws -> ResultPayload {
        for _ in 0..<180 {
            let url = baseURL.appending(path: "api/generations/\(runID)")
            let status: StatusResponse = try await send(URLRequest(url: url))
            if let result = status.result { return result }
            if ["failed", "cancelled"].contains(status.status) {
                throw APIError.message("The generation stopped before finishing.")
            }
            try await Task.sleep(for: .seconds(5))
        }
        throw APIError.message("The generation took too long. Try again.")
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        do {
            try Self.validate(response)
        } catch {
            if let payload = try? decoder.decode(ErrorResponse.self, from: data) {
                throw APIError.message(payload.error)
            }
            throw error
        }
        return try decoder.decode(T.self, from: data)
    }

    private static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.message("The server request failed.")
        }
    }
}

private struct StartRequest: Encodable {
    let editPrompt: String?
    let imageBase64: String
    let mimeType: String
    let motionPrompt: String?
    let orientation: String
    let signedTransaction: String?
}

private struct StartResponse: Decodable { let runId: String }
private struct StatusResponse: Decodable {
    let result: ResultPayload?
    let status: String
}
private struct ResultPayload: Decodable {
    let stillBase64: String
    let stillMimeType: String
    let videoToken: String
}
private struct ErrorResponse: Decodable { let error: String }

private enum APIError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        if case .message(let value) = self { return value }
        return nil
    }
}

private extension String {
    var nilIfBlank: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
