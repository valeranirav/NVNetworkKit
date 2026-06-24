//
//  NVRetryPolicy.swift
//  NVNetworkKit
//
//  Created by Nirav Valera on 23/06/2026.
//

// Defines HOW MANY times to retry a failed request, and HOW LONG to wait
// between attempts. Exponential backoff: wait a bit, then longer, then
// longer still, instead of hammering a struggling server repeatedly.

import Foundation

public struct NVRetryPolicy: Sendable {

    /// How many retries (not counting the first attempt).
    public var maxRetries: Int

    /// Starting delay before the first retry.
    public var baseDelay: TimeInterval

    /// Delay never grows past this, however many retries happen.
    public var maxDelay: TimeInterval

    /// Random variation added to each delay so many clients failing at
    /// once don't all retry in lockstep against a recovering server.
    public var jitterFraction: Double

    public init(
        maxRetries: Int = 2,
        baseDelay: TimeInterval = 0.5,
        maxDelay: TimeInterval = 8.0,
        jitterFraction: Double = 0.2
    ) {
        self.maxRetries = max(0, maxRetries)
        self.baseDelay = max(0, baseDelay)
        self.maxDelay = max(baseDelay, maxDelay)
        self.jitterFraction = min(max(0, jitterFraction), 1)
    }

    /// No retries — fail immediately on the first error.
    public static let none = NVRetryPolicy(maxRetries: 0)

    /// A sensible default most requests can just use as-is.
    public static let `default` = NVRetryPolicy()

    /// How long to wait before retry attempt number `attempt` (1, 2, 3...).
    /// Doubles each time: 0.5s, 1s, 2s, 4s... capped at maxDelay.
    func delay(forAttempt attempt: Int) -> TimeInterval {
        let exponentialDelay = baseDelay * pow(2.0, Double(attempt - 1))
        let capped = min(exponentialDelay, maxDelay)

        let jitterRange = capped * jitterFraction
        let randomJitter = Double.random(in: -jitterRange...jitterRange)

        return max(0, capped + randomJitter)
    }
}

// MARK: - NVRetryRunner
//
// Retries any async function according to an NVRetryPolicy. Generic, so
// it's reused by both plain requests and downloads. Pure async/await —
// no closures used as callbacks, just a function you `await`.

enum NVRetryRunner {

    static func run<T: Sendable>(
        policy: NVRetryPolicy,
        operation: @Sendable () async throws -> T
    ) async throws -> T {

        for attempt in 0...policy.maxRetries {
            do {
                try Task.checkCancellation()
                return try await operation()

            } catch {
                let networkError = NVNetworkError.from(error)
                let isLastAttempt = (attempt == policy.maxRetries)

                let shouldRetry = networkError.isRetryable
                    && !isLastAttempt
                    && !Task.isCancelled

                if !shouldRetry {
                    throw networkError
                }

                let waitTime = policy.delay(forAttempt: attempt + 1)
                try await Task.sleep(nanoseconds: UInt64(waitTime * 1_000_000_000))
            }
        }

        throw NVNetworkError.unknown(description: "Retry loop ended unexpectedly.")
    }
}
