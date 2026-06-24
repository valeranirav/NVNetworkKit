//
//  NVNetworkRequestBuilder.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 23/06/2026.
//

// Pure mechanical translation: takes an NVNetworkEndpoint (which already
// knows everything about itself — method, body, query, headers, timeout)
// and produces a URLRequest. This type makes NO decisions of its own.
// Every piece of information it writes into the URLRequest came directly
// from the endpoint, or from the two header dictionaries the manager
// passes in (defaults + auth) — this builder just assembles them in the
// right order.
//
// Kept as a separate type so it's trivially unit-testable: given an
// endpoint, assert on the URLRequest it produces, with no networking
// involved at all.

import Foundation

public struct NVNetworkRequestBuilder: Sendable {

    public init() {}

    /// Builds the URLRequest for the given endpoint. Throws if the
    /// endpoint's URL is nil, or if encoding the body fails.
    ///
    /// - Parameters:
    ///   - endpoint: the endpoint describing the request to build.
    ///   - defaultHeaders: headers NVNetworkManager applies to every call.
    ///     `endpoint.shouldAuthenticate` is true.
    public func build(endpoint: NVNetworkEndpoint, defaultHeaders: NVHeaders = [:]) throws -> URLRequest {
        guard let baseURL = endpoint.url else {
            throw NVNetworkError.invalidURL
        }

        let url = try applyingQueryParameters(endpoint.queryParameters, to: baseURL)

        var urlRequest = URLRequest(url: url, timeoutInterval: endpoint.timeout)
        urlRequest.httpMethod = endpoint.method.rawValue

        // Header priority: defaults first, then auth (only if this
        // endpoint needs it), then the endpoint's own headers — so an
        // endpoint can always override something more general if it has to.
        applyHeaders(defaultHeaders, to: &urlRequest)
        if let endpointHeaders = endpoint.headers {
            applyHeaders(endpointHeaders, to: &urlRequest)
        }

        try applyBody(from: endpoint, to: &urlRequest)

        return urlRequest
    }

    // MARK: - Query parameters

    private func applyingQueryParameters(_ queryParameters: NVParameters?, to url: URL) throws -> URL {
        guard let queryParameters, !queryParameters.isEmpty else {
            return url
        }

        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw NVNetworkError.invalidURL
        }

        let queryItems = queryParameters.map { key, value in
            URLQueryItem(name: key, value: "\(value)")
        }
        components.queryItems = (components.queryItems ?? []) + queryItems

        guard let finalURL = components.url else {
            throw NVNetworkError.invalidURL
        }
        return finalURL
    }

    // MARK: - Headers

    private func applyHeaders(_ headers: NVHeaders, to urlRequest: inout URLRequest) {
        for (key, value) in headers {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }
    }

    // MARK: - Body

    /// Applies bodyData or bodyParameters from the endpoint. The two are
    /// mutually exclusive — bodyData wins if both happen to be set, since
    /// it represents "I already know exactly what bytes I want sent".
    private func applyBody(from endpoint: NVNetworkEndpoint, to urlRequest: inout URLRequest) throws {
        if let bodyData = endpoint.bodyData {
            urlRequest.httpBody = bodyData
            if urlRequest.value(forHTTPHeaderField: "Content-Type") == nil {
                urlRequest.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
            }
            return
        }

        if let bodyParameters = endpoint.bodyParameters, !bodyParameters.isEmpty {
            do {
                urlRequest.httpBody = try JSONSerialization.data(withJSONObject: bodyParameters)
                if urlRequest.value(forHTTPHeaderField: "Content-Type") == nil {
                    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
                }
            } catch {
                throw NVNetworkError.encoding(description: String(describing: error))
            }
        }
    }
}

