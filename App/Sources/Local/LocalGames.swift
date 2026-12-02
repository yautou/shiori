// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at
// https://mozilla.org/MPL/2.0/.

import Foundation
import Observation

/// A game the player brought to the device themselves, rather than one Steam delivered.
///
/// It lives where a downloaded game does (`Documents/Games/<appid>-<slug>/`, with `base/`,
/// `saves/`, `patch/` and `game.json`), under an app id in the local range, so scanning,
/// launching, saves and patches treat it like any other game: the engine is read from the
/// files themselves (`EngineDetection`), not from Steam's manifests.
struct LocalGame: Codable, Hashable, Identifiable, Sendable {
    var appID: UInt32
    var name: String
    /// The GARbro title whose CxDec/Hx scheme opens the game's archives. GARbro's database
    /// keys schemes by title, and a local game has no Steam app id to look one up with, so a
    /// KiriKiri title whose `data.xp3` is encrypted needs its title spelled out here.
    var garbroTitle: String?
    var addedAt: Date

    var id: UInt32 { appID }
}

/// `local.json`: an optional file dropped beside a game's own files, for what a folder name
/// can't carry — the title, and the GARbro title that unlocks encrypted KiriKiri archives.
struct LocalGameMetadata: Codable {
    static let fileName = "local.json"

    var name: String?
    var garbro: String?
}

/// What non-isolated code needs to know about local games: that an app id is one of theirs
/// (engine detection, launching, saves), and which GARbro title it was given
/// (`GARbroDatabase`, read off the main actor).
enum LocalGameRegistry {
    /// Steam's app ids stay below this, so a local game's id can never be mistaken for one.
    static let idBase: UInt32 = 0x8000_0000

    static func isLocal(_ appID: UInt32) -> Bool { appID >= idBase }

    /// GARbro titles by app id, kept in step with `LocalGames`.
    nonisolated(unsafe) static var garbroTitles: [UInt32: String] = [:]

    static func garbroTitle(_ appID: UInt32) -> String? {
        isLocal(appID) ? garbroTitles[appID] : nil
    }
}

/// The local games this device has: `local-games.json` in Application Support, beside the
/// library cache it joins in the library.
@MainActor @Observable
final class LocalGames {
    static let shared = LocalGames()

    private(set) var games: [LocalGame] = []

    private static var file: URL {
        URL.shioriSupport.appendingPathComponent("local-games.json")
    }

    private init() {
        guard let data = try? Data(contentsOf: Self.file),
              let saved = try? JSONDecoder().decode([LocalGame].self, from: data)
        else { return }
        games = saved
        publishTitles()
    }

    /// Adds an entry for a folder about to be adopted (`GameLibrary.adopt`): the folder, its
    /// `base/` and its `game.json` come after, so a failed move can be taken back with `remove`.
    @discardableResult
    func add(name: String, garbroTitle: String?) -> LocalGame {
        let game = LocalGame(appID: nextID(), name: name, garbroTitle: garbroTitle?.nilIfBlank, addedAt: .now)
        games.append(game)
        save()
        return game
    }

    func remove(appID: UInt32) {
        guard games.contains(where: { $0.appID == appID }) else { return }
        games.removeAll { $0.appID == appID }
        save()
    }

    /// Changes the GARbro title (a game imported without one whose archives turn out to be
    /// encrypted), keeping the imported files.
    func setGarbroTitle(_ title: String?, for appID: UInt32) {
        guard let index = games.firstIndex(where: { $0.appID == appID }) else { return }
        games[index].garbroTitle = title?.nilIfBlank
        save()
    }

    /// One past the highest id in use, so a deleted game's id is reused by nothing else.
    private func nextID() -> UInt32 {
        (games.map(\.appID).max() ?? LocalGameRegistry.idBase &- 1) &+ 1
    }

    private func save() {
        publishTitles()
        try? FileManager.default.createDirectory(at: URL.shioriSupport, withIntermediateDirectories: true)
        try? JSONEncoder().encode(games).write(to: Self.file, options: .atomic)
    }

    private func publishTitles() {
        LocalGameRegistry.garbroTitles = Dictionary(uniqueKeysWithValues: games.compactMap { game in
            game.garbroTitle.map { (game.appID, $0) }
        })
    }
}

extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
