import XCTest
@testable import ClueEngine

final class SolverTests: XCTestCase {
    let edition = Edition.classic

    func makeGame(handSizes: [Int] = [6, 6, 6], me: Int = 0, myCards: [String]) -> Game {
        let players = handSizes.enumerated().map { Player(name: "P\($0.offset)", handSize: $0.element) }
        return Game(edition: edition, players: players, me: me, myCards: myCards)
    }

    let myHand = ["Miss Scarlet", "Knife", "Kitchen", "Ballroom", "Hall", "Rope"]

    func testDefaultHandSizes() {
        XCTAssertEqual(Game.defaultHandSizes(playerCount: 3), [6, 6, 6])
        XCTAssertEqual(Game.defaultHandSizes(playerCount: 4), [5, 5, 4, 4])
        XCTAssertEqual(Game.defaultHandSizes(playerCount: 5), [4, 4, 4, 3, 3])
        XCTAssertEqual(Game.defaultHandSizes(playerCount: 6), [3, 3, 3, 3, 3, 3])
    }

    func testSetupProblems() {
        let players = [Player(name: "A", handSize: 6), Player(name: "B", handSize: 6), Player(name: "C", handSize: 5)]
        XCTAssertFalse(Game.setupProblems(players: players, me: 0, myCards: myHand).isEmpty)
        var fixed = players
        fixed[2].handSize = 6
        XCTAssertEqual(Game.setupProblems(players: fixed, me: 0, myCards: myHand), [])
    }

    func testMyHandIsMarked() {
        let sheet = Solver.solve(makeGame(myCards: myHand))
        XCTAssertNil(sheet.contradiction)
        XCTAssertEqual(sheet.mark(card: "Knife", owner: 0), .has)
        XCTAssertEqual(sheet.mark(card: "Knife", owner: 1), .lacks)
        XCTAssertEqual(sheet.mark(card: "Knife", owner: sheet.envelope), .lacks)
        // My hand is full, so everything else is not mine.
        XCTAssertEqual(sheet.mark(card: "Wrench", owner: 0), .lacks)
    }

    func testPassersLackAllThreeCards() {
        var game = makeGame(handSizes: [5, 5, 4, 4], myCards: Array(myHand.prefix(5)))
        // P1 suggests; P2 passes, P3 shows.
        game.events.append(.suggestion(Suggestion(suggester: 1, cards: ["Prof. Plum", "Wrench", "Study"], shower: 3)))
        let sheet = Solver.solve(game)
        for card in ["Prof. Plum", "Wrench", "Study"] {
            XCTAssertEqual(sheet.mark(card: card, owner: 2), .lacks, card)
        }
        XCTAssertEqual(sheet.mark(card: "Prof. Plum", owner: 3), .unknown)
    }

    func testAnyPlayersFullHandCrossesOffTheirColumn() {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        for card in ["Mr. Green", "Rope", "Hall"] { game.events.append(.hasCard(player: 2, card: card)) }
        let sheet = Solver.solve(game)
        XCTAssertEqual(sheet.knownCount(owner: 2), 3)
        for card in edition.cards.map(\.name) where !["Mr. Green", "Rope", "Hall"].contains(card) {
            XCTAssertEqual(sheet.mark(card: card, owner: 2), .lacks, card)
        }
        XCTAssertEqual(sheet.reason(card: "Wrench", owner: 2), "P2: all 3 cards are already known.")
        XCTAssertNil(sheet.reason(card: "Wrench", owner: 3))
    }

    /// P1 holds 3 cards and showed one in three turns with nothing in
    /// common, so those nine cards contain the whole hand.
    func testSeparateTurnsFillAHand() {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        for cards in [["Col. Mustard", "Candlestick", "Ballroom"], ["Mrs. White", "Lead Pipe", "Conservatory"],
                      ["Mr. Green", "Revolver", "Dining Room"]] {
            game.events.append(.suggestion(Suggestion(suggester: 0, cards: cards, shower: 1)))
        }
        let sheet = Solver.solve(game)
        for card in ["Mrs. Peacock", "Prof. Plum", "Rope", "Wrench", "Library", "Study"] {
            XCTAssertEqual(sheet.mark(card: card, owner: 1), .lacks, card)
        }
        XCTAssertEqual(sheet.mark(card: "Col. Mustard", owner: 1), .unknown)
    }

    func testHandwrittenNumbersCountAsClues() throws {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        game.write(number: 4, player: 2, cards: ["Rope"])
        XCTAssertEqual(Solver.solve(game).mark(card: "Rope", owner: 2), .unknown, "one card alone proves nothing")
        game.write(number: 4, player: 2, cards: ["Hall", "Mr. Green"])
        XCTAssertEqual(game.events.count, 4, "same number, same player: one entry")
        XCTAssertEqual(game.pencilMarks()[CellKey(card: "Rope", owner: 2)]?.map(\.number), [4])
        XCTAssertEqual(game.nextNumber(for: 2), 5)
        XCTAssertEqual(game.nextNumber(for: 1), 1, "every column has its own count")

        game.events.append(.lacksCard(player: 2, card: "Hall"))
        game.events.append(.lacksCard(player: 2, card: "Mr. Green"))
        XCTAssertEqual(Solver.solve(game).mark(card: "Rope", owner: 2), .has)

        // The next card they show carries on from the handwritten number.
        let turn = Suggestion(suggester: 0, cards: ["Prof. Plum", "Wrench", "Study"], shower: 2)
        game.events.append(.suggestion(turn))
        XCTAssertEqual(game.shownNumbers()[turn.id], 5)
        XCTAssertEqual(try JSONDecoder().decode(Game.self, from: JSONEncoder().encode(game)), game)

        let entry = try XCTUnwrap(game.pencilMarks()[CellKey(card: "Rope", owner: 2)]?.first)
        XCTAssertTrue(entry.isHandwritten)
        for card in ["Rope", "Hall", "Mr. Green"] { game.erase(entry: entry.suggestion, card: card) }
        XCTAssertEqual(game.shownNumbers()[turn.id], 1)
    }

