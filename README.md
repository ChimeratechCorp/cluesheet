# Clue Sheet

An iPhone app that replaces the paper detective notepad in the board game Clue (Cluedo).
You enter what happens at the table, and the app crosses off cards, works out who holds
what.

## What it does

- **Title screen:** Continue your saved game, or New Game. The ? opens Help, with the
  deductions that solve a sheet, tips on playing and what every mark means, and the cog opens Settings.
- **New game**, in three short screens:
  1. **Version:** Classic Clue, Clue (2023), Star Wars, Harry Potter, The Office, The
     Simpsons, Cluedo (UK) or Master Detective. Or make a **Custom Game**: type
     in the cards, or copy a version and change what's different; it's saved for next time.
     The version sets every card in the app, and what the
     cards are called (Star Wars has planets and vehicles). The lists are in `Cards.swift`.
  2. **Players:** names in turn order, hand sizes (filled in for you), and which one is you.
     When the cards don't divide evenly, choose whether the leftovers are dealt out, face up
     or face down; it starts on that version's own rule. Cards put aside get their own
     column on the sheet.
  3. **Your cards:** tap the ones in your hand, and any that lie face up.
- **Settings:** match the system's light or dark mode or pick one, the Helper,
  the "?" marks and small numbers on or off, your name, keep the screen on, haptics, and
  Send Feedback and Report a Bug, which start an email (the address is in `Feedback.swift`). **About**, also on the title screen, shows why the app
  was made, from `ClueSheet/About.txt`.
- **The sheet:** a row for every suspect, weapon and room, and a column for every player.
  ✓ means that player has the card, ✗ means they don't, blank means not known yet. Tap any square to record something you learned yourself.
- **Log turn:** after each suggestion, pick who suggested, the three cards, and who showed
  a card (or nobody). If you made the suggestion, also pick the card you were shown.
  Players asked before the one who showed are recorded as having none of the three.
  Wrong accusations can be logged too.
- **Log a turn on the sheet:** tap the name of whoever is asking, then the three cards in
  the column of whoever showed one. Players in between get an X on all three.
- **Hide the sheet:** the eye in the toolbar covers the sheet and notes at once. Hold
  the cover for 3 seconds to bring them back.
- **Bigger sheet:** unfolded, the button in the top left corner slides Notes, History
  and Tips away, and the sheet fills the screen.
- **Player colors:** tap a player's name, then the small color wheel.
- **Name marks:** tap a card name to cross it out, again to circle it, again to clear it.
- **History:** every entry, newest first. Swipe to delete a mistake and the sheet is
  recalculated. If entries contradict each other, a red warning tells you what
  conflicts and offers to undo, and nothing is worked out until it's fixed.
- **Helper switch** (⋯ menu, on by default): when on, the sheet fills in everything that
  follows from your entries, such as X'ing out the rest of a column once a player's whole
  hand is known. When off, it shows only what you entered, like a paper sheet.
- **Small numbers:** every column has its own count: 1 for the first card that player
  showed, 2 for the second. The squares with the same number are the cards it might have
  been. Tap a square to cross out a number once you know it wasn't that card. When only
  one square with a number is left, that's the card the player showed: check it off
  yourself, or let the Helper do it.
- **Tips:** what to ask next and why, which cards players probably hold (a "?" in the
  square), and when few enough answers are left to consider guessing. Tips are good bets,
  not proof, so they never fill in an X or a check. They need the Helper to be on.
- **Your own numbers:** tap a square and choose Write a number, then pick the cards that
  share it. It means that player has at least one of them. The solver uses it, and it's
  listed in the history.
- **Notes:** a blank notepad for hunches and reminders.
- **iPhone Duo (foldable):** unfolded, the screen splits in two: notes on the left, the
  clue sheet on the right. Opened wide, the split sits on the fold. A switch at
  the top of the left half flips it to the history or tips. Folded, the sheet has the whole
  screen, notes and history are in the bar, and tips are in the ⋯ menu.
- The game and notes are saved automatically, so closing the app doesn't lose them.

### How it deduces

The logic lives in the `ClueEngine` Swift package, separate from the app so it can be
tested on any computer. It repeatedly applies these rules until nothing changes:

1. Every card has exactly one owner (a player or the envelope).
2. Every player holds exactly their hand size.
3. The envelope holds exactly one suspect, one weapon and one room (or that version's
   three kinds of card).
4. A player who showed a card for a suggestion holds at least one of those three; once
   two are ruled out, it must be the third.
5. A wrong accusation means the envelope doesn't hold all three of those cards.

Then it settles each square that's still blank by search: if no complete deal of the cards
fits every entry with the square one way, the other way is certain. That finds everything
that can be proved, even when it takes several turns together. Tap a square to see why it's
marked.

## Project layout

```
ClueSheet.xcodeproj    Xcode project for the iPhone app
ClueSheet/             The app's SwiftUI screens
ClueEngine/            Swift package with the deduction logic and its tests
.github/workflows/     Checks GitHub runs on every push
```

## Running it on a Mac

You need a Mac with **Xcode 27.1 or later** (free from the Mac App Store). The app needs
iOS 27.1 or later, the version the iPhone Duo shipped with.

1. Get the code: in Terminal, run
   `git clone https://github.com/ChimeratechCorp/cluesheet.git`
   (or on GitHub click **Code → Download ZIP** and unzip it).
2. Double-click `ClueSheet.xcodeproj` to open it in Xcode.
3. At the top of the Xcode window, pick an iPhone simulator (for example "iPhone Duo")
   and press the ▶ Run button. The app opens in the simulator.

### On your own iPhone

1. In Xcode, open **Settings → Accounts** and sign in with your Apple ID (a free account
   works; a paid developer account lets the app run for more than 7 days at a time).
2. Click the blue **ClueSheet** project at the top of the file list, choose the
   **ClueSheet** target, open **Signing & Capabilities**, and pick your account under
   **Team**. If Xcode says the bundle identifier is taken, change
   `com.chimeratech.cluesheet` to something unique, such as `com.yourname.cluesheet`.
3. Plug in your iPhone, unlock it, and choose it at the top of the Xcode window.
4. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode** if asked,
   then press ▶ Run.
5. The first time, the iPhone may ask you to trust the developer: go to
   **Settings → General → VPN & Device Management** and trust your Apple ID.

## Testing the deduction logic

The engine tests run on macOS or Linux with Swift 5.9 or later:

```
cd ClueEngine
swift test
```

GitHub also runs these tests and builds the iPhone app on every push (see the
**Actions** tab), so you can tell the code compiles even without a Mac.

## Card names

The classic card set is built in (Miss Scarlet, Col. Mustard, Mrs. White, Mr. Green,
Mrs. Peacock, Prof. Plum; Candlestick, Knife, Lead Pipe, Revolver, Rope, Wrench; and the
nine rooms). Other editions rename cards; to change them, edit `Edition.classic` in
`ClueEngine/Sources/ClueEngine/Cards.swift`.
