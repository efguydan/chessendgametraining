import Foundation

/// What the app does with the player's data. Change it together with the code it describes.
enum PrivacyPolicy {
    static let blocks: [TextPage.Block] = [
        .text("Last updated on 27 December 2026"),
        .text(
            "The app has no accounts, no ads and no analytics. Its developer does not collect any data about you, "
                + "unless you test a beta version with TestFlight."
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

        .heading("Ratings"),
        .text("Apple handles ratings and reviews in the App Store. Apple's own privacy policy applies."),
        .link("Privacy policy of Apple", URL(string: "https://www.apple.com/legal/privacy/")!),

        .heading("Crash reports and statistics"),
        .text(
            "The app does not send any. If you chose in the settings of your device to share data with app developers, "
                + "Apple passes on its own crash reports and combined usage statistics, without your name."
        ),

        .heading("TestFlight"),
        .text(
            "TestFlight is Apple's app for testing beta versions. While you test, Apple collects crash reports and "
                + "usage information and shares them with the developer. This includes your device model, an "
                + "identifier for your device, your system version and language, and how often you use the app. You "
                + "cannot turn this off, whatever you chose in the settings of your device."
        ),
        .text(
            "If you send feedback, Apple and the developer also get your comments, your screenshots and more details "
                + "about your device, such as its time zone and battery level. If you were invited by email, the "
                + "developer sees your name and that address. If you joined through a public link, the developer sees "
                + "neither, unless you add an email address to your feedback."
        ),
        .text(
            "The developer uses all of this only to improve the app and to answer you, and passes it on to nobody. "
                + "Apple keeps feedback for one year, and may keep crash reports and usage information until bugs are "
                + "fixed. The developer keeps none of it for longer."
        ),
        .text(
            "To have your data deleted, write to the developer. TestFlight shows the email address on the app's page, "
                + "under App Details. If you joined through a public link, say which feedback is yours, because your "
                + "name is not on it."
        ),
        .link("Privacy in TestFlight", URL(string: "https://www.apple.com/legal/privacy/data/en/test-flight/")!),

        .heading("Questions"),
        .text("Ask them on GitHub, where everybody can read them. Please leave out anything personal."),
        .link("Report a problem", AppInfo.issues)
    ]
}
