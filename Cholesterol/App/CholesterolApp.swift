import SwiftData
import SwiftUI

@main
struct CholesterolApp: App {
    @AppStorage("tab") private var tab = 0
    /// One shared speech model for both tabs, so it's only loaded into memory once.
    @StateObject private var transcriber = Transcriber()

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                TodayView()
                    .tabItem { Label("Today", systemImage: "heart.text.square") }
                    .tag(0)
                DictateView()
                    .tabItem { Label("Dictate", systemImage: "mic") }
                    .tag(1)
            }
            .environmentObject(transcriber)
        }
        .modelContainer(Self.container)
    }

    static let container: ModelContainer = {
        let container = try! ModelContainer(for: FoodEntry.self)
        #if DEBUG
        // `-demo YES` fills a week of sample meals for screenshots.
        if UserDefaults.standard.bool(forKey: "demo") { DemoData.load(into: container.mainContext) }
        #endif
        return container
    }()
}

#if DEBUG
enum DemoData {
    @MainActor static func load(into context: ModelContext) {
        try? context.delete(model: FoodEntry.self)
        let cal = Calendar.current
        let byName = Dictionary(uniqueKeysWithValues: Food.all.map { ($0.name, $0) })
        let days: [[(String, Double, Int)]] = [
            [("Oatmeal", 1, 8), ("Black coffee", 1, 8), ("Latte", 1, 10), ("Turkey sandwich", 1, 12), ("Fruit", 1, 15)],
            [("Egg", 2, 8), ("Bacon", 1, 8), ("Toast with butter", 1, 8)],
            [("Greek yogurt", 1, 8), ("Burrito", 1, 13), ("Salmon", 1, 19), ("Vegetables", 1, 19)],
            [("Cheeseburger", 1, 12), ("French fries", 1, 12), ("Pepperoni pizza", 2, 19), ("Ice cream", 1, 21)],
            [("Oatmeal", 1, 8), ("Chicken salad", 1, 12), ("Pasta with marinara", 1, 19)],
            [("Cereal with milk", 1, 8), ("Grilled chicken", 1, 13), ("Brown rice", 1, 13), ("Cookie", 1, 15)],
            [("Oatmeal", 1, 7), ("Fruit", 1, 7), ("Coffee with cream", 1, 8), ("Cheese pizza", 1, 12), ("Nuts", 1, 15)],
        ]
        for (i, meals) in days.enumerated() {
            let day = cal.date(byAdding: .day, value: i - 6, to: cal.startOfDay(for: .now))!
            for (name, servings, hour) in meals {
                guard let food = byName[name] else { continue }
                let date = cal.date(bySettingHour: hour, minute: 15, second: 0, of: day)!
                if date <= .now { context.insert(FoodEntry(food, servings: servings, date: date)) }
            }
        }
    }
}
#endif
