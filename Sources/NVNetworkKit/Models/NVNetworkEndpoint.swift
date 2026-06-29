//
//  NVNetworkEndpoint.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 23/06/2026.
//

// Describes ONE API call, completely: where it goes, how it's addressed,
// and everything about its shape (method, body, query, headers, timeout).
//
// This is the only thing you implement per API call. Each endpoint in your
// app (GetUserProfile, FetchTransactions, DownloadStatement, ...) becomes
// one type conforming to this protocol — usually a case in an enum, one
// enum per API area.
//
// Most endpoints only need to override a couple of these — everything else
// falls back to a sensible default via the extension below (a simple GET
// endpoint needs nothing but `url`).

import Foundation

public typealias NVParameters = [String: Any]
public typealias NVHeaders = [String: String]

public protocol NVNetworkEndpoint: Sendable {

    /// The fully resolved URL for this endpoint. Optional because building
    /// a URL can fail (bad string interpolation, missing path component,
    /// etc) — returning nil lets the caller surface that as a real error
    /// instead of crashing with a force-unwrap.
    ///
    /// NOTE: If you provide a `path` instead of a full `url`, the URL will
    /// be constructed by combining the base URL from NVNetworkConfiguration
    /// with your path. You can use either approach:
    /// - Full URL: return URL(string: "https://api.example.com/users/123")
    /// - Path-based: implement `path` property and return nil here
    var url: URL? { get }

    /// The path relative to the base URL (e.g., "/api/users/123").
    /// Only used if `url` returns nil. The path will be combined with
    /// the base URL from NVNetworkConfiguration.
    /// Should start with a forward slash.
    var path: String? { get }

    /// The HTTP method. Defaults to .get.
    var method: NVRequestMethod { get }

    /// Body parameters sent as JSON, e.g. for POST/PUT/PATCH requests.
    /// Mutually exclusive with bodyData — use whichever fits your case.
    var bodyParameters: NVParameters? { get }

    /// A raw, already-encoded request body. Use this if you've already
    /// serialized something yourself (e.g. protobuf, or pre-built JSON).
    var bodyData: Data? { get }

    /// Query string parameters, e.g. ?page=2&size=20.
    var queryParameters: NVParameters? { get }

    /// Headers specific to this endpoint, on top of whatever
    /// NVNetworkManager applies by default (e.g. Authorization).
    var headers: NVHeaders? { get }

    /// How long to wait before giving up on this specific endpoint.
    var timeout: TimeInterval { get }

    /// A stable string used as a cache key for this endpoint. Two calls
    /// to the same logical resource should return the same cachingKey so
    /// caching/dedup logic elsewhere can use it.
    var cachingKey: String { get }
}

// MARK: - Default implementations
//
// A simple GET endpoint can conform with nothing but `path` (or `url`) and `cachingKey`.

public extension NVNetworkEndpoint {
    var url: URL? { nil }
    var path: String? { nil }
    var method: NVRequestMethod { .get }
    var bodyParameters: NVParameters? { nil }
    var bodyData: Data? { nil }
    var queryParameters: NVParameters? { nil }
    var headers: NVHeaders? { nil }
    var timeout: TimeInterval { 60 }
}
