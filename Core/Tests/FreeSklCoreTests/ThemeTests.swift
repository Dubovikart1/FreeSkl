import Foundation
import Testing
@testable import FreeSklCore

@Test func defaultAccentIsGreen() {
    #expect(ThemePresets.defaultAccentId == "green")
}

@Test func greenPresetHasExpectedHex() throws {
    let green = try #require(ThemePresets.accents.first { $0.id == "green" })
    #expect(green.hex == 0x2ECC71)
}

@Test func accentIdsAreUnique() {
    let ids = ThemePresets.accents.map(\.id)
    #expect(Set(ids).count == ids.count)
}

@Test func allExpectedAccentsExist() {
    let ids = Set(ThemePresets.accents.map(\.id))
    #expect(ids == ["green", "blue", "purple", "orange", "red"])
}

@Test func accentNamesAreRussianDisplayStrings() {
    for accent in ThemePresets.accents {
        #expect(!accent.name.isEmpty)
    }
    #expect(ThemePresets.accents.first { $0.id == "green" }?.name == "Зелёный")
}

@Test func themeModeDefaultsToDark() {
    #expect(ThemeMode.default == .dark)
}

@Test func themeModeRoundTripsViaCodable() throws {
    for mode in ThemeMode.allCases {
        let data = try JSONEncoder().encode(mode)
        let decoded = try JSONDecoder().decode(ThemeMode.self, from: data)
        #expect(decoded == mode)
    }
}
