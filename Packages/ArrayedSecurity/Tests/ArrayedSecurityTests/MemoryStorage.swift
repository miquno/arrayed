import Foundation
import os

@testable import ArrayedSecurity

/// Stands in for the Keychain, and can fail on demand.
final class MemoryStorage: SecureStorage {
    enum Operation: Sendable, Equatable { case read, set, remove }

    private struct State {
        var items: [String: [String: Data]] = [:]
        var failing: (operation: Operation, service: String)?
        var reads: [String] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    var items: [String: [String: Data]] { state.withLock { $0.items } }
    /// The services that were read, in order.
    var reads: [String] { state.withLock { $0.reads } }

    func fail(_ operation: Operation, service: String) {
        state.withLock { $0.failing = (operation, service) }
    }

    func recover() { state.withLock { $0.failing = nil } }

    /// Changes an item behind the store's back.
    func overwrite(_ data: Data?, service: String, account: String) {
        state.withLock { $0.items[service, default: [:]][account] = data }
    }

    func data(service: String, account: String) throws(ServerStoreError) -> Data? {
        try check(.read, service)
        return state.withLock {
            $0.reads.append(service)
            return $0.items[service]?[account]
        }
    }

    func all(service: String) throws(ServerStoreError) -> [String: Data] {
        try check(.read, service)
        return state.withLock {
            $0.reads.append(service)
            return $0.items[service] ?? [:]
        }
    }

    func set(_ data: Data, service: String, account: String) throws(ServerStoreError) {
        try check(.set, service)
        overwrite(data, service: service, account: account)
    }

    func remove(service: String, account: String) throws(ServerStoreError) {
        try check(.remove, service)
        overwrite(nil, service: service, account: account)
    }

    func removeAll(service: String) throws(ServerStoreError) {
        try check(.remove, service)
        state.withLock { $0.items[service] = nil }
    }

    private func check(_ operation: Operation, _ service: String) throws(ServerStoreError) {
        let fails = state.withLock { $0.failing.map { $0.operation == operation && $0.service == service } ?? false }
        if fails { throw .deviceLocked }
    }
}
