import Foundation

enum ServerConfiguration {
    static let baseURL: URL = {
        let configured = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String
        return URL(string: configured ?? "http://127.0.0.1:3000")!
    }()
}

struct WalletBalance: Decodable {
    let credits: Int
    let redos: Int
}

enum ServerError: LocalizedError {
    case message(String)

    var errorDescription: String? {
        if case .message(let value) = self { return value }
        return nil
    }
}
