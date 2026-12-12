import Foundation

public enum ChallengeMode: String, Equatable, Codable, Sendable {
    case tuning
    case analysis
    case repair
    case multiStage
}

public enum EngineeringDomain: String, Equatable, Codable, Sendable {
    case dcCircuits
    case futureReserved
}

public struct FloorDescriptor: Identifiable, Equatable, Codable, Sendable {
    public var id: Int { floorID }
    public let floorID: Int
    public let title: String
    public let topic: String
    public let mode: ChallengeMode
    public let isImplementedInPrototype: Bool
    public let isAvailableInCurrentBuild: Bool
    public let engineDomain: EngineeringDomain

    public init(
        floorID: Int,
        title: String,
        topic: String,
        mode: ChallengeMode,
        isImplementedInPrototype: Bool,
        isAvailableInCurrentBuild: Bool = false,
        engineDomain: EngineeringDomain
    ) {
        self.floorID = floorID
        self.title = title
        self.topic = topic
        self.mode = mode
        self.isImplementedInPrototype = isImplementedInPrototype
        self.isAvailableInCurrentBuild = isAvailableInCurrentBuild
        self.engineDomain = engineDomain
    }
}

public struct HintTier: Identifiable, Equatable, Codable, Sendable {
    public var id: Int { tier }
    public let tier: Int
    public let title: String
    public let body: String

    public init(tier: Int, title: String, body: String) {
        self.tier = tier
        self.title = title
        self.body = body
    }
}

public struct WorkedSolution: Equatable, Codable, Sendable {
    public let formula: String
    public let substitution: String
    public let resultWithUnits: String
    public let meaning: String
    public let detailedSteps: [String]

    public init(
        formula: String,
        substitution: String,
        resultWithUnits: String,
        meaning: String,
        detailedSteps: [String] = []
    ) {
        self.formula = formula
        self.substitution = substitution
        self.resultWithUnits = resultWithUnits
        self.meaning = meaning
        self.detailedSteps = detailedSteps
    }
}

public struct ChallengeStage: Identifiable, Equatable, Codable, Sendable {
    public var id: Int { stageIndex }
    public let stageIndex: Int
    public let title: String
    public let objectiveText: String
    public let primaryButtonTitle: String
    public let editableComponentIDs: Set<ComponentID>
    public let lockedComponentIDs: Set<ComponentID>
    public let entryOverrides: [ComponentID: ComponentOverride]
    public let usesNumericKeypad: Bool
    public let keypadUnit: EngineeringUnit?
    public let keypadAllowsSign: Bool
    public let hiddenProbeIDs: Set<String>
    public let liveReadoutProbeIDs: [String]
    public let validationPolicy: AnswerValidationPolicy
    public let hints: [HintTier]

    public init(
        stageIndex: Int,
        title: String,
        objectiveText: String,
        primaryButtonTitle: String,
        editableComponentIDs: Set<ComponentID>,
        lockedComponentIDs: Set<ComponentID> = [],
        entryOverrides: [ComponentID: ComponentOverride] = [:],
        usesNumericKeypad: Bool = false,
        keypadUnit: EngineeringUnit? = nil,
        keypadAllowsSign: Bool = true,
        hiddenProbeIDs: Set<String> = [],
        liveReadoutProbeIDs: [String] = [],
        validationPolicy: AnswerValidationPolicy,
        hints: [HintTier]
    ) {
        self.stageIndex = stageIndex
        self.title = title
        self.objectiveText = objectiveText
        self.primaryButtonTitle = primaryButtonTitle
        self.editableComponentIDs = editableComponentIDs
        self.lockedComponentIDs = lockedComponentIDs
        self.entryOverrides = entryOverrides
        self.usesNumericKeypad = usesNumericKeypad
        self.keypadUnit = keypadUnit
        self.keypadAllowsSign = keypadAllowsSign
        self.hiddenProbeIDs = hiddenProbeIDs
        self.liveReadoutProbeIDs = liveReadoutProbeIDs
        self.validationPolicy = validationPolicy
        self.hints = hints
    }
}

