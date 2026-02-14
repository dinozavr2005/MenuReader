//
//  AsyncTimeout.swift
//  MenuReader
//
//  Общий хелпер: выполнить async-работу с таймаутом; при истечении времени вернуть defaultValue.
//

import Foundation

enum AsyncTimeout {

    /// Выполняет `work` и возвращает результат; при истечении `timeoutSeconds` возвращает `defaultValue`.
    static func run<T: Sendable>(
        timeoutSeconds: UInt64,
        defaultValue: T,
        work: @escaping @Sendable () async -> T
    ) async -> T {
        await withTaskGroup(of: T.self) { group in
            group.addTask { await work() }
            group.addTask {
                try? await Task.sleep(nanoseconds: timeoutSeconds * 1_000_000_000)
                return defaultValue
            }
            let first = await group.next() ?? defaultValue
            group.cancelAll()
            return first
        }
    }
}
