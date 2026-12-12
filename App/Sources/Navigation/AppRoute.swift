import Foundation
import Circuit99Engine

struct CompletionContext: Equatable, Sendable {
    let floorID: Int
    let topicTitle: String
    let stars: Int
    let isAssisted: Bool
    let workedSolution: WorkedSolution

    init(
        floorID: Int,
        topicTitle: String,
        stars: Int,
        isAssisted: Bool,
        workedSolution: WorkedSolution
    ) {
        self.floorID = floorID
        self.topicTitle = topicTitle
        self.stars = stars
        self.isAssisted = isAssisted
        self.workedSolution = workedSolution
    }
}

enum AppRoute: Equatable, Sendable {
    case elevator
    case challenge(floorID: Int)
    case completion(CompletionContext)
    case workshopComplete
}

enum ActiveModal: String, Identifiable, Equatable, Sendable {
    case directory
    case settings

    var id: String { rawValue }
}

enum ElevatorDoorPhase: Equatable, Sendable {
    case closed
    case opening
    case open
    case closing
}
