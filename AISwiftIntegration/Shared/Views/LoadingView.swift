//
//  LoadingView.swift
//  AIIntegrationBlueprint
//
//  A tiny reusable loading indicator so both demos render loading state
//  identically. Kept in Shared/ because it has zero knowledge of either
//  feature — a good sign it belongs outside both feature modules.
//

import SwiftUI

struct LoadingView: View {
    var message: String = "Loading…"

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
    }
}

#Preview {
    LoadingView(message: "Classifying image…")
}
