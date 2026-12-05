import Foundation

struct GenerationOutput {
    let stillData: Data
    let videoURL: URL
}

actor GenerationAPI {
    static let shared = GenerationAPI()

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    func generate(
        photo: PreparedPhoto,
        editPrompt: String?,
        motionPrompt: String?,
        accountToken: UUID,
        generationID: UUID,
        spendKind: CreditStore.SpendKind
    ) async throws -> GenerationOutput {
        let body = StartRequest(
            accountToken: accountToken.uuidString.lowercased(),
            editPrompt: editPrompt?.nilIfBlank,
            generationId: generationID.uuidString.lowercased(),
            imageBase64: photo.data.base64EncodedString(),
            mimeType: "image/jpeg",
            motionPrompt: motionPrompt?.nilIfBlank,
            orientation: photo.orientation,
            spendKind: spendKind.rawValue
        )
        var request = URLRequest(
            url: ServerConfiguration.baseURL.appending(path: "api/generations")
        )
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)

        let start: StartResponse = try await send(request)
        let result = try await waitForResult(runID: start.runId)
        guard let still = Data(base64Encoded: result.stillBase64) else {
            throw ServerError.message("The server returned a damaged image.")
        }

        var components = URLComponents(
            url: ServerConfiguration.baseURL.appending(path: "api/media"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "token", value: result.videoToken)]
        let (temporaryURL, response) = try await URLSession.shared.download(from: components.url!)
        try Self.validate(response)
        let savedURL = FileManager.default.temporaryDirectory
            .appending(path: "generated-motion-\(UUID().uuidString).mp4")
        try FileManager.default.moveItem(at: temporaryURL, to: savedURL)
        return GenerationOutput(stillData: still, videoURL: savedURL)
    }

    private func waitForResult(runID: String) async throws -> ResultPayload {
        for _ in 0..<180 {
            let url = ServerConfiguration.baseURL.appending(path: "api/generations/\(runID)")
            let status: StatusResponse = try await send(URLRequest(url: url))
            if let result = status.result { return result }
            if ["failed", "cancelled"].contains(status.status) {
                throw ServerError.message(
                    status.error ?? "The animation stopped before finishing. Please try again."
                )
            }
            try await Task.sleep(for: .seconds(5))
        }
        throw ServerError.message("The generation took too long. Try again.")
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        do {
            try Self.validate(response)
        } catch {
            if let payload = try? decoder.decode(ErrorResponse.self, from: data) {
                throw ServerError.message(payload.error)
            }
            throw error
        }
        return try decoder.decode(T.self, from: data)
    }

    private static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw ServerError.message("The service returned an unreadable response. Please try again.")
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = switch http.statusCode {
            case 413: "That photo was too large to upload. Choose it again and retry."
            case 429: "The generation service is busy. Please try again shortly."
            case 500..<600: "The generation service had a problem. Please try again."
            default: "The request could not be completed (error \(http.statusCode))."
            }
            throw ServerError.message(message)
        }
    }
}

private struct StartRequest: Encodable {
    let accountToken: String
    let editPrompt: String?
    let generationId: String
    let imageBase64: String
    let mimeType: String
    let motionPrompt: String?
    let orientation: String
    let spendKind: String
}

private struct StartResponse: Decodable { let runId: String }
private struct StatusResponse: Decodable {
    let error: String?
    let result: ResultPayload?
    let status: String
}
private struct ResultPayload: Decodable {
    let stillBase64: String
    let stillMimeType: String
    let videoToken: String
}
private struct ErrorResponse: Decodable { let error: String }

private extension String {
    var nilIfBlank: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
