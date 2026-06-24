//
//  File.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 23/06/2026.
//

// One error type for everything. Every failure (no internet, bad status
// code, decoding failure, file system error...) gets normalized into one
// of these cases, so callers only ever need one catch block.

import Foundation

public enum NVNetworkError: Error, Equatable, Sendable {

    /// The URL could not be built (bad path, bad base URL, etc).
    case invalidURL

    /// Something about the request itself was invalid before it was even sent.
    case invalidRequest(reason: String)

    /// No internet, DNS failure, timeout, connection dropped, etc.
    case transport(urlErrorCode: URLError.Code, description: String)

    /// Server replied, but with a non-2xx status code.
    case server(statusCode: Int)

    /// Decoding the response body into the expected type failed.
    case decoding(description: String)

    /// Encoding the request body failed.
    case encoding(description: String)

    /// A file operation (writing a download, reading a file to upload) failed.
    case fileSystem(description: String)

    /// The request was cancelled.
    case cancelled

    /// The response had no data where data was expected.
    case noData

    /// Authentication is required, or existing credentials were rejected.
    case unauthorized

    /// Catch-all for anything that doesn't fit above.
    case unknown(description: String)
}

extension NVNetworkError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The URL is invalid."
        case .invalidRequest(let reason):
            return "Invalid request: \(reason)"
        case .transport(_, let description):
            return "Network error: \(description)"
        case .server(let statusCode):
            return "Server returned status code \(statusCode)."
        case .decoding(let description):
            return "Failed to decode response: \(description)"
        case .encoding(let description):
            return "Failed to encode request: \(description)"
        case .fileSystem(let description):
            return "File error: \(description)"
        case .cancelled:
            return "The request was cancelled."
        case .noData:
            return "The server response contained no data."
        case .unauthorized:
            return "Unauthorized. Credentials may be missing or expired."
        case .unknown(let description):
            return "Unexpected error: \(description)"
        }
    }
}

extension NVNetworkError {

    /// Turns any thrown Swift error into our one NVNetworkError type.
    public static func from(_ error: Error) -> NVNetworkError {
        if let networkError = error as? NVNetworkError {
            return networkError
        }
        
        if let urlError = error as? URLError {
            if urlError.code == .cancelled {
                return .cancelled
            }
            return .transport(urlErrorCode: urlError.code, description: urlError.localizedDescription)
        }
        
        if error is DecodingError {
            return .decoding(description: String(describing: error))
        }
        
        if error is EncodingError {
            return .encoding(description: String(describing: error))
        }
        
        return .unknown(description: error.localizedDescription)
    }

    /// Should we bother retrying if this error happens?
    public var isRetryable: Bool {
        switch self {
        case .transport(let code, _):
            let retryableCodes: [URLError.Code] = [
                .timedOut, .networkConnectionLost, .notConnectedToInternet,
                .dnsLookupFailed, .cannotFindHost, .cannotConnectToHost
            ]
            return retryableCodes.contains(code)

        case .server(let statusCode):
            return statusCode >= 500 || statusCode == 429

        case .invalidURL, .invalidRequest, .decoding, .encoding, .fileSystem,
             .cancelled, .noData, .unauthorized, .unknown:
            return false
        }
    }
}
