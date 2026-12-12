import Foundation

public enum FloorCatalog {
    public static let descriptors: [FloorDescriptor] = {
        let prototypeSpecs: [(Int, String, String, ChallengeMode, Bool)] = [
            (1, "OHM'S LAW", "Ohm's Law", .tuning, true),
            (2, "SERIES CIRCUITS", "Series Circuits", .analysis, false),
            (3, "PARALLEL CIRCUITS", "Parallel Circuits", .analysis, false),
            (4, "ELECTRICAL POWER", "Electrical Power", .tuning, false),
            (5, "VOLTAGE DIVIDER", "Voltage Divider", .tuning, false),
            (6, "KIRCHHOFF'S CURRENT LAW", "KCL", .analysis, false),
            (7, "KIRCHHOFF'S VOLTAGE LAW", "KVL", .analysis, false),
            (8, "MIXED CIRCUITS", "Mixed Circuits", .analysis, false),
            (9, "CIRCUIT REPAIR", "Circuit Repair", .repair, false),
            (10, "RESTORE THE WORKSHOP", "Restore the Workshop", .multiStage, false)
        ]

        var result = prototypeSpecs.map { id, title, topic, mode, available in
            FloorDescriptor(
                floorID: id,
                title: title,
                topic: topic,
                mode: mode,
                isImplementedInPrototype: true,
                isAvailableInCurrentBuild: available,
                engineDomain: .dcCircuits
            )
        }

        for id in 11...ProgressionState.totalTowerFloors {
            result.append(
                FloorDescriptor(
                    floorID: id,
                    title: "SECTOR \(String(format: "%02d", id))",
                    topic: "Future Expansion",
                    mode: .analysis,
                    isImplementedInPrototype: false,
                    isAvailableInCurrentBuild: false,
                    engineDomain: .futureReserved
                )
            )
        }
        return result
    }()

    public static func descriptor(for floorID: Int) -> FloorDescriptor? {
        guard floorID >= 1 && floorID <= descriptors.count else { return nil }
        return descriptors[floorID - 1]
    }
}