    // MARK: Deductions from the six-player strategy guide

    /// Six players with three cards each; I hold Scarlet, Knife, Kitchen.
    func six(_ events: [Event]) -> Game {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        game.events += events
        return game
    }

    func turn(_ suggester: Int, _ cards: String..., by shower: Int?) -> Event {
        .suggestion(Suggestion(suggester: suggester, cards: cards, shower: shower))
    }

    func testCardsPlusSeparateTurnsFillAHand() {
        let sheet = Solver.solve(six([turn(0, "Mr. Green", "Rope", "Hall", by: 1),
                                      turn(0, "Mrs. White", "Wrench", "Study", by: 1),
                                      .hasCard(player: 1, card: "Lounge")]))
        XCTAssertEqual(sheet.mark(card: "Library", owner: 1), .lacks)
        XCTAssertEqual(sheet.mark(card: "Hall", owner: 1), .unknown)
    }

    func testPigeonhole() {
        let sheet = Solver.solve(six([turn(0, "Mr. Green", "Rope", "Hall", by: 1),
                                      turn(0, "Mr. Green", "Wrench", "Study", by: 1),
                                      .hasCard(player: 1, card: "Lounge"), .hasCard(player: 1, card: "Library")]))
        XCTAssertEqual(sheet.mark(card: "Mr. Green", owner: 1), .has)
        XCTAssertEqual(sheet.mark(card: "Rope", owner: 1), .lacks)
    }

    func testTwoPlayersSharingTwoCardsRuleThemOut() {
        let sheet = Solver.solve(six([.lacksCard(player: 1, card: "Hall"), .lacksCard(player: 2, card: "Hall"),
                                      turn(0, "Mr. Green", "Rope", "Hall", by: 1),
                                      turn(1, "Mr. Green", "Rope", "Hall", by: 2)]))
        for owner in 3...6 {
            XCTAssertEqual(sheet.mark(card: "Mr. Green", owner: owner), .lacks)
            XCTAssertEqual(sheet.mark(card: "Rope", owner: owner), .lacks)
        }
        XCTAssertEqual(sheet.mark(card: "Rope", owner: 1), .unknown)
    }

    func testThreePlayersSharingThreeCardsRuleThemOut() {
        let sheet = Solver.solve(six([turn(0, "Mr. Green", "Rope", "Hall", by: 1), turn(1, "Mr. Green", "Rope", "Hall", by: 2),
                                      turn(2, "Mr. Green", "Rope", "Hall", by: 3)]))
        for card in ["Mr. Green", "Rope", "Hall"] {
            for owner in 4...6 { XCTAssertEqual(sheet.mark(card: card, owner: owner), .lacks) }
        }
    }

    func testOverlappingTurnsAreLikelyButNotCertain() {
        let game = six([turn(5, "Mr. Green", "Rope", "Hall", by: 2), turn(4, "Mr. Green", "Wrench", "Study", by: 2)])
        let sheet = Solver.solve(game)
        let advice = Advisor.advise(game, sheet: sheet)
        XCTAssertNotNil(advice.likely[CellKey(card: "Mr. Green", owner: 2)])
        XCTAssertNil(advice.likely[CellKey(card: "Rope", owner: 2)])
        XCTAssertEqual(sheet.mark(card: "Mr. Green", owner: 2), .unknown)
    }

    /// The guide's Reflection rule: a likely card points to the other card
    /// someone else could have shown, and both guesses go away together.
    func testLikelyCardReflectsToTheOtherPlayer() {
        let overlap = [turn(5, "Mr. Green", "Rope", "Hall", by: 2), turn(4, "Mr. Green", "Wrench", "Study", by: 2)]
        let pair: [Event] = [.lacksCard(player: 3, card: "Library"), turn(2, "Mr. Green", "Lead Pipe", "Library", by: 3)]
        var game = six(overlap + pair)
        var sheet = Solver.solve(game)
        XCTAssertNotNil(Advisor.advise(game, sheet: sheet).likely[CellKey(card: "Lead Pipe", owner: 3)])
        XCTAssertEqual(sheet.mark(card: "Lead Pipe", owner: 3), .unknown, "a guess never marks the sheet")
        XCTAssertEqual(sheet.mark(card: "Lead Pipe", owner: sheet.envelope), .unknown)
        game = six([overlap[0]] + pair)
        sheet = Solver.solve(game)
        XCTAssertNil(Advisor.advise(game, sheet: sheet).likely[CellKey(card: "Lead Pipe", owner: 3)])
    }

