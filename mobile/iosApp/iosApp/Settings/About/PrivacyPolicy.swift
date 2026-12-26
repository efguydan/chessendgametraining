import Foundation

/// What the app does with the player's data. Change it together with the code it describes.
enum PrivacyPolicy {
    static let blocks: [TextPage.Block] = [
        .text("Last updated on 26 December 2026"),
        .text(
            "The app has no accounts, no ads and no analytics. Its developer does not collect any data about you."
        ),

        .heading("On your device"),
        .text(
            "Your results and settings are saved on your device. They are part of your device's backup, if you make "
                + "one. Deleting the app deletes them from the device."
        ),

        .heading("iCloud"),
        .text(
            "When iCloud sync is on, your results are also kept in your own iCloud account, so your other devices can "
                + "use them. The developer cannot see them. Your settings are not synced."
        ),
        .text(
            "You can turn sync off in Settings. The copy that is already in iCloud then stays there. To clear it, "
                + "choose Reset progress while sync is on. This also clears your results on your devices that sync."
        ),

        .heading("Lichess"),
        .text(
            "When Tablebase is on and seven or fewer pieces are left, the app asks the website Lichess for the best "
                + "move. It sends the position, and the name and version of this app. The rest of the request says "
                + "nothing about you, your results or your language. Like any website, Lichess also sees your IP "
                + "address. You can turn Tablebase off in Settings, and the app then finds every move on your device."
        ),
        .text("\u{201C}Analyse on Lichess\u{201D} opens the position on the Lichess website, in your browser."),
        .link("Privacy policy of Lichess", URL(string: "https://lichess.org/privacy")!),

        .heading("Tips and ratings"),
        .text(
            "Apple handles tips and ratings. The developer never sees your payment details, and learns how many tips "
                + "were left but not who left them. Apple's own privacy policy applies."
        ),
        .link("Privacy policy of Apple", URL(string: "https://www.apple.com/legal/privacy/")!),

        .heading("Crash reports"),
        .text(
            "The app does not send any. If you chose in the settings of your device to share data with app developers, "
                + "Apple passes on its own crash reports, without your name."
        ),

        .heading("Questions"),
        .text("Ask them on GitHub, where everybody can read them. Please leave out anything personal."),
        .link("Report a problem", AppInfo.issues)
    ]
}
