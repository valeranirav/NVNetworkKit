//
//  NVNetworkConfiguration.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 25/06/2026.
//

// Centralized configuration for all network settings: base URL, default
// headers, retry policy, and JSON decoder. Instead of passing these
// individually to NVNetworkManager, bundle them here for cleaner APIs
// and easier environment-specific configuration (dev, staging, production).

import Foundation

/// Configuration for network requests, holding all common settings:
/// base URL, default headers, retry policy, and decoder.
public struct NVNetworkConfiguration: Sendable {
    
    /// The base URL for all API endpoints (e.g., "https://api.example.com")
    /// Should NOT include a trailing slash.
    public let baseURL: String
    
    /// Headers applied to every request by default.
    /// Endpoint-specific headers will override these.
    public let defaultHeaders: NVHeaders
    
    /// Retry policy applied to all requests.
    /// Determines how many times to retry and with what backoff.
    public let defaultRetryPolicy: NVRetryPolicy
    
    /// JSON decoder used for all response decoding.
    /// Configure custom date strategies, key decoding, etc. here.
    public let decoder: JSONDecoder
    
    public init(
        baseURL: String,
        defaultHeaders: NVHeaders = [:],
        defaultRetryPolicy: NVRetryPolicy = .default,
        decoder: JSONDecoder = JSONDecoder()
    ) {
        // Remove trailing slash if present to ensure consistent URL building
        self.baseURL = baseURL.hasSuffix("/") 
            ? String(baseURL.dropLast()) 
            : baseURL
        self.defaultHeaders = defaultHeaders
        self.defaultRetryPolicy = defaultRetryPolicy
        self.decoder = decoder
    }
    
    /// Convenience configuration for when no base URL is needed
    /// (endpoints provide full URLs themselves)
    public static let none = NVNetworkConfiguration(baseURL: "")
    
    /// Creates a production configuration with custom base URL
    public static func production(
        baseURL: String,
        defaultHeaders: NVHeaders = [:],
        defaultRetryPolicy: NVRetryPolicy = .default
    ) -> NVNetworkConfiguration {
        NVNetworkConfiguration(
            baseURL: baseURL,
            defaultHeaders: defaultHeaders,
            defaultRetryPolicy: defaultRetryPolicy,
            decoder: JSONDecoder()
        )
    }
    
    /// Creates a development configuration with custom base URL and more verbose retry
    public static func development(
        baseURL: String,
        defaultHeaders: NVHeaders = [:],
        maxRetries: Int = 1
    ) -> NVNetworkConfiguration {
        NVNetworkConfiguration(
            baseURL: baseURL,
            defaultHeaders: defaultHeaders,
            defaultRetryPolicy: NVRetryPolicy(maxRetries: maxRetries),
            decoder: JSONDecoder()
        )
    }
}
