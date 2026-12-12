import XCTest
@testable import Circuit99Engine

final class LinearSystemSolverTests: XCTestCase {
    func testSolvesEmptyZeroDimensionSystem() {
        let result = LinearSystemSolver.solve(matrix: [], rhs: [], dimension: 0)
        XCTAssertEqual(result, .success([]))
    }

    func testSolvesOneByOneSystem() {
        let result = LinearSystemSolver.solve(matrix: [4.0], rhs: [12.0], dimension: 1)
        guard case .success(let x) = result else {
            return XCTFail("Expected success, got \(result)")
        }
        XCTAssertEqual(x.count, 1)
        XCTAssertEqual(x[0], 3.0, accuracy: 1e-12)
    }

    func testSolvesWithPartialPivotingOnZeroDiagonal() {
        // [0  2  1] [x0]   [ 5]
        // [1 -1  2] [x1] = [ 5]
        // [2  1 -1] [x2]   [ 1]
        // Exact solution: x0 = 1, x1 = 1, x2 = 3? Check:
        // 0*1 + 2*1 + 1*3 = 5
        // 1*1 - 1*1 + 2*3 = 6 != 5.
        // Let's compute exact rhs for x = [1, 2, 1]:
        // row0: 0*1 + 2*2 + 1*1 = 5
        // row1: 1*1 - 1*2 + 2*1 = 1
        // row2: 2*1 + 1*2 - 1*1 = 3
        let a = [
            0.0, 2.0, 1.0,
            1.0, -1.0, 2.0,
            2.0, 1.0, -1.0
        ]
        let b = [5.0, 1.0, 3.0]
        let result = LinearSystemSolver.solve(matrix: a, rhs: b, dimension: 3)
        guard case .success(let x) = result else {
            return XCTFail("Expected success, got \(result)")
        }
        XCTAssertEqual(x[0], 1.0, accuracy: 1e-12)
        XCTAssertEqual(x[1], 2.0, accuracy: 1e-12)
        XCTAssertEqual(x[2], 1.0, accuracy: 1e-12)
    }

    func testSolvesWellConditionedFourByFourSystem() {
        // Analytical solution x = [2, -1, 3, 0.5]
        let a = [
            4.0, 1.0, -1.0, 2.0,
            1.0, 5.0, 2.0, -1.0,
            -1.0, 2.0, 6.0, 1.0,
            2.0, -1.0, 1.0, 4.0
        ]
        let expected = [2.0, -1.0, 3.0, 0.5]
        var b = Array(repeating: 0.0, count: 4)
        for i in 0..<4 {
            for j in 0..<4 {
                b[i] += a[i * 4 + j] * expected[j]
            }
        }

        let result = LinearSystemSolver.solve(matrix: a, rhs: b, dimension: 4)
        guard case .success(let x) = result else {
            return XCTFail("Expected success, got \(result)")
        }
        for idx in 0..<4 {
            XCTAssertEqual(x[idx], expected[idx], accuracy: 1e-11)
        }
    }

    func testDetectsSingularDependentMatrix() {
        let a = [
            1.0, 2.0, 3.0,
            2.0, 4.0, 6.0,
            0.0, 1.0, 1.0
        ]
        let b = [1.0, 2.0, 3.0]
        let result = LinearSystemSolver.solve(matrix: a, rhs: b, dimension: 3)
        guard case .failure(let error) = result else {
            return XCTFail("Expected singular matrix failure")
        }
        if case .singularMatrix = error {
            // Expected
        } else {
            XCTFail("Expected .singularMatrix, got \(error)")
        }
    }

    func testRejectsNonFiniteInputsAndDimensionMismatches() {
        XCTAssertEqual(
            LinearSystemSolver.solve(matrix: [.nan, 0, 0, 1], rhs: [1, 1], dimension: 2),
            .failure(.nonFiniteInput(componentID: nil))
        )
        XCTAssertEqual(
            LinearSystemSolver.solve(matrix: [1, 0, 0, 1], rhs: [1, .infinity], dimension: 2),
            .failure(.nonFiniteInput(componentID: nil))
        )
        XCTAssertEqual(
            LinearSystemSolver.solve(matrix: [1, 0], rhs: [1, 1], dimension: 2),
            .failure(.nonFiniteInput(componentID: nil))
        )
    }

    func testHandlesExtremeScaleConditioningWithoutFalseSingularity() {
        // Conductance scales spanning 1 S and 1e-7 S (1 ohm alongside 10 MOhm)
        let g1 = 1.0
        let g2 = 1e-7
        let a = [
            g1 + g2, -g2,
            -g2, g2
        ]
        // Exact: row2 => -g2*v1 + g2*v2 = 0 => v1 = v2; row1 => g1*v1 = 10 => v1 = v2 = 10
        let b = [10.0, 0.0]
        let result = LinearSystemSolver.solve(matrix: a, rhs: b, dimension: 2)
        guard case .success(let x) = result else {
            return XCTFail("Expected extreme-ratio solve to succeed, got \(result)")
        }
        XCTAssertEqual(x[0], 10.0, accuracy: 1e-7)
        XCTAssertEqual(x[1], 10.0, accuracy: 1e-7)
    }
}
