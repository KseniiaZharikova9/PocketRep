/// The equations whose solution are the coefficients of the model. They are pulled towards zero, so there is always one solution.
struct LinearEquations {
    private var matrix: [[Double]]
    private var results: [Double]

    init(size: Int, diagonal: Double) {
        matrix = (0..<size).map { row in (0..<size).map { column in row == column ? diagonal : 0 } }
        results = Array(repeating: 0, count: size)
    }

    mutating func learn(_ inputs: [Double], result: Double, shareKept: Double, pullTowardsZero: Double) {
        for row in inputs.indices {
            for column in inputs.indices {
                let pull = row == column ? 1.0 : 0
                matrix[row][column] =
                    shareKept * matrix[row][column] + inputs[row] * inputs[column] + (1 - shareKept) * pullTowardsZero * pull
            }
            results[row] = shareKept * results[row] + result * inputs[row]
        }
    }

    /// Gaussian elimination. The pull keeps the matrix positive definite, so the rows never have to change places.
    func solution() -> [Double] {
        var matrix = matrix, solution = results
        let size = solution.count
        for pivot in 0..<size {
            for row in (pivot + 1)..<max(size, pivot + 1) {
                let factor = matrix[row][pivot] / matrix[pivot][pivot]
                for column in pivot..<size { matrix[row][column] -= factor * matrix[pivot][column] }
                solution[row] -= factor * solution[pivot]
            }
        }
        for row in stride(from: size - 1, through: 0, by: -1) {
            for column in (row + 1)..<max(size, row + 1) { solution[row] -= matrix[row][column] * solution[column] }
            solution[row] /= matrix[row][row]
        }
        return solution
    }
}
