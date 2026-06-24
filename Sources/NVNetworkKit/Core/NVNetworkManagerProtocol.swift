//
//  NVNetworkManagerProtocol.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 23/06/2026.
//

// The public-facing contract for making network calls. Pure async/await —
// `request` is a normal async throwing function you call with `try await`,
// and `download` returns an AsyncThrowingStream you iterate with
// `for try await`. No closures, no completion handlers.
//
// upload(_:) isn't declared here yet — it'll be added once upload support
// is built.

import Foundation

public protocol NVNetworkManagerProtocol: Sendable {

    /// Performs a plain request and decodes the response body into `T`.
    func request<T: Decodable & Sendable>(_ endpoint: NVNetworkEndpoint) async throws -> T
}
