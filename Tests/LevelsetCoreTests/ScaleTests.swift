import XCTest
@testable import LevelsetCore

final class ScaleTests: XCTestCase {
    func testValuesStayWithinScaleWhenCreated() {
        XCTAssertEqual(Scale(name: "Test", value: -1).value, 0)
        XCTAssertEqual(Scale(name: "Test", value: 101).value, 100)
        XCTAssertEqual(ScaleLabel(value: 101, text: "High").value, 100)
        XCTAssertEqual(ScaleLabel(value: -1, text: "Low").value, 0)
    }

    func testLabelsAreSortedWithoutChangingTheirIdentity() {
        let high = ScaleLabel(value: 100, text: "High")
        let low = ScaleLabel(value: 0, text: "Low")
        let scale = Scale(name: "Test", labels: [high, low])
        XCTAssertEqual(scale.sortedLabels, [low, high])
        XCTAssertEqual(scale.labels, [high, low])
    }

    func testScaleRoundTrips() throws {
        let scale = Scale.energy
        XCTAssertEqual(try JSONDecoder().decode(Scale.self, from: JSONEncoder().encode(scale)), scale)
    }
}
