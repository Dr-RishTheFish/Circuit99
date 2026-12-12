import Foundation

public struct SchematicPoint: Equatable, Codable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public enum ComponentOrientation: String, Equatable, Codable, Sendable {
    case horizontal
    case vertical
}

public enum LabelAnchor: String, Equatable, Codable, Sendable {
    case top
    case bottom
    case left
    case right
}

public enum ArrowDirection: String, Equatable, Codable, Sendable {
    case forward
    case reverse
}

public struct WireSegment: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let points: [SchematicPoint]
    public let associatedComponentID: ComponentID?
    public let branchGroupID: String?

    public init(
        id: String,
        points: [SchematicPoint],
        associatedComponentID: ComponentID? = nil,
        branchGroupID: String? = nil
    ) {
        self.id = id
        self.points = points
        self.associatedComponentID = associatedComponentID
        self.branchGroupID = branchGroupID
    }
}

public struct ComponentLayout: Equatable, Codable, Sendable {
    public let center: SchematicPoint
    public let span: Double
    public let orientation: ComponentOrientation
    public let labelAnchor: LabelAnchor
    public let showPolarityMarkers: Bool
    public let showCurrentArrow: Bool
    public let currentArrowDirection: ArrowDirection?
    public let branchGroupID: String?
    public let showUnknownBadge: Bool
    public let hideNominalValue: Bool
    public let displayValueOverride: String?

    public init(
        center: SchematicPoint,
        span: Double = 0.28,
        orientation: ComponentOrientation,
        labelAnchor: LabelAnchor,
        showPolarityMarkers: Bool = false,
        showCurrentArrow: Bool = false,
        currentArrowDirection: ArrowDirection? = nil,
        branchGroupID: String? = nil,
        showUnknownBadge: Bool = false,
        hideNominalValue: Bool = false,
        displayValueOverride: String? = nil
    ) {
        self.center = center
        self.span = span
        self.orientation = orientation
        self.labelAnchor = labelAnchor
        self.showPolarityMarkers = showPolarityMarkers
        self.showCurrentArrow = showCurrentArrow
        self.currentArrowDirection = currentArrowDirection
        self.branchGroupID = branchGroupID
        self.showUnknownBadge = showUnknownBadge
        self.hideNominalValue = hideNominalValue
        self.displayValueOverride = displayValueOverride
    }
}

public enum AnnotationStyle: String, Equatable, Codable, Sendable {
    case nodeLabel
    case targetBadge
    case polarityPlus
    case polarityMinus
}

public struct SchematicAnnotation: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let text: String
    public let position: SchematicPoint
    public let style: AnnotationStyle

    public init(
        id: String,
        text: String,
        position: SchematicPoint,
        style: AnnotationStyle
    ) {
        self.id = id
        self.text = text
        self.position = position
        self.style = style
    }
}

public struct CircuitPresentation: Equatable, Codable, Sendable {
    public let nodePositions: [NodeID: SchematicPoint]
    public let wireSegments: [WireSegment]
    public let componentLayouts: [ComponentID: ComponentLayout]
    public let junctionPoints: [SchematicPoint]
    public let annotations: [SchematicAnnotation]

    public init(
        nodePositions: [NodeID: SchematicPoint],
        wireSegments: [WireSegment],
        componentLayouts: [ComponentID: ComponentLayout],
        junctionPoints: [SchematicPoint] = [],
        annotations: [SchematicAnnotation] = []
    ) {
        self.nodePositions = nodePositions
        self.wireSegments = wireSegments
        self.componentLayouts = componentLayouts
        self.junctionPoints = junctionPoints
        self.annotations = annotations
    }
}
