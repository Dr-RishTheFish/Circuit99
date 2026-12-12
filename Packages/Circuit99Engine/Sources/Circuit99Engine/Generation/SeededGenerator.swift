import Foundation

/// Pure-Swift deterministic SplitMix64 pseudo-random number generator over explicit `UInt64` state.
/// Never relies on `Swift.Hasher` or `SystemRandomNumberGenerator`.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    public private(set) var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Returns a uniform integer in `0..<upperBound` using unbiased rejection sampling.
    public mutating func nextIndex(upperBound: Int) -> Int {
        precondition(upperBound > 0, "upperBound must be positive")
        let bound = UInt64(upperBound)
        let threshold = (0 &- bound) % bound
        while true {
            let r = next()
            if r >= threshold {
                return Int(r % bound)
            }
        }
    }

    /// Returns a uniform integer inside `range` using unbiased rejection sampling.
    public mutating func nextInt(in range: ClosedRange<Int>) -> Int {
        let span = UInt64(range.upperBound - range.lowerBound) &+ 1
        let threshold = (0 &- span) % span
        while true {
            let r = next()
            if r >= threshold {
                return range.lowerBound + Int(r % span)
            }
        }
    }

    /// Deterministically picks an element from a non-empty array.
    public mutating func pick<T>(from elements: [T]) -> T? {
        guard !elements.isEmpty else { return nil }
        return elements[nextIndex(upperBound: elements.count)]
    }
}
