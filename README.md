# NVNetworkKit
 
A Swift 6 strict-concurrency-compliant networking library for iOS, built with Swift Package Manager. NVNetworkKit provides a small, type-safe foundation for making network requests — endpoints, retry policies, and decoding — with full `Sendable` conformance throughout, so it composes cleanly with modern Swift Concurrency code without surprises.
 
## Features
 
- **Type-safe endpoints** — describe an API call once via the `NVNetworkEndpoint` protocol (URL, method, headers, body, query parameters, timeout, a reserved caching key), with sensible defaults so a simple GET endpoint needs almost nothing.
- **Flexible URL configuration** — choose between full URLs per endpoint or a base URL + path approach. Set the base URL once in `NVNetworkConfiguration` and use relative paths in endpoints for cleaner, more maintainable code.
- **Sendable-safe by design** — `NVNetworkManager` is a plain, immutable `final class` conforming to `Sendable` rather than an `actor`. There's no shared mutable state to protect, so there's no isolation overhead — just a straightforward, concurrency-safe networking core.
- **Generic decoding** — `request<T: Decodable & Sendable>(_:)` decodes any conforming response type directly from an endpoint.
- **Configurable retry policy** — pluggable retry behavior via `NVRetryPolicy`, with a sensible default.
- **Pluggable auth** — supply an `async throws` auth headers provider so token refreshes can be awaited before a request goes out, not just read from a cached value.
## Requirements
 
- Swift 6.0+
- iOS 17+ / macOS 14+
- Xcode 16+
## Installation
 
### Swift Package Manager
 
Add NVNetworkKit as a dependency in Xcode:
 
1. **File → Add Package Dependencies…**
2. Enter the repository URL:
```
   https://github.com/valeranirav/NVNetworkKit.git
```
3. Choose **Up to Next Major Version**, starting at `0.2.0`.
Or add it to your `Package.swift`:
 
```swift
dependencies: [
    .package(url: "https://github.com/valeranirav/NVNetworkKit.git", from: "0.2.0")
]
```
 
```swift
.target(
    name: "YourTarget",
    dependencies: [
        .product(name: "NVNetworkKit", package: "NVNetworkKit")
    ]
)
```

## Usage

NVNetworkKit supports two approaches for defining endpoint URLs:

### Approach 1: Base URL + Path (Recommended)

This approach is cleaner when all your endpoints share the same base URL.

#### 1. Define an endpoint with path

```swift
import NVNetworkKit

enum UserEndpoint: NVNetworkEndpoint {
    case profile(userId: String)
    case updateProfile(userId: String)
    case deleteAccount(userId: String)

    var path: String? {
        switch self {
        case .profile(let userId):
            return "/api/users/\(userId)"
        case .updateProfile(let userId):
            return "/api/users/\(userId)"
        case .deleteAccount(let userId):
            return "/api/users/\(userId)/delete"
        }
    }

    var method: NVRequestMethod {
        switch self {
        case .profile:
            return .get
        case .updateProfile:
            return .put
        case .deleteAccount:
            return .delete
        }
    }

    var cachingKey: String {
        switch self {
        case .profile(let userId):
            return "user-profile-\(userId)"
        case .updateProfile(let userId):
            return "user-update-\(userId)"
        case .deleteAccount(let userId):
            return "user-delete-\(userId)"
        }
    }
}
```

#### 2. Configure the base URL and settings

```swift
let configuration = NVNetworkConfiguration(
    baseURL: "https://api.example.com",
    defaultHeaders: ["X-API-Version": "v1"],
    defaultRetryPolicy: .default,
    decoder: JSONDecoder()
)
let manager = NVNetworkManager(configuration: configuration)
```

You can create different configurations for different environments:

```swift
// Production - with custom headers and retry policy
let prodConfig = NVNetworkConfiguration.production(
    baseURL: "https://api.example.com",
    defaultHeaders: ["X-API-Version": "v1"]
)

// Development - with fewer retries for faster feedback
let devConfig = NVNetworkConfiguration.development(
    baseURL: "https://dev-api.example.com",
    defaultHeaders: ["X-API-Version": "v1"],
    maxRetries: 1
)
```

### Approach 2: Full URL

Use this approach when endpoints have different base URLs or for third-party APIs.

#### 1. Define an endpoint with full URL

