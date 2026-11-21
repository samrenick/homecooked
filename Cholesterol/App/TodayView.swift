import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \FoodEntry.date, order: .reverse) private var entries: [FoodEntry]
    @AppStorage(Limits.satFatKey) private var satFatLimit = Limits.satFatDefault
    @AppStorage(Limits.cholesterolKey) private var cholesterolLimit = Limits.cholesterolDefault
    @AppStorage(Limits.fiberKey) private var fiberGoal = Limits.fiberDefault

    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var adding = UserDefaults.standard.bool(forKey: "showAdd")
    @State private var showingSettings = false
    @State private var editing: FoodEntry?

    private var cal: Calendar { .current }
    private var isToday: Bool { cal.isDateInToday(day) }

    private func entries(on d: Date) -> [FoodEntry] {
        entries.filter { cal.isDate($0.date, inSameDayAs: d) }
    }

    var body: some View {
        NavigationStack {
            let todays = entries(on: day)
            let totals = DayTotals(todays)
            List {
                Section {
                    WeekStrip(day: $day, statusFor: { DayTotals(entries(on: $0)).status(satFatLimit: satFatLimit, cholesterolLimit: cholesterolLimit) })
                        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                    Summary(totals: totals, satFatLimit: satFatLimit, cholesterolLimit: cholesterolLimit, fiberGoal: fiberGoal)
                }

                Section {
                    if todays.isEmpty {
                        Button { adding = true } label: {
                            Label(isToday ? "Add what you've eaten" : "Add food to this day", systemImage: "plus.circle.fill")
                        }
                    }
                    ForEach(todays) { e in
                        Button { editing = e } label: { EntryRow(entry: e) }
                            .tint(.primary)
                    }
                    .onDelete { offsets in
                        for i in offsets { context.delete(todays[i]) }
                    }
                } header: {
                    if !todays.isEmpty { Text("\(todays.count) item\(todays.count == 1 ? "" : "s")") }
                }

                Section {
                    Text("Numbers are rough estimates to show the trend, not medical advice. Saturated fat raises LDL (\"bad\") cholesterol more than anything else you eat; fiber helps lower it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(isToday ? "Today" : day.formatted(.dateTime.weekday(.wide).month().day()))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                }
                if !isToday {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Today") { day = cal.startOfDay(for: .now) }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button { adding = true } label: {
                    Label("Add Food", systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .sheet(isPresented: $adding) { AddFoodView(day: day) }
            .sheet(item: $editing) { EntryEditor(entry: $0) }
            .sheet(isPresented: $showingSettings) { LimitsView() }
        }
    }
}

// MARK: - Summary

struct Summary: View {
    let totals: DayTotals
    let satFatLimit: Double
    let cholesterolLimit: Double
    let fiberGoal: Double

    var body: some View {
        let status = totals.status(satFatLimit: satFatLimit, cholesterolLimit: cholesterolLimit)
        let left = satFatLimit - totals.satFat
        HStack(spacing: 20) {
            Ring(fraction: totals.satFat / satFatLimit, color: status == .empty ? .green : status.color) {
                VStack(spacing: 0) {
                    Text(totals.satFat.trimmed).font(.title.weight(.bold).monospacedDigit())
                    Text("of \(satFatLimit.trimmed) g").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 104, height: 104)

            VStack(alignment: .leading, spacing: 8) {
                Text(status.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(status.color)
                Text(left >= 0 ? "\(left.trimmed) g saturated fat left" : "\((-left).trimmed) g over on saturated fat")
                    .font(.subheadline)
                Bar(label: "Cholesterol", value: totals.cholesterol, goal: cholesterolLimit, unit: "mg", higherIsBetter: false)
                Bar(label: "Fiber", value: totals.fiber, goal: fiberGoal, unit: "g", higherIsBetter: true)
            }
        }
        .padding(.vertical, 6)
    }
}

struct Ring<Label: View>: View {
    let fraction: Double
    let color: Color
    @ViewBuilder let label: Label

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 12)
            Circle()
                .trim(from: 0, to: min(fraction, 1))
                .stroke(color, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring, value: fraction)
            label
        }
        .accessibilityElement(children: .combine)
    }
}

struct Bar: View {
    let label: String
    let value: Double
    let goal: Double
    let unit: String
    let higherIsBetter: Bool

    var body: some View {
        let f = value / goal
        let color: Color = higherIsBetter ? (f >= 1 ? .green : .teal) : (f > 1 ? .red : f > 0.75 ? .orange : .green)
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                Spacer()
                Text("\(Int(value.rounded())) / \(Int(goal)) \(unit)").monospacedDigit().foregroundStyle(.secondary)
            }
            .font(.caption)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(color).frame(width: g.size.width * min(f, 1))
                }
            }
            .frame(height: 6)
        }
    }
}

