import Foundation
import Security

// Blocked search terms, shared by the app (which edits them) and the SearchBlocker extension
// (which hands them to Safari as content blocker rules).

enum SearchTerms {
    static let starter = ["*porn*", "xxx", "sex", "nudes", "hentai", "onlyfans"]

    // Kept in a shared keychain group rather than an App Group, which would have to be registered
    // with the developer team.
    private static let query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "search-terms",
        kSecAttrAccount: "terms",
        kSecAttrAccessGroup: "KV2Y7B4G46.com.samuelrenick.cholesterol.shared",
    ]

    /// Throws if the list can't be read, so that nobody mistakes that for an empty one.
    static func load() throws -> [String] {
        var out: CFTypeRef?
        let status = SecItemCopyMatching(query.merging([kSecReturnData: true]) { $1 } as CFDictionary, &out)
        if status == errSecItemNotFound { return starter }
        guard status == errSecSuccess, let data = out as? Data else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        return try JSONDecoder().decode([String].self, from: data)
    }

    static func save(_ terms: [String]) throws {
        let values: [CFString: Any] = [kSecValueData: try JSONEncoder().encode(terms),
                                       kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock]
        var status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound { status = SecItemAdd(query.merging(values) { $1 } as CFDictionary, nil) }
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }

    /// Lowercased with single spaces; nil if there's nothing in it to match.
    static func normalize(_ text: String) -> String? {
        let t = text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return core(of: t).isEmpty ? nil : t
    }

    // MARK: Rules

    /// Where search engines and sites put the search in the address.
    private static let fields = ["[?&]q=", "[?&]query=", "[?&]search_query=", "[?&]search=",
                                 "^https?://[^/]*yahoo\\..*[?&]p=", "^https?://[^/]*yandex\\..*[?&]text="]

    /// The term as it appears in an address. Letters and digits match themselves; spaces and
    /// punctuation match whatever stands for them ("+", "%20", "-").
    private static func core(of term: String) -> String {
        var words = [""]
        for c in term.precomposedStringWithCanonicalMapping.unicodeScalars {
            if c.isASCII {
                if CharacterSet.alphanumerics.contains(c) { words[words.count - 1].unicodeScalars.append(c) } else { words.append("") }
            } else {
                words[words.count - 1] += String(c).utf8.map { String(format: "%%%02X", $0) }.joined()
            }
        }
        return words.filter { !$0.isEmpty }.joined(separator: "[^a-zA-Z&#]+")
    }

    /// "sex" matches that word only, "porn*" also longer words, "*porn*" anywhere.
    /// Safari's patterns have no "|", hence several per term.
    static func patterns(for term: String) -> [String] {
        let core = core(of: term)
        guard !core.isEmpty else { return [] }
        let before = term.hasPrefix("*") ? "[^&#]*" : "([^&#]*[^a-zA-Z&#])?"
        let after = term.hasSuffix("*") ? [""] : ["[^a-zA-Z]", "$"]
        return fields.flatMap { field in after.map { field + before + core + $0 } }
    }

    static func rules(for terms: [String]) throws -> Data {
        var patterns = terms.flatMap(patterns(for:))
        if patterns.isEmpty { patterns = ["^homecooked-nothing://"] }   // Safari rejects an empty list
        return try JSONSerialization.data(withJSONObject: patterns.map {
            ["trigger": ["url-filter": $0], "action": ["type": "block"]]
        })
    }

    /// The term that would block this search on Google, for trying terms out in the app.
    static func match(search: String, in terms: [String]) -> String? {
        var allowed = CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn: "\0"..."\u{7F}"))
        allowed.insert(charactersIn: "-._*")
        let encoded = search.precomposedStringWithCanonicalMapping.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        let url = "https://www.google.com/search?q=" + encoded
        return terms.first { term in
            patterns(for: term).contains { url.range(of: $0, options: [.regularExpression, .caseInsensitive]) != nil }
        }
    }
}