```swift
import NVNetworkKit

enum ExternalEndpoint: NVNetworkEndpoint {
    case resource(id: String)

    var url: URL? {
        switch self {
        case .resource(let id):
            return URL(string: "https://example.com/api/resource/\(id)")
        }
    }

    var cachingKey: String {
        switch self {
        case .resource(let id):
            return "resource-\(id)"
        }
    }
}
```

A GET endpoint needs nothing beyond `url` (or `path`) and `cachingKey` — method, headers, body, query parameters, and timeout all fall back to sensible defaults.

> **Note:** `cachingKey` is part of the `NVNetworkEndpoint` protocol but isn't consumed by `NVNetworkManager` yet — there's no caching or request-dedup logic in this version. It's a stable, reserved hook for that to land on later without changing the protocol or breaking existing endpoint definitions. For now, set it to something sensible (e.g. derived from the endpoint's identity) and it'll simply be unused.

### Define a `Sendable`, `Decodable` response model

```swift
struct UserProfileModel: Decodable, Sendable {
    let id: String
    let name: String
}
```

> **Note:** If your project sets **Default Actor Isolation = MainActor** (a per-target build setting), every type in that target — including plain data models — is implicitly isolated to the main actor unless stated otherwise. A model that's implicitly `@MainActor`-isolated can fail to satisfy generic `Sendable` requirements when decoded (you may see an error like *"Main actor-isolated conformance of 'X' to 'Decodable' cannot satisfy conformance requirement for a 'Sendable' type parameter"*). If you use that build setting, mark your response/DTO models `nonisolated` explicitly:
>
> ```swift
> nonisolated struct UserProfileModel: Decodable, Sendable {
>     let id: String
>     let name: String
> }
> ```
>
> Models passing through the network layer are plain data — they don't need, and shouldn't have, actor isolation.
>
> This is purely a compile-time conformance concern, not a runtime one: `NVNetworkManager.request(_:)` already performs the network call and decoding off the main thread regardless of where it's called from — `await`ing it from a `@MainActor` context won't block the UI either way. The `nonisolated` annotation only matters because, under a default-MainActor build setting, the compiler can otherwise misattribute your model's `Decodable` conformance as main-actor-isolated and reject it at compile time, even though nothing about decoding actually requires the main thread.

### Make the request

Using base URL approach:

```swift
let configuration = NVNetworkConfiguration(baseURL: "https://api.example.com")
let manager = NVNetworkManager(configuration: configuration)
let response: UserProfileModel = try await manager.request(UserEndpoint.profile(userId: "123"))
```

Using full URL approach:

```swift
let manager = NVNetworkManager()
let response: UserProfileModel = try await manager.request(ExternalEndpoint.resource(id: "123"))
```

## Service Layer Pattern (Recommended)

We recommend using a **BaseService** pattern where configuration is handled once, and all services inherit from it. This eliminates repetitive configuration code while maintaining testability.

### Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                        Your App                             │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌──────────────────────────────────────────────────────┐  │
│  │                  BaseService.swift                    │  │
│  │  • Holds NVNetworkManager instance                    │  │
│  │  • Provides shared manager configuration             │  │
│  │  • Base class for all services                       │  │
│  └──────────────────────────────────────────────────────┘  │
│                          ▲                                  │
│                          │                                  │
│         ┌────────────────┼────────────────┐                │
│         │                │                │                │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐       │
│  │UserService   │ │ProductService│ │OrderService  │       │
│  │• protocol    │ │• protocol    │ │• protocol    │       │
│  │• concrete    │ │• concrete    │ │• concrete    │       │
│  │• endpoint    │ │• endpoint    │ │• endpoint    │       │
│  │• models      │ │• models      │ │• models      │       │
│  └──────────────┘ └──────────────┘ └──────────────┘       │
│                                                             │
└─────────────────────────────────────────────────────────────┘
                          │
                          │ uses
                          ▼
┌─────────────────────────────────────────────────────────────┐
│                    NVNetworkKit Package                     │
├─────────────────────────────────────────────────────────────┤
│  • NVNetworkManager                                         │
│  • NVNetworkConfiguration                                   │
│  • NVNetworkEndpoint protocol                               │
│  • NVRetryPolicy                                            │
│  • NVNetworkError                                           │
└─────────────────────────────────────────────────────────────┘
```

### Step 1: Create BaseService (In Your App)

```swift
// BaseService.swift - Add this to your app
import Foundation
import NVNetworkKit

/// Base service that holds the network manager.
/// All API services inherit from this to get networking capabilities.
class BaseService: Sendable {
    let manager: NVNetworkManager

