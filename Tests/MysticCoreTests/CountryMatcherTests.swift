import Testing
@testable import MysticCore

@Suite("CountryMatcher")
struct CountryMatcherTests {
    @Test func directFlagMatch() {
        let match = CountryMatcher.extractCountry(from: "Saludos desde 🇲🇽!!")
        #expect(match?.flag == "🇲🇽")
        #expect(match?.name == "México")
    }

    @Test func accentInsensitiveAliasMatch() {
        let es = CountryMatcher.extractCountry(from: "Hola desde España")
        #expect(es?.flag == "🇪🇸")
        #expect(es?.name == "España")

        let dr = CountryMatcher.extractCountry(from: "Arriba República Dominicana")
        #expect(dr?.flag == "🇩🇴")
        #expect(dr?.name == "Rep. Dominicana")
    }

    @Test func wordBoundaryPreventsPartialWordFalsePositive() {
        #expect(CountryMatcher.extractCountry(from: "unidos") == nil)
        #expect(CountryMatcher.extractCountry(from: "normal comment here") == nil)
    }
}
