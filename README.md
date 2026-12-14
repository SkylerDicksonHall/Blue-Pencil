# Blue Pencil

*To blue-pencil: to edit. Editors traditionally marked up manuscripts in blue pencil.*

An iPhone/iPad app (SwiftUI, iOS 17+) that imports a fiction manuscript and gets a structured editorial evaluation from Claude. Users choose Claude Opus 5.5 or Claude Sonnet 5.5.

## What it does

- **Import** a manuscript as PDF, RTF, TXT or Markdown (for .docx, export to PDF or RTF first).
- **Evaluate** it. You can add an optional focus, such as "Is the middle too slow?". The app streams the request to the Claude Messages API and gets back JSON that matches a fixed schema:
  - an overall score, a logline, a summary and the 3–6 most important revisions
  - nine scored categories (Opening & Hook, Plot & Structure, Pacing, Characterization, Dialogue, Prose & Style, Voice & POV, Setting & Worldbuilding, Theme & Emotional Impact), each with strengths, weaknesses and quoted examples from the text
  - market notes: genre, audience, comparable titles, whether the word count fits, and how ready it is to submit
- **Discuss** any evaluation with Claude. You can ask follow-up questions, push back on a score, or ask for example rewrites. Claude has the full manuscript and its own evaluation in front of it. The app suggests starter questions, and each category has an "Ask about…" shortcut.
- **Choose a model**: Claude Opus 5.5 gives the most thorough critique; Claude Sonnet 5.5 costs about half as much. Set defaults for evaluations and for chat in Settings, and change the model for any single evaluation or new conversation. Each evaluation records which model wrote it, so it's easy to compare the two side by side.
- **Save** manuscripts, evaluations and conversations on the device with SwiftData, and **share** a report as plain text.

## Build it

You need a Mac with Xcode 15 or later.

**Option A: XcodeGen (recommended)**
```bash
brew install xcodegen
cd BluePencil
xcodegen generate
open BluePencil.xcodeproj
```

**Option B: by hand.** In Xcode, choose File › New › Project › iOS App (SwiftUI, Storage: None) and name it `BluePencil`. Delete the generated `ContentView.swift` and app file. Then drag in the `BluePencil/` folder ("Create groups") and set the deployment target to iOS 17.

Run it. On first launch, paste an Anthropic API key from console.anthropic.com into Settings.

## Layout

| File | Purpose |
|---|---|
| `Services/ClaudeClient.swift` | Raw HTTPS client for the Messages API (there's no official Swift SDK). Handles SSE streaming and errors, and rebuilds each reply's content blocks. |
| `Services/ClaudeClient+Evaluation.swift` | The evaluation request: structured output schema, editor system prompt. |
| `Services/ClaudeClient+Chat.swift` | The follow-up chat request and its system prompt. |
| `Views/ChatView.swift` | The chat screen. |
| `Models/ClaudeModel.swift` | The model choices, their prices and the cost estimate. |
| `Models/EvaluationReport.swift` | The Codable report plus the JSON Schema sent to the API. Keep the two in sync. |
| `Models/Manuscript.swift` | SwiftData models. |
| `Services/ManuscriptImporter.swift` | Extracts text from files. |
| `Services/KeychainStore.swift` | Stores the API key in the Keychain. |
| `Views/` | Library, detail/evaluate, report and settings screens. |

## Cost and time

A 90,000-word novel is about 120k input tokens.

| | Opus 5.5 ($4 / $20 per M tokens) | Sonnet 5.5 ($2 / $10 per M tokens) |
|---|---|---|
| One evaluation | ~$0.65–0.80 | ~$0.32–0.40 |
| First chat question (caches the manuscript for an hour) | ~$1.00 | ~$0.50 |
| Each follow-up within that hour | ~$0.03–0.10 | ~$0.015–0.05 |

These are estimates, because the amount of reasoning, which is billed as output, varies. The manuscript is cached, so running another evaluation on the same model with a different focus within about 5 minutes costs much less input. A full novel can take a few minutes.

### Chat: rules to keep

Claude Opus 5.5 ties its hidden reasoning to the exact conversation it came from. The chat therefore:
- keeps the history **append-only**: the system prompt and every earlier turn are re-sent byte-for-byte. The manuscript's title and notes are frozen into `Evaluation.chatHeader` at the first question. Never edit or delete a message in the middle; "Clear Conversation" starts over instead.
- stores each reply's **raw content blocks** (`ChatMessage.contentJSON`) and sends them back unchanged, not just the visible text.

This also keeps the prompt cache warm, which is what makes follow-ups cheap. For the same reason, each conversation is **locked to the model it started with** (`Evaluation.chatModelID`). Switching mid-chat would throw away Claude's earlier reasoning, because Sonnet can't read Opus's reasoning, and would pay to cache the manuscript again on the new model. Changing the model in Settings applies to new conversations.

After an hour idle in a conversation, the next question pays to cache the manuscript again. For short stories, everything costs proportionally less.

## Before shipping to the App Store

The app currently uses **bring-your-own-key**: each user pastes their own API key. That's fine for personal use and TestFlight. For a public app, don't ship a key in the binary. Put a small backend in front of the API that holds the key, authenticates your users and enforces usage limits, and point `ClaudeClient.endpoint` at it.

## Ideas for next steps

- Chapter-by-chapter notes (split on chapter headings, one request per chapter, run in parallel)
- .docx import with a small zip and XML parser
- Comparing evaluations across revisions