    init(manager: NVNetworkManager) {
        self.manager = manager
    }

    /// Convenience initializer that uses the shared manager.
    /// Subclasses can shadow this to provide custom configuration.
    convenience init() {
        self.init(manager: BaseService.sharedManager)
    }
}

// MARK: - Shared Configuration
extension BaseService {
    /// Shared manager instance used by all services.
    /// Configure this once at app startup.
    static var sharedManager: NVNetworkManager = {
        #if DEBUG
        return NVNetworkManager(configuration: NetworkConfiguration.devConfiguration)
        #else
        return NVNetworkManager(configuration: NetworkConfiguration.prodConfiguration)
        #endif
    }()
}
```

### Step 2: Create Network Configuration (In Your App)

Centralize your environment-specific configurations:

```swift
// NetworkConfiguration.swift
import Foundation
import NVNetworkKit

struct NetworkConfiguration {

    static var devConfiguration: NVNetworkConfiguration {
        NVNetworkConfiguration.development(
            baseURL: StringConstants.devBaseURL,
            defaultHeaders: ["X-API-Version": "v1"],
            maxRetries: 1
        )
    }

    static var prodConfiguration: NVNetworkConfiguration {
        NVNetworkConfiguration.production(
            baseURL: StringConstants.prodBaseURL,
            defaultHeaders: [
                "X-API-Version": "v1",
                "Accept": "application/json"
            ]
        )
    }
}

// StringConstants.swift
struct StringConstants {
    static let devBaseURL = "https://dev-api.example.com"
    static let prodBaseURL = "https://api.example.com"
}
```

### Step 3: Define Service Protocols (In Your App)

Each service should have a protocol for testability:

```swift
// UserServiceProtocol.swift
protocol UserServiceProtocol: Sendable {
    func fetchUserProfile(userId: String) async throws -> UserProfileModel
    func updateProfile(userId: String, name: String, email: String) async throws -> UserProfileModel
    func deleteAccount(userId: String) async throws -> DeleteResponse
}
```

### Step 4: Define Endpoints (In Your App)

Group endpoints by feature or domain:

```swift
// UserEndpoint.swift
import Foundation
import NVNetworkKit

enum UserEndpoint: NVNetworkEndpoint {
    case profile(userId: String)
    case updateProfile(userId: String)
    case deleteAccount(userId: String)

    var path: String? {
        switch self {
        case .profile(let userId):
            return "/api/users/\(userId)"
        case .updateProfile(let userId):
            return "/api/users/\(userId)"
        case .deleteAccount(let userId):
            return "/api/users/\(userId)"
        }
    }

    var method: NVRequestMethod {
        switch self {
        case .profile:
            return .get
        case .updateProfile:
            return .put
        case .deleteAccount:
            return .delete
        }
    }

    var cachingKey: String {
        switch self {
        case .profile(let userId):
            return "user-profile-\(userId)"
        case .updateProfile(let userId):
            return "user-update-\(userId)"
        case .deleteAccount(let userId):
            return "user-delete-\(userId)"
        }
    }
}
```

### Step 5: Define Response Models (In Your App)

```swift
// UserModel.swift
import Foundation
import NVNetworkKit

// If using Default Actor Isolation = MainActor, mark models as nonisolated
nonisolated struct UserProfileModel: Decodable, Sendable, Identifiable {
    let id: String
    let name: String
    let email: String
    let avatarURL: String?

    var avatarUrl: URL? {
        guard let avatarURL, !avatarURL.isEmpty else { return nil }
        return URL(string: avatarURL)
    }
}

nonisolated struct DeleteResponse: Decodable, Sendable {
    let success: Bool
    let message: String
}
```

### Step 6: Implement Concrete Services (In Your App)

Services inherit from BaseService and conform to their protocol. **No configuration code needed!**

```swift
// UserService.swift
import Foundation
import NVNetworkKit

nonisolated final class UserService: BaseService, UserServiceProtocol {

    func fetchUserProfile(userId: String) async throws -> UserProfileModel {
        try await manager.request(UserEndpoint.profile(userId: userId))
    }

    func updateProfile(userId: String, name: String, email: String) async throws -> UserProfileModel {
        try await manager.request(UserEndpoint.updateProfile(userId: userId))
    }

    func deleteAccount(userId: String) async throws -> DeleteResponse {
        try await manager.request(UserEndpoint.deleteAccount(userId: userId))
    }
}
```

### Step 7: Use Services (Clean & Simple!)

```swift
// No configuration needed - uses BaseService.shared automatically!
let userService = UserService()

