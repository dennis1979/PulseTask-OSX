import Foundation

/// Fixed-capacity ring buffer with O(1) append and zero heap reallocations after initialization.
public struct RingBuffer<Element: Sendable>: Sendable {
    private var storage: [Element?]
    private var writeIndex: Int = 0
    public private(set) var count: Int = 0
    public let capacity: Int

    public init(capacity: Int) {
        precondition(capacity > 0, "RingBuffer capacity must be > 0")
        self.capacity = capacity
        self.storage = Array(repeating: nil, count: capacity)
    }

    public mutating func append(_ element: Element) {
        storage[writeIndex] = element
        writeIndex = (writeIndex + 1) % capacity
        if count < capacity {
            count += 1
        }
    }

    public mutating func clear() {
        for i in 0..<capacity {
            storage[i] = nil
        }
        writeIndex = 0
        count = 0
    }

    /// Returns elements in chronological order (oldest -> newest).
    public var elements: [Element] {
        guard count > 0 else { return [] }
        var result: [Element] = []
        result.reserveCapacity(count)
        let start = count < capacity ? 0 : writeIndex
        for offset in 0..<count {
            let idx = (start + offset) % capacity
            if let value = storage[idx] {
                result.append(value)
            }
        }
        return result
    }

    public var latest: Element? {
        guard count > 0 else { return nil }
        let idx = (writeIndex - 1 + capacity) % capacity
        return storage[idx]
    }
}
