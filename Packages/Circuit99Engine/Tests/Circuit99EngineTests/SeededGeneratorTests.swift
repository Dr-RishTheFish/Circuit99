import XCTest
@testable import Circuit99Engine

final class SeededGeneratorTests: XCTestCase {
    func testIdenticalSeedsProduceIdenticalSequencesIncludingZeroAndMax() {
        for seed: UInt64 in [0, 1, 42, 1001, 0xDEADBEEF_CAFEBABE, UInt64.max] {
            var a = SeededGenerator(seed: seed)
            var b = SeededGenerator(seed: seed)
            for _ in 0..<50 {
                XCTAssertEqual(a.next(), b.next())
            }
        }
    }

    func testDifferentSeedsProduceDistinctSequences() {
        var g1 = SeededGenerator(seed: 1)
        var g2 = SeededGenerator(seed: 2)
        let seq1 = (0..<10).map { _ in g1.next() }
        let seq2 = (0..<10).map { _ in g2.next() }
        XCTAssertNotEqual(seq1, seq2)
    }

    func testRangeHelpersRespectBoundsDeterministically() {
        var a = SeededGenerator(seed: 777)
        var b = SeededGenerator(seed: 777)

        for _ in 0..<100 {
            let idxA = a.nextIndex(upperBound: 7)
            let idxB = b.nextIndex(upperBound: 7)
            XCTAssertEqual(idxA, idxB)
            XCTAssertTrue((0..<7).contains(idxA))

            let rA = a.nextInt(in: -3...9)
            let rB = b.nextInt(in: -3...9)
            XCTAssertEqual(rA, rB)
            XCTAssertTrue((-3...9).contains(rA))
        }
    }
}
