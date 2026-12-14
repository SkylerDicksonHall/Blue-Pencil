# Manuscript Critic

An iPhone/iPad app (SwiftUI, iOS 17+) that imports a fiction manuscript and gets a structured editorial evaluation from Claude (`claude-opus-5-5`).

## What it does

- **Import** a manuscript as PDF, RTF, TXT or Markdown (for .docx, export to PDF or RTF first).
- **Evaluate** it. You can add an optional focus, such as "Is the middle too slow?". The app streams the request to the Claude Messages API and gets back JSON that matches a fixed schema:
  - an overall score, a logline, a summary and the 3–6 most important revisions
  - nine scored categories (Opening & Hook, Plot & Structure, Pacing, Characterization, Dialogue, Prose & Style, Voice & POV, Setting & Worldbuilding, Theme & Emotional Impact), each with strengths, weaknesses and quoted examples from the text
  - market notes: genre, audience, comparable titles, whether the word count fits, and how ready it is to submit
- **Discuss** any evaluation with Claude. You can ask follow-up questions, push back on a score, or ask for example rewrites. Claude has the full manuscript and its own evaluation in front of it. The app suggests starter questions, and each category has an "Ask about…" shortcut.
- **Save** manuscripts, evaluations and conversations on the device with SwiftData, and **share** a report as plain text.

## Build it

You need a Mac with Xcode 15 or later.

**Option A: XcodeGen (recommended)**
```bash
brew install xcodegen
cd ManuscriptCritic
xcodegen generate
open ManuscriptCritic.xcodeproj
```

**Option B: by hand.** In Xcode, choose File › New › Project › iOS App (SwiftUI, Storage: None) and name it `ManuscriptCritic`. Delete the generated `ContentView.swift` and app file. Then drag in the `ManuscriptCritic/` folder ("Create groups") and set the deployment target to iOS 17.

Run it. On first launch, paste an Anthropic API key from console.anthropic.com into Settings.

## Layout

| File | Purpose |
|---|---|
| `Services/ClaudeClient.swift` | Raw HTTPS client for the Messages API (there's no official Swift SDK). Handles SSE streaming and errors, and rebuilds each reply's content blocks. |
| `Services/ClaudeClient+Evaluation.swift` | The evaluation request: structured output schema, editor system prompt. |
| `Services/ClaudeClient+Chat.swift` | The follow-up chat request and its system prompt. |
| `Views/ChatView.swift` | The chat screen. |
| `Models/EvaluationReport.swift` | The Codable report plus the JSON Schema sent to the API. Keep the two in sync. |
| `Models/Manuscript.swift` | SwiftData models. |
| `Services/ManuscriptImporter.swift` | Extracts text from files. |
| `Services/KeychainStore.swift` | Stores the API key in the Keychain. |
| `Views/` | Library, detail/evaluate, report and settings screens. |

## Cost and time

A 90,000-word novel is about 120k input tokens. That's roughly **$0.50 of input plus about $0.10–0.30 of output** per evaluation at Opus 5.5 prices ($4 / $20 per million tokens). The manuscript is cached, so running it again with a different focus within about 5 minutes costs much less input. A full novel can take a few minutes.

### Chat: rules to keep

Claude Opus 5.5 ties its hidden reasoning to the exact conversation it came from. The chat therefore:
- keeps the history **append-only**: the system prompt and every earlier turn are re-sent byte-for-byte. The manuscript's title and notes are frozen into `Evaluation.chatHeader` at the first question. Never edit or delete a message in the middle; "Clear Conversation" starts over instead.
- stores each reply's **raw content blocks** (`ChatMessage.contentJSON`) and sends them back unchanged, not just the visible text.

This also keeps the prompt cache warm, which is what makes follow-ups cheap.

### Chat cost

The manuscript is cached for an hour. The first question writes that cache, about **$1** for a 120k-token novel. Each follow-up in the next hour costs roughly **$0.03–0.10**, depending on the length of the reply. After an hour idle, the next question pays the ~$1 write again. For short stories, everything costs proportionally less.

## Before shipping to the App Store

The app currently uses **bring-your-own-key**: each user pastes their own API key. That's fine for personal use and TestFlight. For a public app, don't ship a key in the binary. Put a small backend in front of the API that holds the key, authenticates your users and enforces usage limits, and point `ClaudeClient.endpoint` at it.

## Ideas for next steps

- Chapter-by-chapter notes (split on chapter headings, one request per chapter, run in parallel)
- .docx import with a small zip and XML parser
- Comparing evaluations across revisions
