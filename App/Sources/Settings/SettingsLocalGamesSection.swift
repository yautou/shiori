// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at
// https://mozilla.org/MPL/2.0/.

#if os(iOS)
import SwiftUI
import UIKit

/// Settings › Local Games: the games the player put in Shiori's own folder themselves, what
/// each takes, and a way to look for new ones without relaunching. They play exactly as
/// downloaded games do (same engines, same game page); what's missing is everything Steam
/// does around them.
struct SettingsLocalGamesSection: View {
    @Environment(GameLibrary.self) private var games

    private var local: [LocalGame] { LocalGames.shared.games }

    var body: some View {
        Section {
            ForEach(local) { game in
                LabeledContent {
                    Text(games.record(for: game.appID)?.sizeBytes.formatted(.byteCount(style: .file)) ?? "—")
                        .foregroundStyle(.secondary)
                } label: {
                    Text(game.name).lineLimit(1)
                }
            }
            .onDelete { offsets in
                // Read the games before deleting any: each delete rewrites the list.
                for game in offsets.map({ local[$0] }) {
                    games.delete(appID: game.appID, name: game.name)
                }
            }
            Button {
                games.adoptLocalGames()
            } label: {
                Label("Look for Games", systemImage: "arrow.clockwise")
            }
            Button {
                openInFiles(GameLibrary.gamesDirectory)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Label("Open Games Folder", systemImage: "folder")
                    Text("On My \(UIDevice.current.localizedModel) › Shiori › Games")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Local Games")
        } footer: {
            Text("""
            Put a game's folder in Shiori's Games folder (Files, Finder, or iTunes File Sharing) and it appears here: nothing is copied, and its files stay where you put them. Shiori runs it with the engines it ships and needs no Steam account for it.

            A `local.json` beside the game's files can carry its name, and for KiriKiri the GARbro title that unlocks encrypted archives:
            {"name": "Summer Pockets", "garbro": "Summer Pockets"}
            """)
        }
    }
}
#endif
