import XCTest
@testable import ClueEngine

/// The pictures in Help. The expected grids come from the browser preview's
/// own solver, so two separate solvers have to agree on every square.
final class TechniqueTests: XCTestCase {
    /// O circled, - crossed out; H has it, x doesn't, ? likely; digits are
    /// turns, with faded ones in brackets.
    private func draw(_ picture: Technique.Picture) -> [String] {
        picture.rows.map { row in
            let name = row.name == .has ? "O" : row.name == .lacks ? "-" : "."
            let squares = row.squares.map { square -> String in
                let turns = square.turns.map { $0.isFaded ? "(\($0.number))" : "\($0.number)" }.joined()
                switch square.mark {
                case .has: return "H" + turns
                case .lacks: return "x"
                case .unknown: return (square.isLikely ? "?" : ".") + turns
                }
            }
            return ([row.card.name + ":", name] + squares).joined(separator: " ")
        }
    }

    func testPicturesShowWhatTheSolverProves() {
        XCTAssertEqual(Technique.all.map(\.id), Self.expected.map(\.id))
        for (technique, expected) in zip(Technique.all, Self.expected) {
            XCTAssertNil(Solver.solve(technique.game).contradiction, technique.id)
            XCTAssertEqual(draw(technique.pictures().after), expected.after, technique.id)
        }
    }

    func testExamplesPlayFromTheStartToTheResult() {
        for technique in Technique.all {
            let frames = technique.frames()
            XCTAssertEqual(frames.map(\.text), technique.frameTexts, technique.id)
            let (before, after) = technique.pictures()
            let end = technique.followsText == nil ? 1 : 2
            XCTAssertEqual(frames.count, 1 + technique.steps.count + end, technique.id)
            XCTAssertEqual(frames[technique.steps.count].picture, before, technique.id)
            XCTAssertEqual(frames.last?.picture, after, technique.id)
            XCTAssertEqual(technique.followsText == nil, technique.follows.isEmpty && technique.followingNames.isEmpty, technique.id)
            for (i, (last, next)) in zip(frames, frames.dropFirst()).enumerated() {
                // A wrong accusation leaves no mark of its own on the sheet.
                let isAccusation = i < technique.steps.count && technique.steps[i].events.contains {
                    if case .wrongAccusation = $0 { return true } else { return false }
                }
                XCTAssertEqual(last.picture == next.picture, isAccusation, "\(technique.id): \(next.text)")
                XCTAssertFalse(next.text.isEmpty, technique.id)
            }
        }
    }

    func testOnlyWhatIsFoundChanges() {
        for technique in Technique.all {
            let (before, after) = technique.pictures()
            var changed = Set<CellKey>()
            var changedNames = Set<String>()
            for (old, new) in zip(before.rows, after.rows) {
                if old.name != new.name { changedNames.insert(new.card.name) }
                for (a, b) in zip(old.squares, new.squares)
                where a.mark != b.mark || a.isLikely != b.isLikely || a.turns != b.turns {
                    changed.insert(CellKey(card: new.card.name, owner: b.owner))
                }
            }
            XCTAssertEqual(changed, technique.found.union(technique.follows), technique.id)
            XCTAssertEqual(changedNames, technique.foundNames.union(technique.followingNames), technique.id)
            XCTAssertFalse(technique.found.isEmpty && technique.foundNames.isEmpty, technique.id)
            // Nothing found was simply typed in.
            for event in technique.game.events {
                if case .hasCard(_, let p, let c) = event { XCTAssertFalse(technique.found.contains(CellKey(card: c, owner: p)), technique.id) }
                if case .lacksCard(_, let p, let c) = event { XCTAssertFalse(technique.found.contains(CellKey(card: c, owner: p)), technique.id) }
            }
        }
    }

    private static let expected: [(id: String, after: [String])] = [
        ("fullHand", [
            "Mrs. White: - H x x",
            "Mrs. Peacock: . x . .",
            "Rope: - H x x",
            "Wrench: . x . .",
            "Hall: - H x x",
            "Study: . x . .",
        ]),
        ("lastOpenSquares", [
            "Mrs. White: - H x x",
            "Mrs. Peacock: . x . .",
            "Rope: - H x x",
            "Wrench: . x . .",
            "Hall: - H x x",
            "Study: . x . .",
        ]),
        ("separateTurns", [
            "Mrs. White: . .2 .",
            "Mr. Green: . .1 .",
            "Mrs. Peacock: . x .",
            "Lead Pipe: . x .",
            "Rope: . .1 .",
            "Wrench: . .2 .",
            "Library: . x .",
            "Lounge: - H x",
            "Hall: . .1 .",
            "Study: . .2 .",
        ]),
        ("rowOut", [
            "Lead Pipe: . x . . .",
            "Revolver: . x . . .",
            "Rope: - x x H x",
            "Wrench: . x . . .",
        ]),
        ("allAcross", [
            "Lead Pipe: - x . . .",
            "Revolver: - x . . .",
            "Rope: O x x x x",
            "Wrench: - x . . .",
        ]),
        ("lastStanding", [
            "Miss Scarlet: - H x x x",
            "Col. Mustard: - x H x x",
            "Mrs. White: - x x H x",
            "Mr. Green: - x x x H",
            "Mrs. Peacock: - x H x x",
            "Prof. Plum: O x x x x",
        ]),
        ("workBack", [
            "Lead Pipe: - x . . .",
            "Revolver: - x . . .",
            "Rope: - x x H x",
            "Wrench: O x x x x",
        ]),
        ("twoOut", [
            "Prof. Plum: . x . .",
            "Rope: - H1 x x",
            "Hall: . x . .",
        ]),
        ("twoThree", [
            "Prof. Plum: . x .12 .",
            "Candlestick: . x x .",
            "Wrench: . . .(1) .",
            "Study: . x .12 .",
        ]),
        ("overlap", [
            "Mr. Green: - H12 x x",
            "Rope: . x . .",
            "Wrench: . x . .",
            "Library: - H x x",
            "Lounge: - H x x",
            "Hall: . x . .",
            "Study: . x . .",
        ]),
        ("twoByTwo", [
            "Prof. Plum: - .1 .2 x x",
            "Rope: - .1 .2 x x",
            "Hall: . x x . .",
        ]),
        ("reflection", [
            "Mrs. White: . .2 .",
            "Mr. Green: . .1 .",
            "Prof. Plum: . . ?3",
            "Rope: . ?12 .3",
            "Library: . . x",
            "Hall: . .1 .",
            "Study: . .2 .",
        ]),
        ("nobodyAnswers", [
            "Prof. Plum: . x x . x",
            "Rope: O x x x x",
            "Hall: . x x . x",
        ]),
        ("bothWays", [
            "Mr. Green: . .1 . .",
            "Rope: . x . .",
            "Wrench: . .1 . .",
            "Library: - H x x",
            "Lounge: - H x x",
            "Hall: . .1 . .",
        ]),
        ("wrongAccusation", [
            "Prof. Plum: O x x x x",
            "Rope: O x x x x",
            "Hall: - x . . .",
            "Study: . x . . .",
        ]),
    ]
}
