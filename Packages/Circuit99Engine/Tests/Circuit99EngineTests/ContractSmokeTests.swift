import XCTest
@testable import Circuit99Engine

final class ContractSmokeTests: XCTestCase {
    func testFloorCatalogContainsAllNinetyNineFloors() {
        XCTAssertEqual(FloorCatalog.descriptors.count, 99)
        XCTAssertEqual(FloorCatalog.descriptor(for: 1)?.isAvailableInCurrentBuild, true)
        XCTAssertEqual(FloorCatalog.descriptor(for: 8)?.isAvailableInCurrentBuild, true)
        XCTAssertEqual(FloorCatalog.descriptor(for: 9)?.isAvailableInCurrentBuild, false)
        XCTAssertEqual(FloorCatalog.descriptor(for: 11)?.isImplementedInPrototype, false)
    }
}