    func testAskingAgainPointsToTheOtherCard() {
        let game = six([turn(1, "Mr. Green", "Rope", "Hall", by: 2), turn(1, "Mr. Green", "Rope", "Study", by: 2)])
        let sheet = Solver.solve(game)
        let advice = Advisor.advise(game, sheet: sheet)
        XCTAssertNotNil(advice.likely[CellKey(card: "Hall", owner: 2)])
        XCTAssertEqual(sheet.mark(card: "Hall", owner: 2), .unknown)
        XCTAssertNotNil(advice.unlikely[CellKey(card: "Rope", owner: 1)])
    }

    func testEarlyAdviceRepeatsTheRightNeighboursQuestion() {
        let game = six([turn(4, "Mr. Green", "Rope", "Hall", by: 5)])
        let advice = Advisor.advise(game, sheet: Solver.solve(game))
        XCTAssertEqual(advice.ask.map(\.card.name), ["Mr. Green", "Rope", "Hall"])
        XCTAssertNil(advice.answersLeft)
    }

    func testSolvedGameNamesTheAnswer() {
        let answer = ["Mr. Green", "Rope", "Hall"]
        let game = six((1...5).flatMap { p in answer.map { .lacksCard(player: p, card: $0) } })
        let advice = Advisor.advise(game, sheet: Solver.solve(game))
        XCTAssertTrue(advice.isSolved)
        XCTAssertEqual(advice.known.map(\.name), answer)
    }

    func testShowerWithOnlyOnePossibleCard() {
        var game = makeGame(myCards: myHand)
        game.events.append(.lacksCard(player: 2, card: "Prof. Plum"))
        game.events.append(.lacksCard(player: 2, card: "Wrench"))
        // P1 suggests, P2 shows something: it has to be the Study.
        game.events.append(.suggestion(Suggestion(suggester: 1, cards: ["Prof. Plum", "Wrench", "Study"], shower: 2)))
        let sheet = Solver.solve(game)
        XCTAssertEqual(sheet.mark(card: "Study", owner: 2), .has)
        XCTAssertEqual(sheet.holder(of: "Study"), 2)
    }

    func testNobodyShowsAndISuggestedMyOwnCards() {
        var game = makeGame(myCards: myHand)
        // I suggest with my own room; nobody can show, so the suspect and weapon are the answer.
        game.events.append(.suggestion(Suggestion(suggester: 0, cards: ["Prof. Plum", "Wrench", "Kitchen"], shower: nil)))
        let sheet = Solver.solve(game)
        XCTAssertEqual(sheet.solution(for: .suspect)?.name, "Prof. Plum")
        XCTAssertEqual(sheet.solution(for: .weapon)?.name, "Wrench")
        XCTAssertNil(sheet.solution(for: .room))
    }

    func testWrongAccusation() {
        var game = makeGame(myCards: myHand)
        game.events.append(.hasCard(player: 1, card: "Mr. Green"))
        // Pin suspect and weapon down by eliminating everything else.
        for s in ["Col. Mustard", "Mrs. White", "Mrs. Peacock"] { game.events.append(.hasCard(player: 2, card: s)) }
        for w in ["Candlestick", "Lead Pipe", "Revolver"] { game.events.append(.hasCard(player: 1, card: w)) }
        var sheet = Solver.solve(game)
        XCTAssertEqual(sheet.solution(for: .suspect)?.name, "Prof. Plum")
        XCTAssertEqual(sheet.solution(for: .weapon)?.name, "Wrench")
        game.events.append(.wrongAccusation(player: 1, cards: ["Prof. Plum", "Wrench", "Study"]))
        sheet = Solver.solve(game)
        XCTAssertEqual(sheet.mark(card: "Study", owner: sheet.envelope), .lacks)
    }

    func testWithoutDeductionOnlyEntriesAreMarked() {
        // I can show the Knife, so the entries agree.
        var game = makeGame(myCards: myHand)
        game.events.append(.suggestion(Suggestion(suggester: 1, cards: ["Prof. Plum", "Knife", "Study"], shower: 0)))
        let sheet = Solver.solve(game, deduce: false)
        XCTAssertEqual(sheet.mark(card: "Knife", owner: 0), .has)
        XCTAssertEqual(sheet.mark(card: "Knife", owner: 1), .unknown, "no one-owner-per-card rule")
        XCTAssertEqual(sheet.mark(card: "Wrench", owner: 0), .unknown, "no full-hand rule")
        XCTAssertEqual(Solver.solve(game).mark(card: "Wrench", owner: 0), .lacks)
    }

    func testPencilMarksNumberTheCardsShown() {
        var game = makeGame(myCards: myHand)
        game.events.append(.suggestion(Suggestion(suggester: 1, cards: ["Prof. Plum", "Wrench", "Study"], shower: 2)))
        game.events.append(.hasCard(player: 1, card: "Lounge"))
        game.events.append(.suggestion(Suggestion(suggester: 0, cards: ["Prof. Plum", "Lead Pipe", "Lounge"], shower: 2, shownCard: "Lead Pipe")))
        game.events.append(.suggestion(Suggestion(suggester: 2, cards: ["Prof. Plum", "Wrench", "Library"], shower: 0)))
        let marks = game.pencilMarks().mapValues { $0.map(\.number) }
        XCTAssertEqual(marks[CellKey(card: "Prof. Plum", owner: 2)], [1])
        XCTAssertEqual(marks[CellKey(card: "Wrench", owner: 2)], [1])
        XCTAssertEqual(marks[CellKey(card: "Lead Pipe", owner: 2)], [2])
        XCTAssertNil(marks[CellKey(card: "Lounge", owner: 2)], "only the card I saw is marked")
        XCTAssertEqual(marks[CellKey(card: "Wrench", owner: 0)], [1], "my own first")
    }