public struct ChallengeInstance: Identifiable, Equatable, Codable, Sendable {
    public var id: String { "\(floorID)-\(generatorVersion)-\(seed)" }
    public let floorID: Int
    public let generatorVersion: Int
    public let seed: UInt64
    public let isCanonical: Bool
    public let difficultyClassification: String
    public let title: String
    public let topicTitle: String
    public let mode: ChallengeMode
    public let baseGraph: CircuitGraph
    public let stages: [ChallengeStage]
    public let workedSolution: WorkedSolution

    public init(
        floorID: Int,
        generatorVersion: Int,
        seed: UInt64,
        isCanonical: Bool,
        difficultyClassification: String,
        title: String,
        topicTitle: String,
        mode: ChallengeMode,
        baseGraph: CircuitGraph,
        stages: [ChallengeStage],
        workedSolution: WorkedSolution
    ) {
        self.floorID = floorID
        self.generatorVersion = generatorVersion
        self.seed = seed
        self.isCanonical = isCanonical
        self.difficultyClassification = difficultyClassification
        self.title = title
        self.topicTitle = topicTitle
        self.mode = mode
        self.baseGraph = baseGraph
        self.stages = stages
        self.workedSolution = workedSolution
    }
}

public struct ChallengeWorkingState: Equatable, Codable, Sendable {
    public var componentOverrides: [ComponentID: ComponentOverride]
    public var lockedComponentIDs: Set<ComponentID>
    public var selectedSlotID: ComponentID?
    public var numericalInput: String

    public init(
        componentOverrides: [ComponentID: ComponentOverride] = [:],
        lockedComponentIDs: Set<ComponentID> = [],
        selectedSlotID: ComponentID? = nil,
        numericalInput: String = ""
    ) {
        self.componentOverrides = componentOverrides
        self.lockedComponentIDs = lockedComponentIDs
        self.selectedSlotID = selectedSlotID
        self.numericalInput = numericalInput
    }
}

public struct LiveMeasurement: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let formattedValue: String
    public let unit: EngineeringUnit
    public let numericValue: Double

    public init(
        id: String,
        label: String,
        formattedValue: String,
        unit: EngineeringUnit,
        numericValue: Double
    ) {
        self.id = id
        self.label = label
        self.formattedValue = formattedValue
        self.unit = unit
        self.numericValue = numericValue
    }
}

public struct ChallengePreview: Equatable, Sendable {
    public let effectiveGraph: CircuitGraph
    public let solveResult: CircuitSolveResult
    public let liveMeasurements: [LiveMeasurement]

    public init(
        effectiveGraph: CircuitGraph,
        solveResult: CircuitSolveResult,
        liveMeasurements: [LiveMeasurement]
    ) {
        self.effectiveGraph = effectiveGraph
        self.solveResult = solveResult
        self.liveMeasurements = liveMeasurements
    }
}

public enum DiagnosticSeverity: String, Equatable, Codable, Sendable {
    case warning
    case formatPrompt
}

public struct DiagnosticFeedback: Equatable, Codable, Sendable {
    public let message: String
    public let severity: DiagnosticSeverity
    public let countsAsAttempt: Bool

    public init(
        message: String,
        severity: DiagnosticSeverity = .warning,
        countsAsAttempt: Bool = true
    ) {
        self.message = message
        self.severity = severity
        self.countsAsAttempt = countsAsAttempt
    }
}

public struct SubmissionOutcome: Equatable, Sendable {
    public let isAccepted: Bool
    public let countsAsAttempt: Bool
    public let feedback: DiagnosticFeedback?
    public let advanceToNextStage: Bool
    public let completedChallenge: Bool
    public let resolvedSolution: CircuitSolution?
    public let customWorkedSolution: WorkedSolution?

    public init(
        isAccepted: Bool,
        countsAsAttempt: Bool,
        feedback: DiagnosticFeedback? = nil,
        advanceToNextStage: Bool = false,
        completedChallenge: Bool = false,
        resolvedSolution: CircuitSolution? = nil,
        customWorkedSolution: WorkedSolution? = nil
    ) {
        self.isAccepted = isAccepted
        self.countsAsAttempt = countsAsAttempt
        self.feedback = feedback
        self.advanceToNextStage = advanceToNextStage
        self.completedChallenge = completedChallenge
        self.resolvedSolution = resolvedSolution
        self.customWorkedSolution = customWorkedSolution
    }
}
