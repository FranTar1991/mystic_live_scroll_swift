import Foundation

public struct CountryMatch: Equatable, Sendable {
    public let flag: String
    public let name: String

    public init(flag: String, name: String) {
        self.flag = flag
        self.name = name
    }
}

public enum CountryMatcher {
    public struct CountryDefinition: Sendable {
        public let flag: String
        public let name: String
        public let aliases: [String]
    }

    private struct MatchRule: Sendable {
        let flag: String
        let name: String
        let length: Int
        let regex: NSRegularExpression
    }

    public static let definitions: [CountryDefinition] = [
        CountryDefinition(flag: "🇳🇮", name: "Nicaragua", aliases: ["nicaragua", "nica", "nicaraguense"]),
        CountryDefinition(flag: "🇲🇽", name: "México", aliases: ["mexico", "mejico", "mexicano", "mexicana", "cdmx"]),
        CountryDefinition(flag: "🇨🇷", name: "Costa Rica", aliases: ["costa rica", "tico", "tica", "costarricense"]),
        CountryDefinition(flag: "🇸🇻", name: "El Salvador", aliases: ["el salvador", "salvador", "salvadoreno", "salvadorena"]),
        CountryDefinition(flag: "🇭🇳", name: "Honduras", aliases: ["honduras", "catracho", "catracha", "hondureno"]),
        CountryDefinition(flag: "🇬🇹", name: "Guatemala", aliases: ["guatemala", "chapin", "chapina", "guatemalteco"]),
        CountryDefinition(flag: "🇵🇦", name: "Panamá", aliases: ["panama", "panameno", "panamena"]),
        CountryDefinition(flag: "🇧🇿", name: "Belice", aliases: ["belice", "belize"]),
        CountryDefinition(flag: "🇨🇴", name: "Colombia", aliases: ["colombia", "colombiano", "colombiana", "bogota", "medellin"]),
        CountryDefinition(flag: "🇻🇪", name: "Venezuela", aliases: ["venezuela", "venezolano", "venezolana", "caracas"]),
        CountryDefinition(flag: "🇪🇨", name: "Ecuador", aliases: ["ecuador", "ecuatoriano", "ecuatoriana", "quito"]),
        CountryDefinition(flag: "🇵🇪", name: "Perú", aliases: ["peru", "peruano", "peruana", "lima"]),
        CountryDefinition(flag: "🇨🇱", name: "Chile", aliases: ["chile", "chileno", "chilena"]),
        CountryDefinition(flag: "🇦🇷", name: "Argentina", aliases: ["argentina", "argentino", "buenos aires"]),
        CountryDefinition(flag: "🇧🇴", name: "Bolivia", aliases: ["bolivia", "boliviano", "boliviana"]),
        CountryDefinition(flag: "🇵🇾", name: "Paraguay", aliases: ["paraguay", "paraguayo", "paraguaya"]),
        CountryDefinition(flag: "🇺🇾", name: "Uruguay", aliases: ["uruguay", "uruguayo", "uruguaya"]),
        CountryDefinition(flag: "🇧🇷", name: "Brasil", aliases: ["brasil", "brazil", "brasileno", "brasileiro"]),
        CountryDefinition(flag: "🇩🇴", name: "Rep. Dominicana", aliases: ["republica dominicana", "dominican republic", "dominicana", "dominicano", "rd"]),
        CountryDefinition(flag: "🇵🇷", name: "Puerto Rico", aliases: ["puerto rico", "boricua", "puertorriqueno"]),
        CountryDefinition(flag: "🇨🇺", name: "Cuba", aliases: ["cuba", "cubano", "cubana"]),
        CountryDefinition(flag: "🇭🇹", name: "Haití", aliases: ["haiti"]),
        CountryDefinition(flag: "🇯🇲", name: "Jamaica", aliases: ["jamaica"]),
        CountryDefinition(flag: "🇺🇸", name: "Estados Unidos", aliases: ["estados unidos", "united states", "eeuu", "ee uu", "usa", "u s a", "miami", "texas", "california", "new york", "nueva york"]),
        CountryDefinition(flag: "🇨🇦", name: "Canadá", aliases: ["canada", "canadiense"]),
        CountryDefinition(flag: "🇪🇸", name: "España", aliases: ["espana", "spain", "espanol", "espanola", "madrid", "barcelona"]),
        CountryDefinition(flag: "🇬🇧", name: "Reino Unido", aliases: ["reino unido", "united kingdom", "inglaterra", "england", "londres", "london", "uk"]),
        CountryDefinition(flag: "🇫🇷", name: "Francia", aliases: ["francia", "france", "paris"]),
        CountryDefinition(flag: "🇮🇹", name: "Italia", aliases: ["italia", "italy", "roma"]),
        CountryDefinition(flag: "🇩🇪", name: "Alemania", aliases: ["alemania", "germany", "berlin"]),
        CountryDefinition(flag: "🇵🇹", name: "Portugal", aliases: ["portugal", "lisboa"]),
        CountryDefinition(flag: "🇳🇱", name: "Países Bajos", aliases: ["paises bajos", "netherlands", "holanda", "holland"]),
        CountryDefinition(flag: "🇧🇪", name: "Bélgica", aliases: ["belgica", "belgium"]),
        CountryDefinition(flag: "🇨🇭", name: "Suiza", aliases: ["suiza", "switzerland"]),
        CountryDefinition(flag: "🇦🇹", name: "Austria", aliases: ["austria"]),
        CountryDefinition(flag: "🇸🇪", name: "Suecia", aliases: ["suecia", "sweden"]),
        CountryDefinition(flag: "🇳🇴", name: "Noruega", aliases: ["noruega", "norway"]),
        CountryDefinition(flag: "🇩🇰", name: "Dinamarca", aliases: ["dinamarca", "denmark"]),
        CountryDefinition(flag: "🇫🇮", name: "Finlandia", aliases: ["finlandia", "finland"]),
        CountryDefinition(flag: "🇮🇪", name: "Irlanda", aliases: ["irlanda", "ireland"]),
        CountryDefinition(flag: "🇵🇱", name: "Polonia", aliases: ["polonia", "poland"]),
        CountryDefinition(flag: "🇺🇦", name: "Ucrania", aliases: ["ucrania", "ukraine"]),
        CountryDefinition(flag: "🇷🇺", name: "Rusia", aliases: ["rusia", "russia"]),
        CountryDefinition(flag: "🇬🇷", name: "Grecia", aliases: ["grecia", "greece"]),
        CountryDefinition(flag: "🇹🇷", name: "Turquía", aliases: ["turquia", "turkey", "turkiye"]),
        CountryDefinition(flag: "🇷🇴", name: "Rumanía", aliases: ["rumania", "romania"]),
        CountryDefinition(flag: "🇭🇺", name: "Hungría", aliases: ["hungria", "hungary"]),
        CountryDefinition(flag: "🇨🇿", name: "Chequia", aliases: ["republica checa", "czech republic", "chequia", "czechia"]),
        CountryDefinition(flag: "🇭🇷", name: "Croacia", aliases: ["croacia", "croatia"]),
        CountryDefinition(flag: "🇯🇵", name: "Japón", aliases: ["japon", "japan", "tokio", "tokyo"]),
        CountryDefinition(flag: "🇰🇷", name: "Corea del Sur", aliases: ["corea del sur", "south korea", "corea", "korea"]),
        CountryDefinition(flag: "🇨🇳", name: "China", aliases: ["china"]),
        CountryDefinition(flag: "🇹🇼", name: "Taiwán", aliases: ["taiwan"]),
        CountryDefinition(flag: "🇮🇳", name: "India", aliases: ["india"]),
        CountryDefinition(flag: "🇵🇭", name: "Filipinas", aliases: ["filipinas", "philippines"]),
        CountryDefinition(flag: "🇹🇭", name: "Tailandia", aliases: ["tailandia", "thailand"]),
        CountryDefinition(flag: "🇻🇳", name: "Vietnam", aliases: ["vietnam"]),
        CountryDefinition(flag: "🇮🇩", name: "Indonesia", aliases: ["indonesia"]),
        CountryDefinition(flag: "🇲🇾", name: "Malasia", aliases: ["malasia", "malaysia"]),
        CountryDefinition(flag: "🇸🇬", name: "Singapur", aliases: ["singapur", "singapore"]),
        CountryDefinition(flag: "🇦🇺", name: "Australia", aliases: ["australia"]),
        CountryDefinition(flag: "🇳🇿", name: "Nueva Zelanda", aliases: ["nueva zelanda", "new zealand"]),
        CountryDefinition(flag: "🇲🇦", name: "Marruecos", aliases: ["marruecos", "morocco"]),
        CountryDefinition(flag: "🇪🇬", name: "Egipto", aliases: ["egipto", "egypt"]),
        CountryDefinition(flag: "🇿🇦", name: "Sudáfrica", aliases: ["sudafrica", "south africa"]),
        CountryDefinition(flag: "🇳🇬", name: "Nigeria", aliases: ["nigeria"]),
        CountryDefinition(flag: "🇰🇪", name: "Kenia", aliases: ["kenia", "kenya"]),
        CountryDefinition(flag: "🇮🇱", name: "Israel", aliases: ["israel"]),
        CountryDefinition(flag: "🇸🇦", name: "Arabia Saudita", aliases: ["arabia saudita", "saudi arabia"]),
        CountryDefinition(flag: "🇦🇪", name: "Emiratos Árabes", aliases: ["emiratos arabes", "emiratos", "uae", "dubai"])
    ]