    /// Every column has its own count: a player's number only goes up when
    /// that player shows a card, whatever happens in between.
    func testEachColumnCountsItsOwnCards() {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        let first = turn(1, "Prof. Plum", "Rope", "Hall", by: 2), other = turn(2, "Mr. Green", "Wrench", "Study", by: 3)
        game.events += [first, other]
        game.events.append(.suggestion(Suggestion(suggester: 3, cards: ["Mrs. White", "Rope", "Library"], shower: nil)))
        game.events.append(.wrongAccusation(player: 5, cards: ["Mrs. White", "Rope", "Library"]))
        game.events.append(.lacksCard(player: 2, card: "Lounge"))
        XCTAssertEqual(game.nextNumber(for: 2), 2)
        let second = turn(4, "Mr. Green", "Lead Pipe", "Study", by: 2)
        game.events.append(second)
        game.events.append(.suggestion(Suggestion(suggester: 0, cards: ["Mr. Green", "Lead Pipe", "Study"], shower: 3, shownCard: "Study")))
        let numbers = game.shownNumbers()
        XCTAssertEqual(numbers[first.id], 1)
        XCTAssertEqual(numbers[other.id], 1, "someone else's first")
        XCTAssertEqual(numbers[second.id], 2)
        XCTAssertEqual(numbers.count, 4, "nobody showed a card on one turn")
        let marks = game.pencilMarks().mapValues { $0.map(\.number) }
        XCTAssertEqual(marks[CellKey(card: "Rope", owner: 2)], [1])
        XCTAssertEqual(marks[CellKey(card: "Lead Pipe", owner: 2)], [2])
        XCTAssertEqual(marks[CellKey(card: "Wrench", owner: 3)], [1])
        XCTAssertEqual(marks[CellKey(card: "Study", owner: 3)], [1, 2], "showing one to me counts")
        XCTAssertEqual((1...5).map { game.nextNumber(for: $0) }, [1, 3, 3, 1, 1])
        // The history still goes by every suggestion.
        XCTAssertEqual(game.turnNumbers()[second.id], 4)
        // Deleting the first one moves only that column back.
        game.events.removeAll { $0.id == first.id }
        XCTAssertEqual(game.shownNumbers()[second.id], 1)
        XCTAssertEqual(game.shownNumbers()[other.id], 1)
    }

    /// Tap who's asking, then the cards in the column of whoever showed one.
    func testATurnLoggedOnTheSheet() {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        var draft = TurnDraft(asker: 4)
        draft.tap(card: "Rope", owner: 4, in: game)
        XCTAssertNil(draft.shower, "nobody shows a card to themselves")
        draft.tap(card: "Rope", owner: 2, in: game)
        draft.tap(card: "Rope", owner: 2, in: game)
        XCTAssertEqual(draft, TurnDraft(asker: 4), "a second tap takes it back")
        draft.tap(card: "Hall", owner: 2, in: game)
        draft.tap(card: "Wrench", owner: 2, in: game)
        draft.tap(card: "Rope", owner: 2, in: game)
        XCTAssertEqual(draft.cards, ["Rope", "Hall"], "one of each kind, in order")
        XCTAssertEqual(draft.missing(in: game), [.suspect])
        XCTAssertEqual(draft.passers(in: game), [5, 0, 1], "round the table from the one asking")
        XCTAssertNil(draft.suggestion())
        draft.tap(card: "Prof. Plum", owner: 3, in: game)
        XCTAssertEqual(draft.cards, ["Prof. Plum"], "another column starts over")
        draft.tap(card: "Prof. Plum", owner: 2, in: game)
        draft.tap(card: "Rope", owner: 2, in: game)
        draft.tap(card: "Hall", owner: 2, in: game)
        var other = draft
        other.change(asker: 1)
        XCTAssertEqual(other.cards, draft.cards, "correcting who asked keeps the cards")
        XCTAssertEqual(other.passers(in: game), [])
        other.change(asker: 2)
        XCTAssertEqual(other, TurnDraft(asker: 2), "but nobody shows a card to themselves")
        guard let turn = draft.suggestion() else { return XCTFail("all three are picked") }
        game.events.append(.suggestion(turn))
        let sheet = Solver.solve(game, deduce: false)
        for card in ["Prof. Plum", "Rope", "Hall"] {
            XCTAssertEqual([5, 0, 1].map { sheet.mark(card: card, owner: $0) }, [.lacks, .lacks, .lacks], card)
            XCTAssertEqual([2, 3, 4].map { sheet.mark(card: card, owner: $0) }, [.unknown, .unknown, .unknown], card)
            XCTAssertEqual(game.pencilMarks()[CellKey(card: card, owner: 2)]?.map(\.number), [1], card)
        }
    }

