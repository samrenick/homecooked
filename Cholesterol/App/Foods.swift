import Foundation

/// A built-in food with rough per-serving numbers (USDA / typical restaurant values, rounded).
/// These are intentionally approximate — the goal is "am I roughly on track", not a lab report.
struct Food: Identifiable, Hashable {
    let emoji: String
    let name: String
    let serving: String
    let satFat: Double      // g
    let cholesterol: Double // mg
    let fiber: Double       // g
    let category: Category
    /// Extra words people say for this food (lowercase). The name is always matched too.
    var aliases: [String] = []

    var id: String { name }

    enum Category: String, CaseIterable, Identifiable {
        case breakfast = "Breakfast"
        case meals = "Meals"
        case sides = "Snacks & Sides"
        case sweets = "Sweets"
        case drinks = "Drinks"
        case extras = "Add-ons"
        var id: String { rawValue }
    }

    /// Words this food can be recognised by in speech or search.
    var terms: [String] { [name.lowercased()] + aliases }
}

extension Food {
    static let all: [Food] = [
        // Breakfast
        Food(emoji: "🥚", name: "Egg", serving: "1 large", satFat: 1.6, cholesterol: 186, fiber: 0, category: .breakfast, aliases: ["eggs", "fried egg", "scrambled eggs", "boiled egg", "omelet", "omelette"]),
        Food(emoji: "🥚", name: "Egg whites", serving: "3 whites", satFat: 0, cholesterol: 0, fiber: 0, category: .breakfast, aliases: ["egg white", "egg white omelet", "egg white omelette", "egg whites omelet"]),
        Food(emoji: "🥓", name: "Bacon", serving: "3 slices", satFat: 3.3, cholesterol: 30, fiber: 0, category: .breakfast),
        Food(emoji: "🌭", name: "Sausage", serving: "2 links", satFat: 5, cholesterol: 35, fiber: 0, category: .breakfast, aliases: ["sausages", "sausage links", "sausage patty"]),
        Food(emoji: "🥞", name: "Pancakes", serving: "3 with butter", satFat: 4, cholesterol: 60, fiber: 1.5, category: .breakfast, aliases: ["pancake", "waffle", "waffles", "french toast"]),
        Food(emoji: "🥣", name: "Oatmeal", serving: "1 cup", satFat: 0.5, cholesterol: 0, fiber: 4, category: .breakfast, aliases: ["oats", "porridge", "overnight oats"]),
        Food(emoji: "🥣", name: "Cereal with milk", serving: "1 bowl", satFat: 1.5, cholesterol: 10, fiber: 3, category: .breakfast, aliases: ["cereal", "granola"]),
        Food(emoji: "🥛", name: "Greek yogurt", serving: "1 cup, nonfat", satFat: 0.2, cholesterol: 10, fiber: 0, category: .breakfast, aliases: ["yogurt", "yoghurt"]),
        Food(emoji: "🥯", name: "Bagel with cream cheese", serving: "1", satFat: 6, cholesterol: 30, fiber: 2, category: .breakfast, aliases: ["bagel"]),
        Food(emoji: "🍞", name: "Toast with butter", serving: "2 slices", satFat: 7.5, cholesterol: 30, fiber: 2, category: .breakfast, aliases: ["buttered toast"]),
        Food(emoji: "🥪", name: "Breakfast sandwich", serving: "egg, cheese, sausage", satFat: 12, cholesterol: 250, fiber: 1, category: .breakfast, aliases: ["egg mcmuffin", "mcmuffin", "breakfast burrito"]),
        Food(emoji: "🥐", name: "Croissant", serving: "1", satFat: 6.6, cholesterol: 38, fiber: 1.5, category: .breakfast, aliases: ["croissants"]),
        Food(emoji: "🍩", name: "Donut", serving: "1", satFat: 5, cholesterol: 15, fiber: 1, category: .breakfast, aliases: ["doughnut", "donuts", "doughnuts"]),
        Food(emoji: "🧁", name: "Muffin", serving: "1", satFat: 3, cholesterol: 40, fiber: 1.5, category: .breakfast, aliases: ["muffins"]),
        Food(emoji: "🥑", name: "Avocado toast", serving: "1 slice", satFat: 2.5, cholesterol: 0, fiber: 7, category: .breakfast),

        // Meals
        Food(emoji: "🍔", name: "Cheeseburger", serving: "1", satFat: 13, cholesterol: 95, fiber: 2, category: .meals, aliases: ["cheeseburgers", "big mac", "whopper", "quarter pounder"]),
        Food(emoji: "🍔", name: "Hamburger", serving: "1", satFat: 8, cholesterol: 70, fiber: 2, category: .meals, aliases: ["burger", "burgers", "hamburgers"]),
        Food(emoji: "🌱", name: "Veggie burger", serving: "1", satFat: 1, cholesterol: 0, fiber: 5, category: .meals, aliases: ["impossible burger", "beyond burger", "black bean burger"]),
        Food(emoji: "🥩", name: "Steak", serving: "8 oz", satFat: 16, cholesterol: 180, fiber: 0, category: .meals, aliases: ["ribeye", "beef", "prime rib", "brisket"]),
        Food(emoji: "🥩", name: "Lean steak", serving: "6 oz sirloin", satFat: 4.5, cholesterol: 150, fiber: 0, category: .meals, aliases: ["sirloin", "filet", "filet mignon", "flank steak"]),
        Food(emoji: "🍗", name: "Grilled chicken", serving: "1 breast", satFat: 1, cholesterol: 100, fiber: 0, category: .meals, aliases: ["chicken breast", "chicken", "rotisserie chicken", "turkey"]),
        Food(emoji: "🍗", name: "Fried chicken", serving: "2 pieces", satFat: 7, cholesterol: 150, fiber: 1, category: .meals, aliases: ["chicken wings", "wings", "chicken tenders", "tenders"]),
        Food(emoji: "🍗", name: "Chicken nuggets", serving: "10", satFat: 4, cholesterol: 65, fiber: 1, category: .meals, aliases: ["nuggets"]),
        Food(emoji: "🥪", name: "Turkey sandwich", serving: "1", satFat: 2, cholesterol: 45, fiber: 3, category: .meals, aliases: ["sandwich", "sub", "chicken sandwich"]),
        Food(emoji: "🥪", name: "Ham and cheese sandwich", serving: "1", satFat: 7, cholesterol: 60, fiber: 2, category: .meals, aliases: ["ham sandwich", "deli sandwich", "italian sub"]),
        Food(emoji: "🧀", name: "Grilled cheese", serving: "1", satFat: 10, cholesterol: 40, fiber: 2, category: .meals),
        Food(emoji: "🥓", name: "BLT", serving: "1", satFat: 6, cholesterol: 35, fiber: 2, category: .meals),
        Food(emoji: "🌭", name: "Hot dog", serving: "1", satFat: 6, cholesterol: 30, fiber: 1, category: .meals, aliases: ["hot dogs", "hotdog", "bratwurst", "brat"]),
        Food(emoji: "🍕", name: "Cheese pizza", serving: "1 slice", satFat: 4.5, cholesterol: 20, fiber: 2, category: .meals, aliases: ["pizza", "slice of pizza", "slices of pizza"]),
        Food(emoji: "🍕", name: "Pepperoni pizza", serving: "1 slice", satFat: 5.5, cholesterol: 30, fiber: 2, category: .meals, aliases: ["meat pizza", "sausage pizza"]),
        Food(emoji: "🌮", name: "Tacos", serving: "2 beef", satFat: 7, cholesterol: 60, fiber: 4, category: .meals, aliases: ["taco", "beef tacos"]),
        Food(emoji: "🌯", name: "Burrito", serving: "1 beef & cheese", satFat: 12, cholesterol: 70, fiber: 8, category: .meals, aliases: ["burritos", "burrito bowl", "chipotle"]),
        Food(emoji: "🐟", name: "Salmon", serving: "6 oz", satFat: 2, cholesterol: 100, fiber: 0, category: .meals, aliases: ["fish", "tuna steak", "cod", "tilapia"]),
        Food(emoji: "🐟", name: "Tuna sandwich", serving: "1", satFat: 3, cholesterol: 40, fiber: 2, category: .meals, aliases: ["tuna salad", "tuna"]),
        Food(emoji: "🍤", name: "Shrimp", serving: "6 oz", satFat: 0.4, cholesterol: 320, fiber: 0, category: .meals, aliases: ["prawns", "shrimps"]),
        Food(emoji: "🍝", name: "Pasta with marinara", serving: "1 plate", satFat: 1, cholesterol: 0, fiber: 6, category: .meals, aliases: ["pasta", "spaghetti", "noodles"]),
        Food(emoji: "🍝", name: "Spaghetti and meatballs", serving: "1 plate", satFat: 8, cholesterol: 80, fiber: 7, category: .meals, aliases: ["meatballs", "bolognese", "meat sauce"]),
        Food(emoji: "🍝", name: "Fettuccine alfredo", serving: "1 plate", satFat: 20, cholesterol: 120, fiber: 3, category: .meals, aliases: ["alfredo", "carbonara", "cream pasta"]),
        Food(emoji: "🧀", name: "Mac and cheese", serving: "1 cup", satFat: 9, cholesterol: 40, fiber: 1.5, category: .meals, aliases: ["macaroni and cheese", "mac n cheese", "mac & cheese"]),
        Food(emoji: "🍲", name: "Lasagna", serving: "1 piece", satFat: 10, cholesterol: 80, fiber: 3, category: .meals),
        Food(emoji: "🍚", name: "Fried rice", serving: "1 cup", satFat: 2, cholesterol: 100, fiber: 2, category: .meals),
        Food(emoji: "🥘", name: "Stir-fry", serving: "chicken & veg", satFat: 2, cholesterol: 70, fiber: 4, category: .meals, aliases: ["stir fry", "chinese food", "teriyaki"]),
        Food(emoji: "🍣", name: "Sushi", serving: "1 roll", satFat: 0.5, cholesterol: 15, fiber: 2, category: .meals, aliases: ["sushi roll", "sushi rolls", "poke", "poke bowl"]),
        Food(emoji: "🌶️", name: "Chili", serving: "1 cup, beef & beans", satFat: 4, cholesterol: 40, fiber: 8, category: .meals),
        Food(emoji: "🐖", name: "Pork chop", serving: "1", satFat: 3, cholesterol: 80, fiber: 0, category: .meals, aliases: ["pork", "pork tenderloin", "pulled pork"]),
        Food(emoji: "🍖", name: "Ribs", serving: "half rack", satFat: 25, cholesterol: 200, fiber: 0, category: .meals, aliases: ["bbq ribs", "barbecue ribs"]),
        Food(emoji: "🥗", name: "Side salad", serving: "with dressing", satFat: 1, cholesterol: 0, fiber: 3, category: .meals, aliases: ["salad", "green salad", "garden salad"]),
        Food(emoji: "🥗", name: "Caesar salad", serving: "1 bowl", satFat: 5, cholesterol: 30, fiber: 3, category: .meals),
        Food(emoji: "🥗", name: "Chicken salad", serving: "big bowl", satFat: 3, cholesterol: 80, fiber: 5, category: .meals, aliases: ["cobb salad", "grilled chicken salad"]),
        Food(emoji: "🍜", name: "Bean or lentil soup", serving: "1 bowl", satFat: 0.5, cholesterol: 0, fiber: 9, category: .meals, aliases: ["lentil soup", "bean soup", "soup", "minestrone", "dal"]),
        Food(emoji: "🧈", name: "Tofu", serving: "half block", satFat: 1, cholesterol: 0, fiber: 2, category: .meals, aliases: ["tempeh", "edamame"]),

        // Snacks & sides
        Food(emoji: "🍟", name: "French fries", serving: "medium", satFat: 2.5, cholesterol: 0, fiber: 4, category: .sides, aliases: ["fries", "chips and fries", "tater tots"]),
        Food(emoji: "🥔", name: "Potato chips", serving: "1 small bag", satFat: 1.5, cholesterol: 0, fiber: 1, category: .sides, aliases: ["chips", "crisps", "doritos", "tortilla chips"]),
        Food(emoji: "🥜", name: "Nuts", serving: "handful", satFat: 1, cholesterol: 0, fiber: 3.5, category: .sides, aliases: ["almonds", "walnuts", "peanuts", "cashews", "pistachios", "trail mix"]),
        Food(emoji: "🥜", name: "Peanut butter", serving: "2 tbsp", satFat: 3, cholesterol: 0, fiber: 2, category: .sides, aliases: ["pb&j", "pbj", "peanut butter sandwich", "almond butter"]),
        Food(emoji: "🧀", name: "Cheese", serving: "1 oz slice", satFat: 5.3, cholesterol: 28, fiber: 0, category: .sides, aliases: ["cheddar", "string cheese", "slice of cheese", "swiss"]),
        Food(emoji: "🧀", name: "Crackers and cheese", serving: "small plate", satFat: 6, cholesterol: 30, fiber: 1, category: .sides, aliases: ["cheese and crackers", "charcuterie"]),
        Food(emoji: "🍿", name: "Popcorn", serving: "3 cups, light", satFat: 0.5, cholesterol: 0, fiber: 3.5, category: .sides),
        Food(emoji: "🍿", name: "Movie popcorn", serving: "medium, buttered", satFat: 15, cholesterol: 0, fiber: 8, category: .sides, aliases: ["buttered popcorn"]),
        Food(emoji: "🍎", name: "Fruit", serving: "1 piece or cup", satFat: 0, cholesterol: 0, fiber: 4, category: .sides, aliases: ["apple", "apples", "banana", "bananas", "orange", "oranges", "pear", "berries", "strawberries", "blueberries", "grapes", "peach"]),
        Food(emoji: "🥦", name: "Vegetables", serving: "1 cup", satFat: 0, cholesterol: 0, fiber: 4, category: .sides, aliases: ["veggies", "broccoli", "carrots", "green beans", "spinach", "veg"]),
        Food(emoji: "🫘", name: "Beans", serving: "half cup", satFat: 0, cholesterol: 0, fiber: 7, category: .sides, aliases: ["black beans", "chickpeas", "lentils", "refried beans"]),
        Food(emoji: "🫛", name: "Hummus and veggies", serving: "snack plate", satFat: 1, cholesterol: 0, fiber: 4, category: .sides, aliases: ["hummus"]),
        Food(emoji: "🥑", name: "Avocado", serving: "half", satFat: 1.5, cholesterol: 0, fiber: 5, category: .sides, aliases: ["guacamole", "guac"]),
        Food(emoji: "🍫", name: "Granola bar", serving: "1", satFat: 1.5, cholesterol: 0, fiber: 2, category: .sides, aliases: ["protein bar", "cliff bar", "clif bar", "kind bar"]),
        Food(emoji: "🍚", name: "Rice", serving: "1 cup", satFat: 0.1, cholesterol: 0, fiber: 0.6, category: .sides, aliases: ["white rice"]),
        Food(emoji: "🍚", name: "Brown rice", serving: "1 cup", satFat: 0.4, cholesterol: 0, fiber: 3.5, category: .sides, aliases: ["quinoa"]),
        Food(emoji: "🍞", name: "Bread", serving: "1 slice", satFat: 0.2, cholesterol: 0, fiber: 2, category: .sides, aliases: ["toast", "roll", "dinner roll"]),
        Food(emoji: "🥔", name: "Mashed potatoes", serving: "1 cup", satFat: 4, cholesterol: 20, fiber: 3, category: .sides, aliases: ["baked potato", "loaded potato"]),

        // Sweets
        Food(emoji: "🍨", name: "Ice cream", serving: "1 cup", satFat: 9, cholesterol: 60, fiber: 1, category: .sweets, aliases: ["gelato", "frozen custard", "sundae"]),
        Food(emoji: "🍪", name: "Cookie", serving: "1 large", satFat: 4, cholesterol: 20, fiber: 1, category: .sweets, aliases: ["cookies"]),
        Food(emoji: "🍰", name: "Cake", serving: "1 slice", satFat: 6, cholesterol: 50, fiber: 1, category: .sweets, aliases: ["cupcake", "birthday cake"]),
        Food(emoji: "🍰", name: "Cheesecake", serving: "1 slice", satFat: 15, cholesterol: 90, fiber: 0.5, category: .sweets),
        Food(emoji: "🥧", name: "Pie", serving: "1 slice", satFat: 6, cholesterol: 10, fiber: 2, category: .sweets, aliases: ["apple pie", "pumpkin pie"]),
        Food(emoji: "🍫", name: "Chocolate bar", serving: "1 regular", satFat: 8, cholesterol: 10, fiber: 2, category: .sweets, aliases: ["candy bar", "chocolate", "snickers", "m&ms", "kit kat"]),
        Food(emoji: "🍫", name: "Dark chocolate", serving: "1 oz", satFat: 7, cholesterol: 1, fiber: 3, category: .sweets),
        Food(emoji: "🟫", name: "Brownie", serving: "1", satFat: 4, cholesterol: 25, fiber: 1, category: .sweets, aliases: ["brownies"]),
        Food(emoji: "🍬", name: "Candy", serving: "small bag", satFat: 0, cholesterol: 0, fiber: 0, category: .sweets, aliases: ["gummies", "gummy bears", "skittles", "sour patch"]),

        // Drinks
        Food(emoji: "☕️", name: "Black coffee", serving: "1 cup", satFat: 0, cholesterol: 0, fiber: 0, category: .drinks, aliases: ["coffee", "espresso", "americano", "tea", "cold brew"]),
        Food(emoji: "☕️", name: "Coffee with cream", serving: "1 cup", satFat: 2, cholesterol: 12, fiber: 0, category: .drinks, aliases: ["coffee with creamer", "coffee with half and half"]),
        Food(emoji: "☕️", name: "Latte", serving: "16 oz, whole milk", satFat: 7, cholesterol: 35, fiber: 0, category: .drinks, aliases: ["lattes", "cappuccino", "flat white", "mocha"]),
        Food(emoji: "☕️", name: "Oat milk latte", serving: "16 oz", satFat: 0.5, cholesterol: 0, fiber: 1, category: .drinks, aliases: ["oat latte", "almond milk latte"]),
        Food(emoji: "🥛", name: "Whole milk", serving: "1 cup", satFat: 4.5, cholesterol: 24, fiber: 0, category: .drinks, aliases: ["milk", "glass of milk"]),
        Food(emoji: "🥛", name: "Skim milk", serving: "1 cup", satFat: 0.1, cholesterol: 5, fiber: 0, category: .drinks, aliases: ["nonfat milk", "oat milk", "almond milk"]),
        Food(emoji: "🥤", name: "Milkshake", serving: "medium", satFat: 15, cholesterol: 70, fiber: 1, category: .drinks, aliases: ["shake", "frappuccino"]),
        Food(emoji: "🥤", name: "Fruit smoothie", serving: "16 oz", satFat: 0.5, cholesterol: 5, fiber: 4, category: .drinks, aliases: ["smoothie"]),
        Food(emoji: "🥤", name: "Soda", serving: "1 can", satFat: 0, cholesterol: 0, fiber: 0, category: .drinks, aliases: ["coke", "pop", "sprite", "juice", "lemonade"]),
        Food(emoji: "🍺", name: "Beer", serving: "1", satFat: 0, cholesterol: 0, fiber: 0, category: .drinks, aliases: ["beers"]),
        Food(emoji: "🍷", name: "Wine", serving: "1 glass", satFat: 0, cholesterol: 0, fiber: 0, category: .drinks, aliases: ["glass of wine", "cocktail", "margarita"]),

        // Add-ons
        Food(emoji: "🧈", name: "Butter", serving: "1 tbsp", satFat: 7.3, cholesterol: 30, fiber: 0, category: .extras),
        Food(emoji: "🫒", name: "Olive oil", serving: "1 tbsp", satFat: 2, cholesterol: 0, fiber: 0, category: .extras, aliases: ["oil"]),
        Food(emoji: "🥄", name: "Mayo", serving: "1 tbsp", satFat: 1.5, cholesterol: 6, fiber: 0, category: .extras, aliases: ["mayonnaise"]),
        Food(emoji: "🥯", name: "Cream cheese", serving: "2 tbsp", satFat: 5, cholesterol: 30, fiber: 0, category: .extras),
        Food(emoji: "🥄", name: "Sour cream", serving: "2 tbsp", satFat: 3, cholesterol: 10, fiber: 0, category: .extras),
        Food(emoji: "🥗", name: "Ranch dressing", serving: "2 tbsp", satFat: 2.5, cholesterol: 10, fiber: 0, category: .extras, aliases: ["ranch", "blue cheese dressing"]),
        Food(emoji: "🧀", name: "Shredded cheese", serving: "¼ cup", satFat: 5, cholesterol: 25, fiber: 0, category: .extras, aliases: ["parmesan", "mozzarella"]),
        Food(emoji: "🍦", name: "Whipped cream", serving: "2 tbsp", satFat: 1.5, cholesterol: 6, fiber: 0, category: .extras),
    ]

