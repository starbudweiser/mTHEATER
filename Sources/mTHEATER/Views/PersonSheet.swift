import SwiftUI

struct PersonSheetOverlay: View {
    @ObservedObject var store: TheaterStore
    let person: PersonDetails

    private var lang: AppLanguage { store.language }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { store.closePerson() }

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    CastAvatarView(
                        member: CastMember(
                            id: person.id,
                            name: person.name,
                            role: person.role,
                            profileImageURL: person.profileImageURL,
                            detailURL: nil,
                            tmdbPersonID: nil,
                            tvmazePersonID: nil
                        ),
                        size: 52
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        Text(person.name)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(SandFlatTheme.textPrimary)
                        HStack(spacing: 6) {
                            FlatTag(text: person.role)
                            FlatTag(text: "\(person.sourcePortal) · \(lang.codeUpper)", tone: .accent)
                            if person.isTranslatedFromEnglish {
                                FlatTag(text: L10n.t("badge.translated", lang), tone: .warn)
                            }
                        }
                    }

                    Spacer()

                    if store.isLoadingPerson {
                        ProgressView().controlSize(.small)
                    }

                    Button {
                        store.closePerson()
                    } label: {
                        Label(L10n.t("close", lang), systemImage: "xmark")
                    }
                    .buttonStyle(FlatMatButtonStyle(variant: .secondary, compact: true))
                    .keyboardShortcut(.escape, modifiers: [])
                }

                FlatMatCard(title: L10n.t("person.bio", lang)) {
                    ScrollView {
                        Text(person.biography)
                            .font(.system(size: 12.5))
                            .lineSpacing(3)
                            .foregroundStyle(SandFlatTheme.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 160)
                }

                if !person.credits.isEmpty {
                    FlatMatCard(title: L10n.t("person.credits", lang)) {
                        VStack(spacing: 5) {
                            ForEach(person.credits) { c in
                                HStack {
                                    Text(c.title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(SandFlatTheme.textPrimary)
                                    Text("(\(c.role))")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(SandFlatTheme.textSecondary)
                                    Spacer()
                                    Text(c.dateText)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(SandFlatTheme.textSecondary)
                                }
                                if c.id != person.credits.last?.id {
                                    Divider().overlay(SandFlatTheme.borderSubtle)
                                }
                            }
                        }
                    }
                }
            }
            .padding(18)
            .frame(width: 540)
            .background(SandFlatTheme.windowBackground, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    .strokeBorder(SandFlatTheme.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.28), radius: 24, y: 12)
        }
    }
}
