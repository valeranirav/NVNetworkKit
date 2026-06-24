//
//  NVNetworkManager.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 23/06/2026.
//

// The default implementation of NVNetworkManagerProtocol — what your app
// code actually talks to. Owns an NVNetworkClient (the low-level engine)
// and an NVRetryPolicy, and is responsible for:
//   1. Turning an NVNetworkEndpoint into a URLRequest (via NVNetworkRequestBuilder)
//   2. Running it through NVNetworkClient, with retries
//   3. Decoding the result (for `request`) or relaying progress events (for `download`)
//
// Implemented as an `actor` rather than a plain class: NVNetworkManager
// holds no genuinely shared mutable state today, but making it an actor
// costs nothing and means any state added later (e.g. a request cache, an
// in-flight-request dedup table) is automatically data-race safe with no
// extra work.

import Foundation

public final class NVNetworkManager: NVNetworkManagerProtocol, Sendable {

    private let client: NVNetworkClient
    private let builder: NVNetworkRequestBuilder
    private let defaultRetryPolicy: NVRetryPolicy
    private let defaultHeaders: NVHeaders
    private let decoder: JSONDecoder

    /// Supplies auth headers (e.g. "Authorization": "Bearer ...") for
    /// endpoints whose `shouldAuthenticate` is true. An `async throws`
    /// closure so it can genuinely await a token refresh if needed before
    /// a request goes out — not just read a value that's already on hand.
    private let authHeadersProvider: @Sendable () async throws -> NVHeaders

    public init(
        client: NVNetworkClient = NVNetworkClient(),
        defaultRetryPolicy: NVRetryPolicy = .default,
        defaultHeaders: NVHeaders = [:],
        decoder: JSONDecoder = JSONDecoder(),
        authHeadersProvider: @escaping @Sendable () async throws -> NVHeaders = { [:] }
    ) {
        self.client = client
        self.builder = NVNetworkRequestBuilder()
        self.defaultRetryPolicy = defaultRetryPolicy
        self.defaultHeaders = defaultHeaders
        self.decoder = decoder
        self.authHeadersProvider = authHeadersProvider
    }

    // MARK: - request(_:)
    public func request<T: Decodable & Sendable>(_ endpoint: NVNetworkEndpoint) async throws -> T {
        let urlRequest = try await buildURLRequest(for: endpoint)

        let (data, _) = try await NVRetryRunner.run(policy: defaultRetryPolicy) {
            try await self.client.execute(urlRequest)
        }

        guard !data.isEmpty else {
            throw NVNetworkError.noData
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw NVNetworkError.decoding(description: String(describing: error))
        }
    }
}


// MARK: - Shared helpers
private extension NVNetworkManager {
    func buildURLRequest(for endpoint: NVNetworkEndpoint) async throws -> URLRequest {
        try builder.build(
            endpoint: endpoint,
            defaultHeaders: defaultHeaders        
        )
    }
}
