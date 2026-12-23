import Foundation

public struct ScaleLabel: Codable, Identifiable, Equatable {
    public var id: UUID
    public var value: Int
    public var text: String

    public init(id: UUID = UUID(), value: Int, text: String) {
        self.id = id
        self.value = min(100, max(0, value))
        self.text = text
    }
}

public struct Scale: Codable, Identifiable, Equatable {
    public var id: UUID
    public var name: String
    public var value: Int
    public var labels: [ScaleLabel]

    public init(id: UUID = UUID(), name: String, value: Int = 50, labels: [ScaleLabel] = []) {
        self.id = id
        self.name = name
        self.value = min(100, max(0, value))
        self.labels = labels
    }

    public var sortedLabels: [ScaleLabel] {
        labels.sorted { $0.value < $1.value }
    }

    public static let energy = Scale(
        name: "Energy",
        labels: [
            ScaleLabel(value: 0, text: "Tired"),
            ScaleLabel(value: 50, text: "Somewhere in between"),
            ScaleLabel(value: 100, text: "Energetic")
        ]
    )
}
