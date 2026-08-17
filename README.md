# swiftui-ai-blueprint

A clean SwiftUI reference project showing two ways to bring AI into an iOS
app — **on-device** with Core ML, and **cloud-based** with an LLM API —
built side by side with the same MVVM architecture so you can compare them
directly and copy whichever pattern fits your project.

```
📷 Photo picked  ──▶  Core ML classifies it on-device, instantly, offline
💬 Message typed ──▶  LLM API replies over the network, with full context
```

## Why two patterns, not one

Most "AI in iOS" tutorials only show one integration style, which makes it
easy to assume it's the only way. In practice you'll reach for one or the
other depending on the job:

| | On-device (Core ML) | Cloud (LLM API) |
|---|---|---|
| **Runs** | On the phone | On a remote server |
| **Needs network** | No | Yes |
| **Speed** | Milliseconds | ~1–3 seconds |
| **Good for** | Narrow, repeated tasks — classification, detection | Open-ended reasoning, conversation |
| **Cost** | Free (device compute) | Metered per token |
| **Works offline** | Yes | No |

This repo builds both, exactly as you'd wire them into a real app, so the
tradeoffs are visible in code, not just in a table.

## Architecture

Both features share one shape: a **View** that only renders state, a
**ViewModel** that owns state and orchestrates calls, and a **Service** that
talks to Core ML or the network. Neither feature imports from the other.

```mermaid
%%{init: {'theme':'base', 'themeVariables': {'fontSize':'18px'}}}%%
flowchart LR
    A1[ImageClassifierView] --> A2[ImageClassifierViewModel]
    A2 --> A3[ImageClassificationService]
    A3 --> A4[(Vision + Core ML model)]

    B1[ChatView] --> B2[ChatViewModel]
    B2 --> B3[LLMService]
    B3 --> B4[(Claude / OpenAI / Gemini)]
```

*Top row: on-device Core ML pattern. Bottom row: cloud LLM pattern. Same View → ViewModel → Service shape, different Service backend.*

## How a message flows through the chat demo

```mermaid
%%{init: {'theme':'base', 'themeVariables': {'fontSize':'18px'}}}%%
sequenceDiagram
    participant View as ChatView
    participant VM as ChatViewModel
    participant Service as LLMService
    participant API as Provider API

    View->>VM: sendDraft()
    VM->>VM: append user message, state = .loading
    VM->>Service: sendMessage(history:)
    Service->>API: POST request (async/await)
    API-->>Service: JSON response
    Service-->>VM: ChatMessage
    VM->>VM: append reply, state = .success
    VM-->>View: @Published update → re-render
```

## How a photo flows through the Core ML demo

```mermaid
%%{init: {'theme':'base', 'themeVariables': {'fontSize':'18px'}}}%%
sequenceDiagram
    participant View as ImageClassifierView
    participant VM as ImageClassifierViewModel
    participant Service as ImageClassificationService
    participant Vision as Vision + Core ML

    View->>VM: photo picked
    VM->>VM: state = .loading
    VM->>Service: classify(image:)
    Service->>Vision: VNImageRequestHandler.perform
    Vision-->>Service: classification results
    Service-->>VM: [ClassificationResult]
    VM->>VM: state = .success
    VM-->>View: @Published update → re-render
```

Note the two sequences are structurally identical — a network call swapped
for an on-device inference call. That symmetry is the point of this repo.

## Project structure

```
Sources/
├── App/                    — entry point, TabView hosting both demos
├── CoreMLDemo/              Pattern 1
│   ├── Models/
│   ├── Services/            ← ImageClassificationService.swift, start here
│   ├── ViewModels/
│   └── Views/
├── LLMChatDemo/              Pattern 2
│   ├── Models/
│   ├── Services/             ← LLMService.swift, start here
│   ├── ViewModels/
│   └── Views/
└── Shared/                  — ViewState, error UI, mocks for previews/tests
```

## Setup

1. **Create an Xcode project** (SwiftUI, iOS 16+) and drag `Sources/` in.
2. **Add a Core ML model** — download MobileNetV2 (or similar) from
   [Apple's model gallery](https://developer.apple.com/machine-learning/models/)
   and drag the `.mlmodel` file into the project.
3. **Add an API key** — set `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, or
   `GEMINI_API_KEY` as an Xcode scheme environment variable, or as a build
   setting referenced from Info.plist. Never commit a real key — see the
   comment block in `Sources/LLMChatDemo/Services/APIConfig.swift`.
4. **Pick a provider** — one line in `APIConfig.swift`:
   `activeProvider: .anthropic` / `.openAI` / `.gemini`.
5. Build and run. Two tabs: **On-Device** and **Cloud API**.

## What each layer is responsible for

- **View** — SwiftUI struct. Reads `@Published` state, forwards taps.
  Never imports `Vision`, `CoreML`, or `URLSession`.
- **ViewModel** — `@MainActor` `ObservableObject`. Owns a shared
  `ViewState<T>` enum (`idle → loading → success/failure`) so the UI can
  never be in two states at once. Depends on a protocol, not a concrete
  service — that's what makes the mocks in `Shared/Mocks/` work.
- **Service** — the only layer that touches a framework or the network.
  Returns plain domain types, never provider-specific JSON shapes or
  framework types.

Every failure — bad HTTP status, JSON decode error, missing API key, model
load failure — is normalized into one `AppError` type, so the UI only ever
has to display `error.userMessage`.

## Adapting this for your app

- **Swap the Core ML model** — only the class name in
  `ImageClassificationService.swift` changes.
- **Switch LLM providers** — flip `APIConfig.activeProvider`, nothing else.
- **Add streaming replies** — swap `URLSession.data(for:)` for
  `URLSession.bytes(for:)` in `LLMService.swift`.
- **Ship to the App Store** — read the security note at the top of
  `APIConfig.swift` first. A key embedded in a shipped client can be
  extracted from the binary; proxy through your own backend for anything
  public-facing.

## License

MIT — use this however is useful to you.