do {
    let profile = try await userService.fetchUserProfile(userId: "123")
    print("User: \(profile.name)")
} catch let error as NVNetworkError {
    switch error {
    case .unauthorized:
        print("Please log in")
    case .server(let statusCode):
        print("Server error: \(statusCode)")
    default:
        print("Error: \(error.localizedDescription)")
    }
}
```

### Optional: Service-Specific Configuration

If a specific service needs different configuration (e.g., analytics with a different base URL), define a `convenience init()` that shadows the parent's initializer:

```swift
nonisolated final class AnalyticsService: BaseService {

    // Shadow parent's convenience init to use custom configuration
    convenience init() {
        let config = NVNetworkConfiguration(
            baseURL: "https://analytics.example.com",
            defaultRetryPolicy: NVRetryPolicy(maxRetries: 5) // More retries for analytics
        )
        self.init(manager: NVNetworkManager(configuration: config))
    }

    func trackEvent(name: String, properties: [String: String] = [:]) async throws {
        try await manager.request(AnalyticsEndpoint.track(name: name))
    }
}
```

**Note:** This is method shadowing, not overriding. Since `AnalyticsService` is `final`, it cannot be further subclassed, so there's no need for the `override` keyword. When you call `AnalyticsService()`, it uses the shadowed initializer with custom configuration. Services that don't define their own `convenience init()` (like `UserService`) simply inherit the parent's initializer and use the shared manager.

### Why This Pattern?

1. **Zero Configuration Boilerplate** - Services just inherit from BaseService, no init needed
2. **Testable** - Protocol-based design makes mocking easy
3. **Flexible** - Can override configuration for specific services if needed
4. **Single Source of Truth** - BaseService.shared configured once at startup
5. **Clean Code** - Services focus purely on business logic
6. **Type-Safe** - Compile-time guarantees for endpoints and responses
7. **Concurrency-Safe** - Full Sendable conformance, works seamlessly with Swift 6

## Testing Services

The protocol-based design makes testing incredibly easy. Mock the protocol, not the concrete implementation:

```swift
import Testing
import NVNetworkKit
@testable import YourApp

// MARK: - MockUserService.swift (In test target)
final class MockUserService: UserServiceProtocol {
    var mockProfile: UserProfile?
    var shouldThrowError = false
    var fetchProfileCallCount = 0

    func fetchUserProfile(userId: String) async throws -> UserProfileModel {
        fetchProfileCallCount += 1

        if shouldThrowError {
            throw NVNetworkError.unauthorized
        }

        return mockProfile ?? UserProfileModel(
            id: userId,
            name: "Mock User",            
            avatarURL: nil
        )
    }

    func updateProfile(userId: String, name: String, email: String) async throws -> UserProfileModel {
        if shouldThrowError {
            throw NVNetworkError.server(statusCode: 400)
        }
        return UserProfileModel(id: userId, name: name, email: email, avatarURL: nil)
    }

    func deleteAccount(userId: String) async throws -> DeleteResponse {
        if shouldThrowError {
            throw NVNetworkError.server(statusCode: 500)
        }
        return DeleteResponse(success: true, message: "Account deleted")
    }
}

```

**Key Testing Benefits:**

1. ✅ **Protocol-Based Mocking** - Mock `UserServiceProtocol`, not concrete `UserService`
2. ✅ **No Network Calls in Tests** - Mock service never hits real API
3. ✅ **Full Control** - Control exactly what data is returned
4. ✅ **Test Error Scenarios** - Easily simulate network errors
5. ✅ **Dependency Injection** - ViewModels accept protocol, making them testable

**Note:** All service architecture (BaseService, protocols, concrete services, endpoints, models) is implemented in your app, not in NVNetworkKit. This keeps the library focused on networking primitives while giving you complete architectural flexibility.

## Configuration Options

### NVNetworkConfiguration

All network settings are bundled in `NVNetworkConfiguration`:

- **`baseURL`** - The base URL prepended to endpoint paths (e.g., `"https://api.example.com"`)
- **`defaultHeaders`** - Headers applied to every request (endpoint headers override these)
- **`defaultRetryPolicy`** - Retry behavior for all requests (max retries, backoff strategy)
- **`decoder`** - JSONDecoder used for all responses (configure date strategies, key decoding, etc.)

#### Simple Configuration

```swift
let config = NVNetworkConfiguration(baseURL: "https://api.example.com")
```

#### Full Configuration

```swift
let decoder = JSONDecoder()
decoder.dateDecodingStrategy = .iso8601
decoder.keyDecodingStrategy = .convertFromSnakeCase

