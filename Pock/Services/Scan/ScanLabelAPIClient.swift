//
//  ScanLabelAPIClient.swift
//  Pock
//

import Foundation

enum ScanLabelAPIClientError: Error, Equatable {
    case notConfigured
    case unauthorized
    case rateLimited(retryAfter: TimeInterval?)
    case badRequest
    case unavailable
    case invalidResponse
    case transport
}

/// Thin `URLSession` client for text-only scan labeling. Never sends images.
struct ScanLabelAPIClient: Sendable {
    var session: URLSession = .shared
    var timeout: TimeInterval = 20

    func label(_ request: ScanLabelAPI.Request) async throws -> ScanLabelAPI.Response {
        guard let base = ScanLabelAPIConfiguration.baseURL,
              let token = ScanLabelAPIConfiguration.bearerToken
        else { throw ScanLabelAPIClientError.notConfigured }

        let url = base.appending(path: "api/v1/scan/label")
        var urlRequest = URLRequest(url: url, timeoutInterval: timeout)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue(ScanLabelAPIConfiguration.deviceId, forHTTPHeaderField: "X-Device-Id")
        urlRequest.httpBody = try JSONEncoder().encode(request)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch {
            throw ScanLabelAPIClientError.transport
        }

        guard let http = response as? HTTPURLResponse else {
            throw ScanLabelAPIClientError.invalidResponse
        }

        switch http.statusCode {
        case 200:
            do {
                return try JSONDecoder().decode(ScanLabelAPI.Response.self, from: data)
            } catch {
                throw ScanLabelAPIClientError.invalidResponse
            }
        case 401:
            throw ScanLabelAPIClientError.unauthorized
        case 429:
            let retry = http.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init)
            throw ScanLabelAPIClientError.rateLimited(retryAfter: retry)
        case 400:
            throw ScanLabelAPIClientError.badRequest
        case 503:
            throw ScanLabelAPIClientError.unavailable
        default:
            throw ScanLabelAPIClientError.invalidResponse
        }
    }
}
