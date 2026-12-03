//
//  PrivacyPolicyView.swift
//  Pock
//

import SwiftUI

struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(Self.sections) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.title)
                            .font(.app(size: AppType.headline, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(section.body)
                            .font(.app(size: AppType.subhead, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
    }

    private struct Section: Identifiable {
        var id: String
        var title: LocalizedStringKey
        var body: LocalizedStringKey
    }

    private static let sections: [Section] = [
        Section(
            id: "data",
            title: "Your data stays with you",
            body: "Pock does not create an account or run a Pock server. Money records stay on this iPhone unless you turn on iCloud Backup."
        ),
        Section(
            id: "stores",
            title: "What Pock stores",
            body: "Transactions, budgets, goals, trips, assets, accounts, notification settings, and the name and age you enter. That data is used to show your balances, insights, and reminders."
        ),
        Section(
            id: "icloud",
            title: "iCloud Backup",
            body: "If iCloud Backup is on, Pock copies that data into your iCloud container. Apple stores it under your Apple ID. Pock cannot read another person’s backup."
        ),
        Section(
            id: "lock",
            title: "PIN and Face ID",
            body: "Your PIN stays on this iPhone and is not included in iCloud Backup. Face ID never leaves the device. If you forget your PIN, you can reset it after confirming with Face ID, Touch ID, or your device passcode."
        ),
        Section(
            id: "camera",
            title: "Camera and photos",
            body: "Receipt and statement scans are read on this iPhone. Photos and camera frames are not uploaded. If you turn on Improve scan with cloud (Pock Plus), only OCR text and amounts leave the device — never the image."
        ),
        Section(
            id: "siri",
            title: "Siri, widgets, and shortcuts",
            body: "These can log spending or show a balance using the same local data. They do not send it to Pock."
        ),
        Section(
            id: "purchases",
            title: "Purchases",
            body: "Pock Plus is billed by Apple. Apple handles payment. Pock only learns whether this Apple ID is subscribed."
        ),
        Section(
            id: "sharing",
            title: "Sharing",
            body: "If you recommend Pock or share a recap image, you pick the destination. Pock does not post on your behalf."
        ),
        Section(
            id: "tracking",
            title: "No tracking",
            body: "Pock does not use analytics SDKs, advertising identifiers, or tracking pixels."
        ),
        Section(
            id: "children",
            title: "Children",
            body: "Pock is for people 13 and older."
        ),
    ]
}

#Preview {
    NavigationStack {
        PrivacyPolicyView()
    }
}
