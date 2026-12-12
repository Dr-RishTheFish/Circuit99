import Foundation

/// Dense row-major Gaussian elimination solver with partial pivoting,
/// relative singularity detection, and post-solve residual verification.
public struct LinearSystemSolver: Sendable {
    public static let relativeSingularityTolerance: Double = 1e-12
    public static let relativeResidualTolerance: Double = 1e-8

    public init() {}

    /// Solves `A * x = rhs` for an `n x n` dense row-major matrix `A`.
    /// - Parameters:
    ///   - matrix: Dense row-major matrix entries of length `n * n`.
    ///   - rhs: Right-hand side vector of length `n`.
    ///   - dimension: Matrix dimension `n`.
    /// - Returns: Solution vector `x` or a typed `SolverDiagnosticError`.
    public static func solve(
        matrix: [Double],
        rhs: [Double],
        dimension n: Int
    ) -> Result<[Double], SolverDiagnosticError> {
        guard n >= 0, matrix.count == n * n, rhs.count == n else {
            return .failure(.nonFiniteInput(componentID: nil))
        }

        if n == 0 {
            return .success([])
        }

        for value in matrix where !value.isFinite {
            return .failure(.nonFiniteInput(componentID: nil))
        }
        for value in rhs where !value.isFinite {
            return .failure(.nonFiniteInput(componentID: nil))
        }

        let normA = matrixInfinityNorm(matrix, dimension: n)
        let pivotTolerance = relativeSingularityTolerance * max(1.0, normA)

        var a = matrix
        var b = rhs

        for k in 0..<n {
            var pivotRow = k
            var maxPivot = abs(a[k * n + k])

            if k + 1 < n {
                for row in (k + 1)..<n {
                    let candidate = abs(a[row * n + k])
                    if candidate > maxPivot {
                        maxPivot = candidate
                        pivotRow = row
                    }
                }
            }

            guard maxPivot.isFinite, maxPivot > pivotTolerance else {
                return .failure(.singularMatrix(pivotIndex: k))
            }

            if pivotRow != k {
                let kOffset = k * n
                let pOffset = pivotRow * n
                for col in k..<n {
                    a.swapAt(kOffset + col, pOffset + col)
                }
                b.swapAt(k, pivotRow)
            }

            let pivot = a[k * n + k]
            let kOffset = k * n

            if k + 1 < n {
                for row in (k + 1)..<n {
                    let rowOffset = row * n
                    let factor = a[rowOffset + k] / pivot
                    guard factor.isFinite else {
                        return .failure(.singularMatrix(pivotIndex: k))
                    }
                    a[rowOffset + k] = 0.0
                    if factor != 0.0 {
                        for col in (k + 1)..<n {
                            a[rowOffset + col] -= factor * a[kOffset + col]
                        }
                        b[row] -= factor * b[k]
                    }
                }
            }
        }

        var x = Array(repeating: 0.0, count: n)
        for row in stride(from: n - 1, through: 0, by: -1) {
            let rowOffset = row * n
            var sum = b[row]
            if row + 1 < n {
                for col in (row + 1)..<n {
                    sum -= a[rowOffset + col] * x[col]
                }
            }
            let diagonal = a[rowOffset + row]
            guard diagonal.isFinite, abs(diagonal) > pivotTolerance else {
                return .failure(.singularMatrix(pivotIndex: row))
            }
            let value = sum / diagonal
            guard value.isFinite else {
                return .failure(.nonFiniteSolution)
            }
            x[row] = value == 0.0 ? 0.0 : value
        }

        var normX = 0.0
        for value in x {
            normX = max(normX, abs(value))
        }

        var normB = 0.0
        for value in rhs {
            normB = max(normB, abs(value))
        }

        var residualInf = 0.0
        for row in 0..<n {
            let rowOffset = row * n
            var ax = 0.0
            for col in 0..<n {
                ax += matrix[rowOffset + col] * x[col]
            }
            let error = abs(ax - rhs[row])
            guard error.isFinite else {
                return .failure(.nonFiniteSolution)
            }
            residualInf = max(residualInf, error)
        }

        let residualThreshold = relativeResidualTolerance * (normA * normX + normB + 1.0)
        if residualInf > residualThreshold {
            return .failure(.residualTooLarge(residualInf))
        }

        return .success(x)
    }

    private static func matrixInfinityNorm(_ matrix: [Double], dimension n: Int) -> Double {
        var maxRowSum = 0.0
        for row in 0..<n {
            let offset = row * n
            var rowSum = 0.0
            for col in 0..<n {
                rowSum += abs(matrix[offset + col])
            }
            if rowSum > maxRowSum {
                maxRowSum = rowSum
            }
        }
        return maxRowSum
    }
}
