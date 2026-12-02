//
//  LucidBannerQueue.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  UI-free bookkeeping of banner tokens and pending requests.
//
//  LucidBannerQueue owns:
//  - token generation (monotonic, per LucidBanner instance)
//  - the token of the active banner
//  - the FIFO queue of pending requests
//  - the show-policy decision (present / enqueue / drop / replace)
//
//  It contains no UIKit, animation, or timing logic, so its rules
//  can be unit tested without a window scene.
//

/// Token and queue bookkeeping for a single LucidBanner instance.
///
/// `Element` is the payload of a pending request; LucidBanner stores its
/// presentation configuration and content factory there.
struct LucidBannerQueue<Element> {

    /// How a token relates to the banners known to this queue.
    enum TokenStatus: Equatable {
        /// The token identifies the active banner.
        case active
        /// The token identifies a request waiting in the queue.
        case queued
        /// The token is unknown, dropped, or already dismissed.
        case stale
    }

    /// Result of submitting a new request.
    enum SubmitOutcome: Equatable {
        /// Nothing was active: the request became active and must be presented now.
        case present
        /// The request was appended to the queue.
        case enqueued
        /// The request was ignored (`.drop` policy while busy).
        case dropped
        /// The queue was replaced by this request; the active banner must be dismissed.
        case replace
    }

    /// Monotonic counter used to generate tokens.
    private(set) var generation = 0

    /// Token of the active banner, if any.
    private(set) var activeToken: Int?

    /// Pending requests in FIFO order.
    private var pending: [(token: Int, element: Element)] = []

    /// Number of pending requests.
    var count: Int {
        pending.count
    }

    /// Whether no request is pending.
    var isEmpty: Bool {
        pending.isEmpty
    }

    /// Tokens of pending requests, in FIFO order.
    var queuedTokens: [Int] {
        pending.map(\.token)
    }

    // MARK: - Tokens

    /// Generates a new, unique token.
    mutating func makeToken() -> Int {
        generation &+= 1
        return generation
    }

    /// Classifies a token.
    func status(of token: Int) -> TokenStatus {
        if token == activeToken {
            return .active
        }
        if pending.contains(where: { $0.token == token }) {
            return .queued
        }
        return .stale
    }

    /// Whether `token` is `nil` (meaning "the active banner") or the active token.
    func matchesActive(_ token: Int?) -> Bool {
        token == nil || token == activeToken
    }

    // MARK: - Submission

    /// Applies the show policy to a new request.
    ///
    /// - Parameters:
    ///   - element: The request to present or enqueue.
    ///   - token: Token generated for the request with `makeToken()`.
    ///   - policy: Show policy chosen by the caller.
    ///   - isBusy: Whether a banner currently occupies the scene.
    /// - Returns: What LucidBanner must do next.
    mutating func submit(
        _ element: Element,
        token: Int,
        policy: LucidBanner.ShowPolicy,
        isBusy: Bool
    ) -> SubmitOutcome {
        guard isBusy else {
            activeToken = token
            return .present
        }

        switch policy {
        case .drop:
            return .dropped

        case .enqueue:
            pending.append((token, element))
            return .enqueued

        case .replace:
            pending.removeAll()
            pending.append((token, element))
            return .replace
        }
    }

    // MARK: - Queue

    /// Removes a pending request. Returns `true` if it was queued.
    @discardableResult
    mutating func remove(token: Int) -> Bool {
        guard let index = pending.firstIndex(where: { $0.token == token }) else {
            return false
        }
        pending.remove(at: index)
        return true
    }

    /// Drops all pending requests. The active token is unchanged.
    mutating func removeAll() {
        pending.removeAll()
    }

    /// Pops the oldest pending request and makes it the active one.
    mutating func activateNext() -> (token: Int, element: Element)? {
        guard !pending.isEmpty else { return nil }
        let next = pending.removeFirst()
        activeToken = next.token
        return next
    }

    /// Clears the active token after the active banner has been torn down.
    mutating func clearActive() {
        activeToken = nil
    }
}
