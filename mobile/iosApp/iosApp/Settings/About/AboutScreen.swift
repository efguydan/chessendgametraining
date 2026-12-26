@preconcurrency import EndgameCore
import StoreKit
import SwiftUI

/// What the app is, where to get help, and the terms it comes under.
struct AboutScreen: View {
    private enum Page: Hashable { case privacy, licence, credits }

    @State private var page: Page?
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollingPage(title: "About") {
            identity
            RowGroup(title: "Help") {
                LinkRow(title: "Report a problem", destination: .outside) { openURL(AppInfo.issues) }
                RowDivider()
                LinkRow(title: "Privacy policy") { page = .privacy }
                RowDivider()
                LinkRow(title: "Rate the app", destination: .outside) { requestReview() }
            }
            RowGroup(title: "Open source") {
                LinkRow(title: "Source code", value: "GPL-3.0", destination: .outside) { openURL(AppInfo.source) }
                RowDivider()
                LinkRow(title: "Licence") { page = .licence }
                RowDivider()
                LinkRow(title: "Credits") { page = .credits }
            }
            notes
        }
        .navigationDestination(item: $page) { page in
            switch page {
            case .privacy: TextPage(title: "Privacy policy", blocks: PrivacyPolicy.blocks)
            case .licence: TextPage(title: "Licence", blocks: [.file(.gpl)])
            case .credits: CreditsScreen()
            }
        }
    }

    private var identity: some View {
        VStack(spacing: 2) {
            PieceTile(piece: Piece(kind: .king, side: .white), size: 84, radius: Radius.largeCard)
                .padding(.bottom, 10)
            Text(AppInfo.name)
                .textStyle(.goal)
                .foregroundStyle(palette.ink)
            Text(AppInfo.version())
                .textStyle(.detail)
                .foregroundStyle(palette.inkSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.small)
        .padding(.bottom, 6)
        .accessibilityElement(children: .combine)
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(
                "Based on Chess Endgame Training by supertorpe and contributors, modified in 2026. "
                    + "This app is not affiliated with them."
            )
            Text(
                "Free software under the GPL-3.0, with no warranty. You may share and change it under the same licence."
            )
        }
        .textStyle(.note)
        .lineSpacing(3)
        .foregroundStyle(palette.inkSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, RowMetrics.margin)
        .padding(.top, 2)
    }
}