    func testCrossingOutTwoNumbersChecksTheThird() {
        var game = makeGame(myCards: myHand)
        let turn = Suggestion(suggester: 1, cards: ["Prof. Plum", "Wrench", "Study"], shower: 2)
        game.events.append(.suggestion(turn))
        game.events.append(.crossedOut(suggestion: turn.id, card: "Prof. Plum"))
        XCTAssertEqual(Solver.solve(game).mark(card: "Study", owner: 2), .unknown)
        game.events.append(.crossedOut(suggestion: turn.id, card: "Wrench"))
        let sheet = Solver.solve(game)
        XCTAssertEqual(sheet.mark(card: "Study", owner: 2), .has)
        // Crossing out a number says nothing about the rest of Bo's hand.
        XCTAssertEqual(sheet.mark(card: "Wrench", owner: 2), .unknown)
        let plum = game.pencilMarks()[CellKey(card: "Prof. Plum", owner: 2)]?.first
        XCTAssertEqual(plum?.isCrossedOut, true)
        XCTAssertNotNil(game.crossOut(suggestion: turn.id, card: "Wrench"))
    }

    /// The 2-3 rule: P2 has Plum, Wrench or Study, and also Plum or Study,
    /// so the first turn says nothing about the Wrench.
    func testNarrowerTurnFadesTheExtraNumber() throws {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        let wide = Suggestion(suggester: 1, cards: ["Prof. Plum", "Wrench", "Study"], shower: 2)
        game.events.append(.suggestion(wide))
        XCTAssertEqual(game.coveredNumbers(sheet: Solver.solve(game)), [:])
        // Only I have the Knife, so this turn leaves two cards.
        game.events.append(.suggestion(Suggestion(suggester: 1, cards: ["Prof. Plum", "Knife", "Study"], shower: 2)))
        let sheet = Solver.solve(game)
        XCTAssertEqual(game.coveredNumbers(sheet: sheet), [CellKey(card: "Wrench", owner: 2): [wide.id: .number(2)]])
        XCTAssertEqual(sheet.mark(card: "Wrench", owner: 2), .unknown, "faded, not ruled out")
        // Once P2 is known to have the Study, both turns are explained.
        var known = game
        known.events.append(.hasCard(player: 2, card: "Study"))
        let faded = known.coveredNumbers(sheet: Solver.solve(known))
        XCTAssertEqual(faded[CellKey(card: "Wrench", owner: 2)], [wide.id: .card("Study")])
        XCTAssertEqual(faded[CellKey(card: "Prof. Plum", owner: 2)]?.count, 2)
        XCTAssertNil(faded[CellKey(card: "Study", owner: 2)])
        // The Wrench on another turn is no longer a card that fits two turns.
        game.events.append(.suggestion(Suggestion(suggester: 1, cards: ["Mr. Green", "Wrench", "Hall"], shower: 2)))
        let advice = Advisor.advise(game, sheet: Solver.solve(game))
        XCTAssertNil(advice.likely[CellKey(card: "Wrench", owner: 2)])
    }

    func testHandwrittenNumbersFadeLikeLoggedTurns() throws {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        game.write(number: 7, player: 2, cards: ["Prof. Plum", "Wrench", "Study"])
        game.write(number: 8, player: 2, cards: ["Prof. Plum", "Study"])
        let wrench = CellKey(card: "Wrench", owner: 2), study = CellKey(card: "Study", owner: 2)
        let seven = try XCTUnwrap(game.pencilMarks()[wrench]?.first).suggestion
        XCTAssertEqual(game.coveredNumbers(sheet: Solver.solve(game)), [wrench: [seven: .number(8)]])
        let wide = Suggestion(suggester: 1, cards: ["Prof. Plum", "Wrench", "Study"], shower: 2)
        game.events.append(.suggestion(wide))
        game.write(number: 10, player: 2, cards: ["Wrench", "Study"])
        XCTAssertEqual(game.coveredNumbers(sheet: Solver.solve(game)), [wrench: [seven: .number(8), wide.id: .number(8)]],
                       "only one number covers a turn")
        // Nothing is erased, and erasing the narrower number brings them back.
        XCTAssertEqual(game.pencilMarks()[wrench]?.map(\.number), [7, 9, 10])
        let eight = try XCTUnwrap(game.pencilMarks()[study]?.first { $0.number == 8 }).suggestion
        for card in ["Prof. Plum", "Study"] { game.erase(entry: eight, card: card) }
        XCTAssertEqual(game.coveredNumbers(sheet: Solver.solve(game))[wrench], nil)
        // A card they're known to have explains a handwritten number too.
        game.events.append(.hasCard(player: 2, card: "Study"))
        XCTAssertEqual(game.coveredNumbers(sheet: Solver.solve(game))[wrench]?[seven], .card("Study"))
    }

    func testNumbersWrittenOneSquareAtATimeShareANumber() {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        for card in ["Prof. Plum", "Wrench", "Study"] {
            let number = game.numberToOffer(player: 2, card: card)
            XCTAssertEqual(number, 1)
            game.write(number: number, player: 2, cards: [card])
        }
        XCTAssertEqual(game.numberToOffer(player: 2, card: "Rope"), 2, "that turn is full")
        game.write(number: 2, player: 2, cards: ["Rope"])
        XCTAssertEqual(game.numberToOffer(player: 2, card: "Wrench"), 3, "a turn names one weapon")
        XCTAssertEqual(game.numberToOffer(player: 3, card: "Hall"), 1, "someone else's column")
        game.events.append(.lacksCard(player: 4, card: "Hall"))
        XCTAssertEqual(game.numberToOffer(player: 2, card: "Hall"), 2, "an X in between isn't a new turn")
        game.events.append(turn(0, "Prof. Plum", "Rope", "Hall", by: 1))
        XCTAssertEqual(game.numberToOffer(player: 2, card: "Hall"), 3, "a logged turn is")
    }

