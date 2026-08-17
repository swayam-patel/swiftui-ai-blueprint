//
//  APIConfig.swift
//  AIIntegrationBlueprint
//
//  ============================================================================
//  HANDLING THE API KEY — READ THIS BEFORE SHIPPING
//  ============================================================================
//
//  This blueprint reads the API key from an Xcode build setting / Info.plist
//  entry purely so the demo runs with zero setup ceremony beyond "paste your
//  key in one place." That approach is fine for a local blueprint you're
//  studying, but it is NOT safe for a shipped App Store app, because anyone
//  can extract strings (and Info.plist values) from a compiled IPA.
//
//  For a real production app, do ONE of the following instead:
//
//  1. (Recommended) Proxy through your own backend. The client calls your
//     server, your server holds the API key server-side and calls
//     Anthropic/OpenAI. The key never ships inside the app binary at all.
//
//  2. If you must call the provider directly from the client (e.g. an
//     internal tool, not a public App Store app), at minimum store the key
//     in the Keychain (not UserDefaults, not a plist checked into git) and
//     inject it at runtime via a build configuration that isn't committed.
//
//  This file's job is just to centralize *where* the key comes from, so
//  swapping between "hardcoded for local testing" and "fetched from
//  Keychain" or "proxied through my backend" is a one-file change.
//

import Foundation

enum APIProvider {
    case anthropic
    case openAI
    case gemini
}

enum APIConfig {
    /// Which provider LLMService should call. Flip this to switch providers
    /// without touching any other file.
    static let activeProvider: APIProvider = .gemini

    /// The model identifier sent in each request.
    static let anthropicModel = "claude-sonnet-4-5"
    static let openAIModel = "gpt-4o-mini"
    static let geminiModel = "gemini-3.5-flash-lite"

    /// Reads `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` from Info.plist.
    ///
    /// SETUP: In your target's Info.plist, add a key (e.g. "ANTHROPIC_API_KEY")
    /// whose value is `$(ANTHROPIC_API_KEY)`, then define ANTHROPIC_API_KEY as
    /// a User-Defined build setting (Target > Build Settings > + > Add User-
    /// Defined Setting) so the raw key never appears in source control. For
    /// local development, an even simpler swap is to read from
    /// `ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"]` via an
    /// Xcode scheme environment variable — nothing touches disk in the repo.
    static func apiKey(for provider: APIProvider) throws -> String {
        let infoPlistKey: String
        switch provider {
        case .anthropic: infoPlistKey = "ANTHROPIC_API_KEY"
        case .openAI: infoPlistKey = "OPENAI_API_KEY"
        case .gemini: infoPlistKey = "GEMINI_API_KEY"
        }

        // Try the environment first (handy for local dev / previews),
        // then fall back to Info.plist.
        if let envKey = ProcessInfo.processInfo.environment[infoPlistKey], !envKey.isEmpty {
            return envKey
        }

        guard
            let plistKey = Bundle.main.object(forInfoDictionaryKey: infoPlistKey) as? String,
            !plistKey.isEmpty,
            !plistKey.hasPrefix("$(") // unresolved build variable
        else {
            throw AppError.invalidInput(
                "No API key configured. Set \(infoPlistKey) as a build setting — see APIConfig.swift."
            )
        }

        return plistKey
    }
}
