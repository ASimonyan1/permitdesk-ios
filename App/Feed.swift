import Foundation

struct Feed {
    static let endpoint = URL(string: "https://raw.githubusercontent.com/ASimonyan1/permitdesk-ios/main/App/tickets.json")!
    static let byteLimit = 256 * 1024

    static func sample() throws -> Data {
        guard let file = Bundle.main.url(forResource: "tickets", withExtension: "json") else {
            throw FeedError.malformed
        }
        return try Data(contentsOf: file)
    }

    static func fetch(session: URLSession = .shared, url: URL = endpoint) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw FeedError.malformed }
        guard http.statusCode == 200 else { throw FeedError.http(http.statusCode) }
        guard response.expectedContentLength <= Int64(byteLimit) else { throw FeedError.tooLarge }
        var result = Data()
        for try await byte in bytes {
            guard result.count < byteLimit else { throw FeedError.tooLarge }
            result.append(byte)
        }
        return result
    }
}
