//
//  LucidBannerQueueTests.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import Testing
@testable import LucidBanner

@Suite("LucidBannerQueue")
struct LucidBannerQueueTests {

    // MARK: - Tokens

    @Test("Tokens are unique and increasing")
    func tokensAreMonotonic() {
        var queue = LucidBannerQueue<String>()
        let first = queue.makeToken()
        let second = queue.makeToken()
        let third = queue.makeToken()

        #expect(first < second)
        #expect(second < third)
    }

    @Test("An unknown token is stale")
    func unknownTokenIsStale() {
        let queue = LucidBannerQueue<String>()
        #expect(queue.status(of: 42) == .stale)
    }

    @Test("A nil token matches the active banner, a stale one does not")
    func matchesActive() {
        var queue = LucidBannerQueue<String>()
        let token = queue.makeToken()
        _ = queue.submit("a", token: token, policy: .enqueue, isBusy: false)

        #expect(queue.matchesActive(nil))
        #expect(queue.matchesActive(token))
        #expect(!queue.matchesActive(token + 1))
    }

    // MARK: - Submission policies

    @Test("When idle, a request is presented immediately regardless of policy",
          arguments: [LucidBanner.ShowPolicy.enqueue, .replace, .drop])
    func idlePresents(policy: LucidBanner.ShowPolicy) {
        var queue = LucidBannerQueue<String>()
        let token = queue.makeToken()

        let outcome = queue.submit("a", token: token, policy: policy, isBusy: false)

        #expect(outcome == .present)
        #expect(queue.activeToken == token)
        #expect(queue.status(of: token) == .active)
        #expect(queue.isEmpty)
    }

    @Test("When busy, .enqueue appends in FIFO order")
    func enqueueIsFIFO() {
        var queue = LucidBannerQueue<String>()
        let active = queue.makeToken()
        _ = queue.submit("active", token: active, policy: .enqueue, isBusy: false)

        let first = queue.makeToken()
        let second = queue.makeToken()
        // Mutating calls cannot run inside #expect: evaluate them first.
        let firstOutcome = queue.submit("first", token: first, policy: .enqueue, isBusy: true)
        let secondOutcome = queue.submit("second", token: second, policy: .enqueue, isBusy: true)

        #expect(firstOutcome == .enqueued)
        #expect(secondOutcome == .enqueued)

        #expect(queue.queuedTokens == [first, second])
        #expect(queue.status(of: first) == .queued)
        #expect(queue.activeToken == active)
    }

    @Test("When busy, .drop ignores the request and keeps the active token")
    func dropIgnores() {
        var queue = LucidBannerQueue<String>()
        let active = queue.makeToken()
        _ = queue.submit("active", token: active, policy: .enqueue, isBusy: false)

        let dropped = queue.makeToken()
        let outcome = queue.submit("dropped", token: dropped, policy: .drop, isBusy: true)

        #expect(outcome == .dropped)
        #expect(queue.isEmpty)
        #expect(queue.activeToken == active)
        #expect(queue.status(of: dropped) == .stale)
    }

    @Test("When busy, .replace clears the queue and keeps only the new request")
    func replaceClearsQueue() {
        var queue = LucidBannerQueue<String>()
        let active = queue.makeToken()
        _ = queue.submit("active", token: active, policy: .enqueue, isBusy: false)

        let queued = queue.makeToken()
        _ = queue.submit("queued", token: queued, policy: .enqueue, isBusy: true)

        let replacement = queue.makeToken()
        let outcome = queue.submit("replacement", token: replacement, policy: .replace, isBusy: true)

        #expect(outcome == .replace)
        #expect(queue.queuedTokens == [replacement])
        #expect(queue.status(of: queued) == .stale)
        // The active banner is dismissed by LucidBanner, not by the queue.
        #expect(queue.activeToken == active)
    }

    // MARK: - Queue manipulation

    @Test("Removing a queued token removes only that request")
    func removeQueuedToken() {
        var queue = LucidBannerQueue<String>()
        let active = queue.makeToken()
        _ = queue.submit("active", token: active, policy: .enqueue, isBusy: false)
        let first = queue.makeToken()
        let second = queue.makeToken()
        _ = queue.submit("first", token: first, policy: .enqueue, isBusy: true)
        _ = queue.submit("second", token: second, policy: .enqueue, isBusy: true)

        let removed = queue.remove(token: first)
        let removedAgain = queue.remove(token: first)

        #expect(removed)
        #expect(!removedAgain)
        #expect(queue.queuedTokens == [second])
        #expect(queue.activeToken == active)
    }

    @Test("activateNext pops the oldest request and makes it active")
    func activateNext() {
        var queue = LucidBannerQueue<String>()
        let active = queue.makeToken()
        _ = queue.submit("active", token: active, policy: .enqueue, isBusy: false)
        let next = queue.makeToken()
        _ = queue.submit("next", token: next, policy: .enqueue, isBusy: true)

        queue.clearActive()
        let popped = queue.activateNext()

        #expect(popped?.token == next)
        #expect(popped?.element == "next")
        #expect(queue.activeToken == next)
        #expect(queue.status(of: active) == .stale)
        #expect(queue.isEmpty)
    }

    @Test("activateNext on an empty queue returns nil")
    func activateNextEmpty() {
        var queue = LucidBannerQueue<String>()
        let next = queue.activateNext()
        #expect(next == nil)
    }

    @Test("removeAll keeps the active token")
    func removeAllKeepsActive() {
        var queue = LucidBannerQueue<String>()
        let active = queue.makeToken()
        _ = queue.submit("active", token: active, policy: .enqueue, isBusy: false)
        let queued = queue.makeToken()
        _ = queue.submit("queued", token: queued, policy: .enqueue, isBusy: true)

        queue.removeAll()

        #expect(queue.isEmpty)
        #expect(queue.activeToken == active)
    }

    @Test("clearActive makes the former active token stale")
    func clearActive() {
        var queue = LucidBannerQueue<String>()
        let token = queue.makeToken()
        _ = queue.submit("a", token: token, policy: .enqueue, isBusy: false)

        queue.clearActive()

        #expect(queue.activeToken == nil)
        #expect(queue.status(of: token) == .stale)
    }
}