    /// A "?" from other turns doesn't bring a faded number back.
    func testAQuestionMarkFromOtherTurnsLeavesNumbersFaded() throws {
        var game = makeGame(handSizes: [3, 3, 3, 3, 3, 3], myCards: ["Miss Scarlet", "Knife", "Kitchen"])
        game.write(number: 7, player: 2, cards: ["Prof. Plum", "Wrench", "Study"])
        game.write(number: 8, player: 2, cards: ["Prof. Plum", "Study"])
        game.write(number: 9, player: 2, cards: ["Wrench", "Hall"])
        game.write(number: 10, player: 2, cards: ["Wrench", "Library"])
        let wrench = CellKey(card: "Wrench", owner: 2)
        let seven = try XCTUnwrap(game.pencilMarks()[wrench]?.first).suggestion
        let sheet = Solver.solve(game), advice = Advisor.advise(game, sheet: sheet)
        XCTAssertNotNil(advice.likely[wrench])
        XCTAssertEqual(game.fadedNumbers(sheet: sheet, advice: advice)[wrench], [seven: .number(8)])
    }

    /// A slip must not leave the marks it led to behind.
    func testMistakenEntryLeavesNothingBehind() {
        var game = six([turn(0, "Mr. Green", "Rope", "Hall", by: 1), turn(1, "Mrs. White", "Wrench", "Study", by: 2)])
        game.write(number: 5, player: 3, cards: ["Rope", "Library"])
        let before = Solver.solve(game)
        // Fits the other entries, so the solver believes it and builds on it.
        for card in ["Lounge", "Library", "Prof. Plum"] { game.events.append(.hasCard(player: 1, card: card)) }
        XCTAssertNotNil(Solver.solve(game).contradiction, "P1's hand is full without a card from turn 1")
        game.events.removeLast()
        XCTAssertNotEqual(Solver.solve(game), before)
        game.events.removeLast(2)
        XCTAssertEqual(Solver.solve(game), before)
    }

    /// When entries disagree, the sheet shows them all but nothing worked out.
    func testDisagreeingEntriesStopTheDeductions() {
        var game = six([.hasCard(player: 1, card: "Rope"), .hasCard(player: 2, card: "Rope"), .lacksCard(player: 3, card: "Hall")])
        let sheet = Solver.solve(game)
        XCTAssertNotNil(sheet.contradiction)
        XCTAssertEqual(sheet.mark(card: "Rope", owner: 1), .has)
        XCTAssertEqual(sheet.mark(card: "Rope", owner: 2), .has)
        XCTAssertEqual(sheet.mark(card: "Hall", owner: 3), .lacks, "entries after the mistake still show")
        XCTAssertEqual(sheet.mark(card: "Rope", owner: 4), .unknown)
        game.events.removeAll { if case .hasCard(_, 2, _) = $0 { return true } else { return false } }
        XCTAssertNil(Solver.solve(game).contradiction)
        XCTAssertEqual(Solver.solve(game).mark(card: "Rope", owner: 4), .lacks)
    }

    func testContradictionIsReported() {
        var game = makeGame(myCards: myHand)
        game.events.append(.hasCard(player: 1, card: "Wrench"))
        game.events.append(.hasCard(player: 2, card: "Wrench"))
        let sheet = Solver.solve(game)
        XCTAssertNotNil(sheet.contradiction)
        XCTAssertFalse(sheet.isSolved)
    }

    func testCodableRoundTrip() throws {
        var game = makeGame(myCards: myHand)
        game.events.append(.suggestion(Suggestion(suggester: 0, cards: ["Prof. Plum", "Wrench", "Study"], shower: 1, shownCard: "Study")))
        game.events.append(.wrongAccusation(player: 2, cards: ["Mr. Green", "Rope", "Lounge"]))
        let data = try JSONEncoder().encode(game)
        XCTAssertEqual(try JSONDecoder().decode(Game.self, from: data), game)
    }

    // MARK: Versions

    func testEveryVersionHasItsOwnFullSetOfCards() {
        let counts = Edition.all.map { [$0.suspects.count, $0.weapons.count, $0.rooms.count] }
        XCTAssertEqual(counts, [[6, 6, 9], [6, 6, 9], [6, 6, 9], [6, 6, 9], [6, 9, 9], [6, 6, 9], [6, 6, 9], [10, 8, 12]])
        for edition in Edition.all {
            XCTAssertEqual(Set(edition.cards.map(\.name)).count, edition.cards.count, "\(edition.name) repeats a card")
        }
        XCTAssertEqual(Set(Edition.all.map(\.name)).count, Edition.all.count)
    }

    func testStarWarsUsesItsOwnWords() {
        let players = (0..<3).map { Player(name: "P\($0)", handSize: 6) }
        var game = Game(edition: .starWars, players: players, me: 0, myCards: [])
        for planet in Edition.starWars.suspects.dropFirst() { game.events.append(.hasCard(player: 1, card: planet)) }
        let sheet = Solver.solve(game)
        XCTAssertEqual(sheet.solution(for: .suspect)?.name, "Alderaan")
        XCTAssertEqual(sheet.reason(card: "Alderaan", owner: sheet.envelope), "Every other planet is ruled out.")
    }

