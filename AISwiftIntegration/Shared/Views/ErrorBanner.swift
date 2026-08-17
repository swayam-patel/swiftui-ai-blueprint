//
//  ErrorBanner.swift
//  AIIntegrationBlueprint
//
//  Reusable error presentation. Takes an `AppError` (see ViewState.swift)
//  so every feature displays failures the same way, with an optional retry.
//

import SwiftUI

struct ErrorBanner: View {
    let error: AppError
    var onRetry: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.orange)

            Text(error.userMessage)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.primary)

            if let onRetry {
                Button("Try Again", action: onRetry)
                    .buttonStyle(.bordered)
            }
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.orange.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }
}

#Preview {
    ErrorBanner(error: .network("The internet connection appears to be offline.")) {}
}
