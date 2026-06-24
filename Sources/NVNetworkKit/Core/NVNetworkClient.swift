//
//  NVNetworkClient.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 23/06/2026.
//

// The low-level engine that actually talks to the network. Takes a
// URLRequest (already built by NVNetworkRequestBuilder) and either:
//   - runs it as a plain request and hands back raw Data, via async/await, or
//   - runs it as a download and streams progress + a final file URL, via
//     AsyncThrowingStream.
//
// This class knows nothing about NVNetworkEndpoint or retries — that's
// NVNetworkManager's job, one layer up. NVNetworkClient only knows "run
// this URLRequest".
//
// WHY THIS STILL NEEDS A URLSESSION DELEGATE (not just async/await):
// URLSession's async/await convenience APIs (`session.data(for:)`) do NOT
// expose byte-level progress for downloads — that information ONLY comes
// through old-style delegate callback methods, which the system calls
// automatically as bytes arrive. There's no way around this; it's a real
// gap in Apple's async/await URLSession surface, not a design choice on
// our part. So NVNetworkClient becomes a URLSessionDownloadDelegate, and
// bridges those callbacks into an AsyncThrowingStream using a continuation.
// Once bridged, everything ABOVE this class (NVNetworkManager and your app
// code) only ever sees async/await and AsyncThrowingStream — no closures.

import Foundation

public final class NVNetworkClient: Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }
    
    /// Runs a request and returns the raw response data + status code.
    /// Uses URLSession's async/await API directly since plain requests don't need byte-level progress.
    public func execute(_ urlRequest: URLRequest) async throws -> (data: Data, response: HTTPURLResponse) {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch {
            throw NVNetworkError.from(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NVNetworkError.unknown(description: "Response was not an HTTPURLResponse.")
        }

        try validate(httpResponse)
        return (data, httpResponse)
    }
}

// MARK: - Private methods
extension NVNetworkClient {
    private func validate(_ response: HTTPURLResponse) throws {
        switch response.statusCode {
        case 200...299:
            return
        case 401:
            throw NVNetworkError.unauthorized
        default:
            throw NVNetworkError.server(statusCode: response.statusCode)
        }
    }
}