    private static let flagToCountryName: [String: String] = Dictionary(
        uniqueKeysWithValues: definitions.map { ($0.flag, $0.name) }
    )

    private static let rules: [MatchRule] = {
        var collected: [MatchRule] = []
        for def in definitions {
            for alias in def.aliases {
                let parts = alias.split(whereSeparator: \.isWhitespace).map {
                    NSRegularExpression.escapedPattern(for: String($0))
                }
                let patternBody = parts.joined(separator: "\\s+")
                let pattern = "(?:^|[^a-z0-9])\(patternBody)(?:$|[^a-z0-9])"
                if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                    collected.append(MatchRule(flag: def.flag, name: def.name, length: alias.count, regex: regex))
                }
            }
        }
        return collected.sorted { $0.length > $1.length }
    }()

    public static func normalize(_ text: String) -> String {
        text.decomposedStringWithCanonicalMapping
            .unicodeScalars
            .filter { $0.properties.generalCategory != .nonspacingMark }
            .map { String($0) }
            .joined()
            .lowercased()
    }

    public static func extractCountry(from comment: String?) -> CountryMatch? {
        guard let comment else { return nil }
        let raw = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }

        // 1. Direct Unicode Regional Indicator flag pair anywhere in comment
        if let flag = firstRegionalIndicatorFlag(in: raw) {
            return CountryMatch(flag: flag, name: flagToCountryName[flag] ?? "")
        }

        // 2. Country name / alias anywhere inside sentence (accent-insensitive)
        let normalized = normalize(raw)
        let nsRange = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)
        for rule in rules {
            if rule.regex.firstMatch(in: normalized, options: [], range: nsRange) != nil {
                return CountryMatch(flag: rule.flag, name: rule.name)
            }
        }

        return nil
    }

    private static func firstRegionalIndicatorFlag(in text: String) -> String? {
        let scalars = Array(text.unicodeScalars)
        guard scalars.count >= 2 else { return nil }
        for i in 0..<(scalars.count - 1) {
            let a = scalars[i].value
            let b = scalars[i + 1].value
            if (0x1F1E6...0x1F1FF).contains(a) && (0x1F1E6...0x1F1FF).contains(b) {
                return String(scalars[i]) + String(scalars[i + 1])
            }
        }
        return nil
    }
}
