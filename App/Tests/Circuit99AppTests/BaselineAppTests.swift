import XCTest
@testable import Circuit99
import Circuit99Engine

final class BaselineAppTests: XCTestCase {
    func testEnginePackageLinked() {
        XCTAssertEqual(FloorCatalog.descriptors.count, 99)
    }
}
