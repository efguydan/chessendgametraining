import SwiftUI

/// Everybody whose work is in the app, with their terms.
struct CreditsScreen: View {
    @State private var openCredit: String?
    @State private var showsLibraries = false

    var body: some View {
        ScrollingPage(title: "Credits") {
            RowGroup {
                ForEach(Credit.all) { credit in
                    if credit.id != Credit.all.first?.id { RowDivider() }
                    if credit.text != nil {
                        LinkRow(title: credit.name, detail: credit.detail, value: credit.licence) {
                            openCredit = credit.id
                        }
                    } else {
                        RowText(title: credit.name, detail: credit.detail)
                            .padding(.horizontal, RowMetrics.margin)
                            .padding(.vertical, Spacing.small)
                            .frame(minHeight: 60)
                            .accessibilityElement(children: .combine)
                    }
                }
            }
            RowGroup {
                LinkRow(title: "Code libraries", value: "Apache-2.0") { showsLibraries = true }
            }
        }
        .navigationDestination(item: $openCredit) { name in
            TextPage(title: name, blocks: Credit.all.first { $0.id == name }?.text?() ?? [])
        }
        .navigationDestination(isPresented: $showsLibraries) {
            TextPage(title: "Code libraries", blocks: Self.libraries)
        }
    }

    private static let libraries: [TextPage.Block] =
        [.text("The app contains these libraries, unchanged, under the Apache License 2.0.")]
        + CodeLibrary.all.flatMap { [TextPage.Block.heading($0.name), .text($0.notice)] }
        + [
            .heading("Apache License 2.0"), .file(.apache),
            .heading("ThreeTen"),
            .text("Parts of how Kotlin handles time come from ThreeTen, under this licence."),
            .file(.threeTenBSD)
        ]
}
