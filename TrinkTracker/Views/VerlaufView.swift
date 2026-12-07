import SwiftUI

/// Ansicht „Verlauf“: Diagramme für 7 Tage, 30 Tage, 6 Monate und 1 Jahr.
/// Kopf und Segmentschalter liegen in `RootView`.
///
/// Der Server rechnet, die App zeichnet nur: Kennzahlen und Diagramme kommen
/// fertig als JSON (`?action=verlauf`, Verlauf-Vertrag) und werden vom
/// Guide-Baustein `MhVerlaufAnsicht` gezeichnet. Hier stehen nur die
/// Nutzerwahl und der Anschluss an `VerlaufModell`.
struct VerlaufView: View {
    @Environment(AppStore.self) private var store
    @Environment(VerlaufModell.self) private var verlauf

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Dieselbe Auswahl wie in „Heute“ und „Statistik“: der dort
            // gewählte Nutzer gilt auch hier, ein Wechsel gilt überall.
            if store.users.count > 1 {
                Abschnittskopf("Nutzer")
                FlowLayout {
                    ForEach(store.users) { user in
                        MhAuswahl(user.name, gewaehlt: user.id == store.selectedUserId) {
                            Task { await store.selectUser(user.id) }
                        }
                    }
                }
                .padding(.bottom, Mh.abstand6)
            }

            MhVerlaufAnsicht(
                zustand: verlauf.zustand,
                zeitraeume: VerlaufModell.zeitraeume,
                zeitraum: Binding(
                    get: { verlauf.zeitraum },
                    set: { verlauf.waehle(zeitraum: $0) }
                ),
                onErneut: { verlauf.laden() }
            )
        }
        // Das Laden hängt an der offenen Ansicht: Sie lädt beim Erscheinen
        // frisch und verwirft ihren Stand beim Schließen — ein Eintrag, der
        // danach unter „Heute“ entsteht, zählt beim nächsten Öffnen sicher mit.
        .task { verlauf.laden() }
        .onDisappear { verlauf.verwerfen() }
        .onChange(of: store.selectedUserId) { _, _ in verlauf.laden() }
    }
}