    /// Star Wars with four players: 4 cards each and 2 face up.
    func testFaceUpCardsAreRuledOutForEveryone() {
        let sizes = Game.defaultHandSizes(playerCount: 4, edition: .starWars, leftovers: .faceUp)
        XCTAssertEqual(sizes, [4, 4, 4, 4])
        let players = sizes.enumerated().map { Player(name: "P\($0.offset)", handSize: $0.element) }
        let mine = ["Bespin", "X-Wing", "War Room", "Overbridge"]
        XCTAssertFalse(Game.setupProblems(edition: .starWars, players: players, me: 0, myCards: mine,
                                          leftovers: .faceUp, asideCards: ["Endor"]).isEmpty)
        XCTAssertFalse(Game.setupProblems(edition: .starWars, players: players, me: 0, myCards: mine,
                                          leftovers: .faceUp, asideCards: ["Endor", "Bespin"]).isEmpty)
        let game = Game(edition: .starWars, players: players, me: 0, myCards: mine,
                        aside: 2, asideCards: ["Endor", "Escape Pod"])
        let sheet = Solver.solve(game)
        XCTAssertNil(sheet.contradiction)
        for owner in 0...sheet.envelope { XCTAssertEqual(sheet.mark(card: "Endor", owner: owner), .lacks) }
        XCTAssertEqual(sheet.mark(card: "Endor", owner: game.pile!), .has)
        XCTAssertEqual(sheet.mark(card: "Tatooine", owner: game.pile!), .lacks)
    }

    /// Harry Potter with four players: 2 cards face down, unknown at first.
    func testFaceDownCardsStayUnknownUntilSeen() {
        let players = (0..<4).map { Player(name: "P\($0)", handSize: 4) }
        var game = Game(edition: .harryPotter, players: players, me: 0,
                        myCards: ["Draco Malfoy", "Portkey", "Library", "Owlery"], aside: 2)
        // Nobody could show it, so it's the answer or one of those two.
        game.events.append(.suggestion(Suggestion(suggester: 0, cards: ["Lucius Malfoy", "Mandrake", "Great Hall"], shower: nil)))
        var sheet = Solver.solve(game)
        XCTAssertEqual(sheet.mark(card: "Mandrake", owner: sheet.envelope), .unknown)
        game.events.append(.hasCard(player: game.pile!, card: "Lucius Malfoy"))
        game.events.append(.hasCard(player: game.pile!, card: "Great Hall"))
        sheet = Solver.solve(game)
        XCTAssertEqual(sheet.solution(for: .weapon)?.name, "Mandrake")
    }

    func testGamesSavedBeforeVersionsStillOpen() throws {
        let json = """
        {"edition":{"name":"Classic","suspects":["A"],"weapons":["B"],"rooms":["C"]},"players":[],"me":0,"events":[]}
        """
        let game = try JSONDecoder().decode(Game.self, from: Data(json.utf8))
        XCTAssertEqual(game.aside, 0)
        XCTAssertNil(game.pile)
        XCTAssertEqual(game.edition.word(for: .weapon).many, "Weapons")
    }

    /// Play many random games with truthful answers and check the solver
    /// never contradicts itself or marks anything that isn't true.
    func testRandomGamesAreSoundAndUsuallySolve() {
        var rng = SeededGenerator(seed: 42)
        var solvedCount = 0
        // Every version, with every number of players.
        // A custom one can be small and uneven, so those are here too.
        let small = custom(3, 3, 3), uneven = custom(4, 14, 12)
        let setups = (Edition.all + [small, uneven]).flatMap { edition in (3...6).map { (edition, $0) } }
        let games = setups.count
        for (edition, playerCount) in setups {
            let truth = Deal.random(edition: edition, playerCount: playerCount, using: &rng)
            let sizes = Game.defaultHandSizes(playerCount: playerCount, edition: edition, leftovers: edition.leftovers)
            let players = sizes.enumerated().map { Player(name: "P\($0.offset)", handSize: $0.element) }
            let faceUp = edition.leftovers == .faceUp ? truth.aside : []
            XCTAssertEqual(Game.setupProblems(edition: edition, players: players, me: 0, myCards: truth.hands[0],
                                              leftovers: edition.leftovers, asideCards: faceUp), [])
            var game = Game(edition: edition, players: players, me: 0, myCards: truth.hands[0],
                            aside: truth.aside.count, asideCards: faceUp)
            var sheet = Solver.solve(game)
            for turn in 0..<60 where !sheet.isSolved {
                let suggester = turn % playerCount
                let picks = Category.allCases.map { edition.cards(in: $0).randomElement(using: &rng)!.name }
                var shower: Int?
                var shown: String?
                var p = (suggester + 1) % playerCount
                while p != suggester {
                    let matching = picks.filter { truth.hands[p].contains($0) }
                    if let card = matching.randomElement(using: &rng) {
                        shower = p
                        if suggester == 0 { shown = card }
                        break
                    }
                    p = (p + 1) % playerCount
                }
                game.events.append(.suggestion(Suggestion(suggester: suggester, cards: picks, shower: shower, shownCard: shown)))
                sheet = Solver.solve(game)
                XCTAssertNil(sheet.contradiction, sheet.contradiction ?? "")
                assertSound(sheet, truth: truth)
                let advice = Advisor.advise(game, sheet: sheet)
                XCTAssertTrue(advice.isSolved || advice.ask.count == 3)
            }
            if sheet.isSolved {
                solvedCount += 1
                for category in Category.allCases {
                    XCTAssertTrue(truth.envelope.contains(sheet.solution(for: category)!.name))
                }
            }
        }
        XCTAssertGreaterThan(solvedCount, games / 4)
    }