let config = NVNetworkConfiguration(
    baseURL: "https://api.example.com",
    defaultHeaders: [
        "X-API-Version": "v1",
        "Accept": "application/json"
    ],
    defaultRetryPolicy: NVRetryPolicy(
        maxRetries: 2,
        baseDelay: 0.5,
        maxDelay: 8.0,
        jitterFraction: 0.2
    ),
    decoder: decoder
)
```

#### Convenience Factory Methods

```swift
// Production configuration with defaults
let prod = NVNetworkConfiguration.production(
    baseURL: "https://api.example.com",
    defaultHeaders: ["X-API-Version": "v1"]
)

// Development configuration with fewer retries for faster feedback
let dev = NVNetworkConfiguration.development(
    baseURL: "https://dev-api.example.com",
    maxRetries: 1
)

// No base URL (for full URL endpoints)
let config = NVNetworkConfiguration.none
```

### Retry Policy

Customize retry behavior per environment:

```swift
// Aggressive retries for production
let prodRetry = NVRetryPolicy(
    maxRetries: 3,
    baseDelay: 1.0,
    maxDelay: 16.0,
    jitterFraction: 0.2
)

// Minimal retries for development (fail fast)
let devRetry = NVRetryPolicy(
    maxRetries: 1,
    baseDelay: 0.5,
    maxDelay: 2.0,
    jitterFraction: 0.1
)

// No retries
let noRetry = NVRetryPolicy(maxRetries: 0)
```

## Error Handling

NVNetworkKit provides a single, comprehensive error type:

```swift
public enum NVNetworkError: Error, Equatable, Sendable {
    case invalidURL
    case invalidRequest(reason: String)
    case transport(urlErrorCode: URLError.Code, description: String)
    case server(statusCode: Int)
    case decoding(description: String)
    case encoding(description: String)
    case fileSystem(description: String)
    case cancelled
    case noData
    case unauthorized
    case unknown(description: String)
}
```

Handle errors gracefully:

```swift
do {
    let profile = try await userService.fetchUserProfile(userId: "123")
} catch let error as NVNetworkError {
    switch error {
    case .transport:
        // No internet, timeout, etc.
        showAlert("Check your internet connection")
    case .server(let statusCode):
        // Server returned non-2xx status
        showAlert("Server error: \(statusCode)")
    case .decoding:
        // Response couldn't be decoded
        showAlert("Invalid response from server")
    case .unauthorized:
        // 401 - redirect to login
        navigateToLogin()
    default:
        showAlert(error.localizedDescription)
    }
}
```

## Design Notes

- **Why not an actor?** `NVNetworkManager` holds only immutable (`let`) state — a client, a builder, a configuration, and a `Sendable` auth-headers closure. Actors exist to serialize access to *mutable* state; with none here, an `actor` would add isolation overhead (every method becomes implicitly isolated, complicating generic code that returns decoded values across isolation boundaries) without any corresponding safety benefit. A plain `Sendable final class` gives the same concurrency safety with none of the friction.

- **Models should stay plain `Sendable` structs.** Keep response/DTO types as simple, non-isolated, `Sendable` structs. Reserve `@MainActor` for the layer that owns UI state (e.g. a view model), not for the data passing through your networking layer. If your app uses `Default Actor Isolation = MainActor`, explicitly mark models as `nonisolated`.

- **BaseService uses `Sendable`, not `@unchecked Sendable`.** Since `NVNetworkManager` is properly `Sendable` and `BaseService` only holds immutable state, the compiler can verify thread safety automatically. Use `@unchecked Sendable` only when you have properties that aren't `Sendable` but you know they're thread-safe (like some Foundation types in older iOS versions).

- **Services are marked `nonisolated final class`.** This prevents actor isolation inference and ensures services work seamlessly across concurrency boundaries. Since they hold no mutable state, this is safe and avoids unnecessary actor hops.

- **`cachingKey` is reserved, not yet wired up.** Every endpoint declares one, but `NVNetworkManager` doesn't currently use it for caching, deduplication, or anything else — there's no caching layer in this version. It exists so that functionality can be added later without changing the `NVNetworkEndpoint` protocol or any existing endpoint definitions.

## License

MIT — see [LICENSE](LICENSE) for details.