    /// Quick guesses for something not in the list.
    enum Guess: CaseIterable, Identifiable {
        case low, medium, high
        var id: Self { self }
        var label: String {
            switch self {
            case .low: "Light"
            case .medium: "Medium"
            case .high: "Rich / fatty"
            }
        }
        var hint: String {
            switch self {
            case .low: "veg, fruit, grains, lean protein"
            case .medium: "some cheese, meat, or butter"
            case .high: "fried, creamy, cheesy, red meat"
            }
        }
        var satFat: Double { [2, 6, 12][index] }
        var cholesterol: Double { [0, 40, 100][index] }
        var fiber: Double { [3, 1, 0][index] }
        private var index: Int { Self.allCases.firstIndex(of: self)! }
    }
}

// MARK: - Speech parsing

/// Pulls foods and amounts out of a sentence like "two eggs, bacon and a latte".
enum FoodParser {
    struct Match: Identifiable {
        let id = UUID()
        let food: Food
        var servings: Double
    }

    private static let numberWords: [String: Double] = [
        "a": 1, "an": 1, "one": 1, "single": 1, "half": 0.5, "two": 2, "couple": 2, "pair": 2, "double": 2,
        "three": 3, "few": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "twelve": 12, "dozen": 12,
    ]

    static func parse(_ text: String) -> [Match] {
        var s = " " + text.lowercased()
            .replacingOccurrences(of: #"[^a-z0-9&'\s]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression) + " "

        // Try longest phrases first so "egg whites" beats "egg" and "cheeseburger" beats "burger".
        let candidates = Food.all.flatMap { f in f.terms.map { (term: $0, food: f) } }
            .sorted { $0.term.count > $1.term.count }

        var found: [(pos: Int, match: Match)] = []
        for (term, food) in candidates {
            let qtyWords = numberWords.keys.sorted { $0.count > $1.count }.joined(separator: "|")
            let pattern = #"(?:\b(\d+|"# + qtyWords + #")\s+(?:of\s+|"#
                + #"slices?\s+of\s+|pieces?\s+of\s+|cups?\s+of\s+|bowls?\s+of\s+|glass(?:es)?\s+of\s+)?)?\b"#
                + NSRegularExpression.escapedPattern(for: term) + #"(?:e?s)?\b"#
            guard let re = try? NSRegularExpression(pattern: pattern) else { continue }
            while let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
                  let whole = Range(m.range, in: s) {
                var qty = 1.0
                if let r = Range(m.range(at: 1), in: s) {
                    let word = String(s[r])
                    qty = Double(word) ?? numberWords[word] ?? 1
                }
                found.append((s.distance(from: s.startIndex, to: whole.lowerBound), Match(food: food, servings: qty)))
                // Blank out what we used so shorter terms don't match it again.
                s.replaceSubrange(whole, with: String(repeating: "_", count: s[whole].count))
            }
        }

        // Merge repeats and keep the order they were said in.
        var merged: [Match] = []
        for (_, m) in found.sorted(by: { $0.pos < $1.pos }) {
            if let i = merged.firstIndex(where: { $0.food == m.food }) {
                merged[i].servings += m.servings
            } else {
                merged.append(m)
            }
        }
        return merged
    }
}