    func assertSound(_ sheet: Sheet, truth: Deal, file: StaticString = #filePath, line: UInt = #line) {
        for card in sheet.cards {
            for owner in 0..<sheet.ownerCount {
                let holds = owner == sheet.envelope ? truth.envelope.contains(card.name)
                    : (owner > sheet.envelope ? truth.aside : truth.hands[owner]).contains(card.name)
                switch sheet.mark(card: card.name, owner: owner) {
                case .has: XCTAssertTrue(holds, "\(card.name) wrongly marked for \(owner)", file: file, line: line)
                case .lacks: XCTAssertFalse(holds, "\(card.name) wrongly crossed off for \(owner)", file: file, line: line)
                case .unknown: break
                }
            }
        }
    }

    func custom(_ suspects: Int, _ weapons: Int, _ rooms: Int, name: String = "Mine") -> Edition {
        Edition.custom(name: name, words: [], cards: [
            (0..<suspects).map { "Suspect \($0)" }, (0..<weapons).map { "Weapon \($0)" }, (0..<rooms).map { "Room \($0)" },
        ])
    }

    func testCustomVersionIsTidiedAndNamed() {
        let edition = Edition.custom(name: "  Haunted  House ", words: ["Ghost", " ", "City"],
                                     cards: [["Casper ", "", " Slimer", "Moaning  Myrtle"], ["A", "B", "C"], ["D", "E", "F"]])
        XCTAssertEqual(edition.name, "Haunted House")
        XCTAssertEqual(edition.suspects, ["Casper", "Slimer", "Moaning Myrtle"])
        XCTAssertEqual(edition.word(for: .suspect).many, "Ghosts")
        XCTAssertEqual(edition.word(for: .weapon).many, "Weapons")
        XCTAssertEqual(edition.word(for: .room).many, "Cities")
        XCTAssertNil(edition.problem(taken: Edition.all.map(\.name)))
    }

    func testCustomVersionProblems() {
        XCTAssertEqual(custom(3, 3, 3, name: " ").problem(taken: []), "Give this version a name")
        XCTAssertEqual(custom(3, 3, 3, name: "star wars").problem(taken: ["Star Wars"]), "star wars is already in the list")
        XCTAssertEqual(custom(1, 3, 3).problem(taken: []), "Add 2 more suspects")
        XCTAssertEqual(custom(3, 3, 2).problem(taken: []), "Add 1 more room")
        XCTAssertEqual(custom(10, 10, 11).problem(taken: []), "Take out 1: 30 cards is the most")
        XCTAssertNil(custom(10, 10, 10).problem(taken: []))
        let twice = Edition.custom(name: "Mine", words: [], cards: [["Rose", "B", "C"], ["D", "E", "F"], ["G", "H", "rose"]])
        XCTAssertEqual(twice.problem(taken: []), "rose is there twice")
    }

    /// The sheet circles a name once the answer must be that card, and
    /// crosses it out once someone holds it.
    func testCardNobodyHasIsTheAnswerAndHeldCardIsNot() {
        let players = zip(["Me", "Ann", "Bo"], [6, 6, 6]).map { Player(name: $0, handSize: $1) }
        var game = Game(players: players, me: 0,
                        myCards: ["Mr. Green", "Knife", "Rope", "Hall", "Study", "Lounge"])
        game.events += [.lacksCard(player: 1, card: "Col. Mustard"), .lacksCard(player: 2, card: "Col. Mustard")]
        let sheet = Solver.solve(game)
        XCTAssertNil(sheet.contradiction)
        XCTAssertEqual(sheet.mark(card: "Col. Mustard", owner: sheet.envelope), .has)
        XCTAssertEqual(sheet.mark(card: "Mr. Green", owner: sheet.envelope), .lacks)
        XCTAssertEqual(sheet.mark(card: "Miss Scarlet", owner: sheet.envelope), .lacks)
        XCTAssertEqual(sheet.mark(card: "Wrench", owner: sheet.envelope), .unknown)
        XCTAssertEqual(sheet.reason(card: "Mr. Green", owner: sheet.envelope), "You have it.")
        XCTAssertEqual(sheet.reason(card: "Wrench", owner: 0), "All 6 of your cards are already known.")
    }
}

struct Deal {
    var hands: [[String]]
    var envelope: [String]
    /// Cards left over and put aside, in versions that do that.
    var aside: [String] = []

    static func random<G: RandomNumberGenerator>(edition: Edition, playerCount: Int, using rng: inout G) -> Deal {
        let envelope = Category.allCases.map { edition.cards(in: $0).randomElement(using: &rng)!.name }
        let rest = edition.cards.map(\.name).filter { !envelope.contains($0) }.shuffled(using: &rng)
        var hands = Array(repeating: [String](), count: playerCount)
        let dealt = edition.leftovers == .dealt ? rest.count : rest.count / playerCount * playerCount
        for (i, card) in rest.prefix(dealt).enumerated() { hands[i % playerCount].append(card) }
        return Deal(hands: hands, envelope: envelope, aside: Array(rest.dropFirst(dealt)))
    }
}

/// Deterministic generator so the random-game test is repeatable.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
