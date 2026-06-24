//
//  NVRequestMethod.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 23/06/2026.
//

import Foundation

// The HTTP verb for a request.

public enum NVRequestMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case delete = "DELETE"
    case patch = "PATCH"
}
