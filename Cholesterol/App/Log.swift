import Foundation
import SwiftData
import SwiftUI

/// One thing eaten. Per-serving numbers are copied in, so edits to the food list never rewrite history
/// and made-up foods work the same as built-in ones.
@Model
final class FoodEntry {
    var date: Date = Date.now
    var name: String = ""
    var emoji: String = "🍽️"
    var satFat: Double = 0
    var cholesterol: Double = 0
    var fiber: Double = 0
    var servings: Double = 1

    init(date: Date = .now, name: String, emoji: String, satFat: Double, cholesterol: Double, fiber: Double, servings: Double = 1) {
        self.date = date
        self.name = name
        self.emoji = emoji
        self.satFat = satFat
        self.cholesterol = cholesterol
        self.fiber = fiber
        self.servings = servings
    }

    convenience init(_ food: Food, servings: Double = 1, date: Date = .now) {
        self.init(date: date, name: food.name, emoji: food.emoji, satFat: food.satFat,
                  cholesterol: food.cholesterol, fiber: food.fiber, servings: servings)
    }

    var totalSatFat: Double { satFat * servings }
    var totalCholesterol: Double { cholesterol * servings }
    var totalFiber: Double { fiber * servings }
}

enum Limits {
    static let satFatKey = "satFatLimit"
    static let cholesterolKey = "cholesterolLimit"
    static let fiberKey = "fiberGoal"
    static let satFatDefault = 13.0       // AHA: ~6% of calories on a 2,000 kcal diet
    static let cholesterolDefault = 300.0
    static let fiberDefault = 25.0
}

struct DayTotals {
    var satFat = 0.0
    var cholesterol = 0.0
    var fiber = 0.0
    var count = 0

    init(_ entries: [FoodEntry]) {
        for e in entries {
            satFat += e.totalSatFat
            cholesterol += e.totalCholesterol
            fiber += e.totalFiber
        }
        count = entries.count
    }

    func status(satFatLimit: Double, cholesterolLimit: Double) -> DayStatus {
        if count == 0 { return .empty }
        let worst = max(satFat / satFatLimit, cholesterol / cholesterolLimit)
        return worst > 1 ? .over : worst > 0.75 ? .close : .good
    }
}

enum DayStatus {
    case empty, good, close, over

    var title: String {
        switch self {
        case .empty: "Nothing logged yet"
        case .good: "On track"
        case .close: "Getting close"
        case .over: "Over today"
        }
    }

    var color: Color {
        switch self {
        case .empty: .secondary
        case .good: .green
        case .close: .orange
        case .over: .red
        }
    }
}

extension Double {
    /// "1", "1.5", "0.5" — no trailing zeros.
    var trimmed: String { formatted(.number.precision(.fractionLength(0...1))) }
}
