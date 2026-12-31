import XCTest
@testable import ClueEngine

final class EditionSearchTests: XCTestCase {
    private func names(_ typed: String, in editions: [Edition] = Edition.all) -> [String] {
        Edition.search(typed, in: editions).map(\.edition.name)
    }

    func testNothingTypedShowsEverythingInOrder() {
        XCTAssertEqual(names(""), Edition.all.map(\.name))
        XCTAssertEqual(names("  . "), Edition.all.map(\.name))
    }

    func testFindsByNameWhateverTheCaseOrOrder() {
        XCTAssertEqual(names("STAR"), [Edition.starWars.name])
        XCTAssertEqual(names("wars star"), [Edition.starWars.name])
        XCTAssertFalse(names("star").contains(Edition.classic.name), "Mustard isn't a star")
        XCTAssertEqual(names("potter"), [Edition.harryPotter.name])
    }

    func testFindsByCardAndSaysWhichOne() {
        for edition in Edition.all {
            for card in edition.cards {
                let match = Edition.search(card.name, in: [edition])
                XCTAssertEqual(match.count, 1, "\(edition.name): \(card.name)")
            }
        }
        let falcon = Edition.search("falcon", in: Edition.all)
        XCTAssertEqual(falcon.map(\.edition.name), [Edition.starWars.name])
        XCTAssertEqual(falcon.first?.card, "Millennium Falcon")
        XCTAssertEqual(names("x-wing"), [Edition.starWars.name])
        XCTAssertEqual(names("xwing"), [Edition.starWars.name])
    }

    func testPunctuationAndAccentsDontMatter() {
        let own = Edition(name: "Café Noir", suspects: ["Mrs. O'Hara"], weapons: ["Letter-opener"], rooms: ["Attic"])
        XCTAssertEqual(names("cafe", in: [own]), ["Café Noir"])
        XCTAssertEqual(names("mrs ohara", in: [own]), ["Café Noir"])
        XCTAssertEqual(names("letter opener", in: [own]), ["Café Noir"])
    }

    func testNamesComeBeforeCards() {
        let byCard = Edition(name: "One", suspects: ["Moon Man"], weapons: [], rooms: [])
        let byName = Edition(name: "Blue Moon", suspects: ["A"], weapons: [], rooms: [])
        let starts = Edition(name: "Moon Base", suspects: ["B"], weapons: [], rooms: [])
        XCTAssertEqual(names("moon", in: [byCard, byName, starts]), ["Moon Base", "Blue Moon", "One"])
    }

    func testNoMatch() {
        XCTAssertEqual(names("zebra crossing"), [])
        // One letter goes by names alone, or it would match nearly every card.
        XCTAssertEqual(names("z"), [])
    }
}
