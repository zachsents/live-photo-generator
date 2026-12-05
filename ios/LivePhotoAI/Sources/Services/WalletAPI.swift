import Foundation

actor WalletAPI {
    static let shared = WalletAPI()

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    func balance(accountToken: UUID) async throws -> WalletBalance {
        var components = URLComponents(
            url: ServerConfiguration.baseURL.appending(path: "api/wallet"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [
            URLQueryItem(name: "accountToken", value: accountToken.uuidString.lowercased())
        ]
        return try await send(URLRequest(url: components.url!))
    }

    func redeem(accountToken: UUID, signedTransaction: String) async throws -> WalletBalance {
        var request = URLRequest(url: ServerConfiguration.baseURL.appending(path: "api/wallet"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(RedeemRequest(
            accountToken: accountToken.uuidString.lowercased(),
            signedTransaction: signedTransaction
        ))
        return try await send(request)
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            if let payload = try? decoder.decode(ErrorResponse.self, from: data) {
                throw ServerError.message(payload.error)
            }
            throw ServerError.message("The wallet server request failed.")
        }
        return try decoder.decode(T.self, from: data)
    }
}

private struct RedeemRequest: Encodable {
    let accountToken: String
    let signedTransaction: String
}

private struct ErrorResponse: Decodable { let error: String }
