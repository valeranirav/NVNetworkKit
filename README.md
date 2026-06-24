# NVNetworkKit
 
A Swift 6 strict-concurrency-compliant networking library for iOS, built with Swift Package Manager. NVNetworkKit provides a small, type-safe foundation for making network requests — endpoints, retry policies, and decoding — with full `Sendable` conformance throughout, so it composes cleanly with modern Swift Concurrency code without surprises.
 
## Features
 
- **Type-safe endpoints** — describe an API call once via the `NVNetworkEndpoint` protocol (URL, method, headers, body, query parameters, timeout, a reserved caching key), with sensible defaults so a simple GET endpoint needs almost nothing.
- **Sendable-safe by design** — `NVNetworkManager` is a plain, immutable `final class` conforming to `Sendable` rather than an `actor`. There's no shared mutable state to protect, so there's no isolation overhead — just a straightforward, concurrency-safe networking core.
- **Generic decoding** — `request<T: Decodable & Sendable>(_:)` decodes any conforming response type directly from an endpoint.
- **Configurable retry policy** — pluggable retry behavior via `NVRetryPolicy`, with a sensible default.
- **Pluggable auth** — supply an `async throws` auth headers provider so token refreshes can be awaited before a request goes out, not just read from a cached value.
## Requirements
 
- Swift 6.0+
- iOS 16+ (adjust to match your actual deployment target)
- Xcode 16+
## Installation
 
### Swift Package Manager
 
Add NVNetworkKit as a dependency in Xcode:
 
1. **File → Add Package Dependencies…**
2. Enter the repository URL:
```
   https://github.com/valeranirav/NVNetworkKit.git
```
3. Choose **Up to Next Major Version**, starting at `0.1.0`.
Or add it to your `Package.swift`:
 
```swift
dependencies: [
    .package(url: "https://github.com/valeranirav/NVNetworkKit.git", from: "0.1.0")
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
 
### 1. Define an endpoint
 
```swift
import NVNetworkKit
 
enum MyEndpoint: NVNetworkEndpoint {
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
 
A GET endpoint needs nothing beyond `url` and `cachingKey` — method, headers, body, query parameters, and timeout all fall back to sensible defaults.
 
> **Note:** `cachingKey` is part of the `NVNetworkEndpoint` protocol but isn't consumed by `NVNetworkManager` yet — there's no caching or request-dedup logic in this version. It's a stable, reserved hook for that to land on later without changing the protocol or breaking existing endpoint definitions. For now, set it to something sensible (e.g. derived from the endpoint's identity) and it'll simply be unused.
 
### 2. Define a `Sendable`, `Decodable` response model
 
```swift
struct MyResponse: Decodable, Sendable {
    let id: String
    let name: String
}
```
 
> **Note:** If your project sets **Default Actor Isolation = MainActor** (a per-target build setting), every type in that target — including plain data models — is implicitly isolated to the main actor unless stated otherwise. A model that's implicitly `@MainActor`-isolated can fail to satisfy generic `Sendable` requirements when decoded (you may see an error like *"Main actor-isolated conformance of 'X' to 'Decodable' cannot satisfy conformance requirement for a 'Sendable' type parameter"*). If you use that build setting, mark your response/DTO models `nonisolated` explicitly:
>
> ```swift
> nonisolated struct MyResponse: Decodable, Sendable {
>     let id: String
>     let name: String
> }
> ```
>
> Models passing through the network layer are plain data — they don't need, and shouldn't have, actor isolation.
>
> This is purely a compile-time conformance concern, not a runtime one: `NVNetworkManager.request(_:)` already performs the network call and decoding off the main thread regardless of where it's called from — `await`ing it from a `@MainActor` context won't block the UI either way. The `nonisolated` annotation only matters because, under a default-MainActor build setting, the compiler can otherwise misattribute your model's `Decodable` conformance as main-actor-isolated and reject it at compile time, even though nothing about decoding actually requires the main thread.
 
### 3. Make the request
 
```swift
let manager = NVNetworkManager()
let response: MyResponse = try await manager.request(MyEndpoint.resource(id: "123"))
```
 
### 4. Wrap it in a service (recommended)
 
```swift
final class MyService: Sendable {
    private let manager: NVNetworkManager
 
    init(manager: NVNetworkManager = NVNetworkManager()) {
        self.manager = manager
    }
 
    func fetchResource(id: String) async throws -> MyResponse {
        try await manager.request(MyEndpoint.resource(id: id))
    }
}
```
 
## Design notes
 
- **Why not an actor?** `NVNetworkManager` holds only immutable (`let`) state — a client, a builder, a retry policy, a decoder, and a `Sendable` auth-headers closure. Actors exist to serialize access to *mutable* state; with none here, an `actor` would add isolation overhead (every method becomes implicitly isolated, complicating generic code that returns decoded values across isolation boundaries) without any corresponding safety benefit. A plain `Sendable final class` gives the same concurrency safety with none of the friction.
- **Models should stay plain `Sendable` structs.** Keep response/DTO types as simple, non-isolated, `Sendable` structs. Reserve `@MainActor` for the layer that owns UI state (e.g. a view model), not for the data passing through your networking layer.
- **`cachingKey` is reserved, not yet wired up.** Every endpoint declares one, but `NVNetworkManager` doesn't currently use it for caching, deduplication, or anything else — there's no caching layer in this version. It exists so that functionality can be added later without changing the `NVNetworkEndpoint` protocol or any existing endpoint definitions.
## License
 
MIT — see [LICENSE](LICENSE) for details.