// MARK: - Week strip

struct WeekStrip: View {
    @Binding var day: Date
    let statusFor: (Date) -> DayStatus

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let days = (0..<7).reversed().map { cal.date(byAdding: .day, value: -$0, to: today)! }
        HStack(spacing: 0) {
            ForEach(days, id: \.self) { d in
                let selected = cal.isDate(d, inSameDayAs: day)
                let status = statusFor(d)
                Button { day = d } label: {
                    VStack(spacing: 4) {
                        Text(d.formatted(.dateTime.weekday(.narrow)))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        ZStack {
                            Circle().fill(status == .empty ? Color.secondary.opacity(0.15) : status.color.opacity(0.85))
                            Text(d.formatted(.dateTime.day()))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(status == .empty ? Color.primary : .white)
                        }
                        .frame(width: 32, height: 32)
                        .overlay(Circle().stroke(selected ? Color.primary : .clear, lineWidth: 2).padding(-3))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Rows & editing

struct EntryRow: View {
    let entry: FoodEntry

    var body: some View {
        HStack(spacing: 12) {
            Text(entry.emoji).font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.servings == 1 ? entry.name : "\(entry.name) × \(entry.servings.trimmed)")
                Text(entry.date.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(entry.totalSatFat.trimmed) g")
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(FatLevel(entry.totalSatFat).color)
                Text("sat fat").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

/// Color coding for a single item's saturated fat.
enum FatLevel {
    case low, medium, high
    init(_ g: Double) { self = g < 3 ? .low : g < 8 ? .medium : .high }
    var color: Color {
        switch self {
        case .low: .green
        case .medium: .orange
        case .high: .red
        }
    }
}

struct EntryEditor: View {
    @Bindable var entry: FoodEntry
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text(entry.emoji).font(.largeTitle)
                        TextField("Name", text: $entry.name).font(.title3)
                    }
                }
                Section("How much") {
                    Stepper("\(entry.servings.trimmed) serving\(entry.servings == 1 ? "" : "s")",
                            value: $entry.servings, in: 0.5...20, step: 0.5)
                    DatePicker("Time", selection: $entry.date)
                }
                Section {
                    LabeledContent("Saturated fat", value: "\(entry.totalSatFat.trimmed) g")
                    LabeledContent("Cholesterol", value: "\(Int(entry.totalCholesterol)) mg")
                    LabeledContent("Fiber", value: "\(entry.totalFiber.trimmed) g")
                }
                Section {
                    Button("Delete", role: .destructive) {
                        context.delete(entry)
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct LimitsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Limits.satFatKey) private var satFatLimit = Limits.satFatDefault
    @AppStorage(Limits.cholesterolKey) private var cholesterolLimit = Limits.cholesterolDefault
    @AppStorage(Limits.fiberKey) private var fiberGoal = Limits.fiberDefault

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Saturated fat: \(Int(satFatLimit)) g", value: $satFatLimit, in: 5...40)
                } footer: {
                    Text("The American Heart Association suggests about 13 g/day (on a 2,000 calorie diet) for people working on their cholesterol.")
                }
                Section {
                    Stepper("Cholesterol: \(Int(cholesterolLimit)) mg", value: $cholesterolLimit, in: 100...600, step: 50)
                } footer: {
                    Text("Food cholesterol matters less than saturated fat for most people, but eggs, shrimp, and organ meats add up.")
                }
                Section {
                    Stepper("Fiber goal: \(Int(fiberGoal)) g", value: $fiberGoal, in: 10...50, step: 5)
                } footer: {
                    Text("Fiber, especially from oats, beans, fruit, and veg, helps lower LDL.")
                }
            }
            .navigationTitle("Daily Limits")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
