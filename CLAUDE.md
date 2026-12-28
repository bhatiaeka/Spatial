# Software Engineering Standards

These rules apply to the entire project, in every session. Follow them before and during all feature work.

## 1. Strict PRD Adherence & Zero Scope Creep

- **Build Only What Is Specified:** Implement strictly what is defined in the PRD / current milestone specification. Do not invent unrequested features, extra settings screens, speculative edge-case modes, or bonus animations.
- **Flag Ambiguities Instead of Guessing:** If a requirement in the PRD is underspecified or conflicts with an OS constraint, stop and ask for clarification rather than silently inventing behavior.
- **Traceability:** Every new file, type, or module must map directly to an explicit requirement in the PRD. If it does not serve a stated requirement, do not build it.

## 2. Reuse Before Reinventing (SDK & Library Discipline)

- **Check Native APIs & Existing Libraries First:** Before writing custom math, signal processing, geometry, networking, serialization, or UI plumbing, verify whether Apple's native SDKs (`Vision`, `Accelerate`/`vDSP`, `simd`, `CoreGraphics`, `AVFoundation`, `Metal`, `SwiftUI`) or a mature, lightweight, well-maintained Swift package already solves it.
- **No Reinventing Standard Primitives:** Never hand-roll vector/matrix math (`simd` exists), FFT/filtering primitives (`Accelerate`/`vDSP` exists), JSON/SQLite boilerplate, or gesture recognizers when battle-tested primitives exist.
- **Vet External Dependencies Carefully:** When an existing library genuinely saves significant complexity over native SDKs, prefer small, focused, actively maintained packages with zero transitive bloat, and briefly justify why it beats writing custom code before adding it.

## 3. Architecture & Modularity

- **Strict Separation of Concerns:** Never mix hardware/camera capture, signal processing/math, state machines, OS event injection, and SwiftUI/Metal rendering in the same file or class. Isolate each layer behind clean, narrow protocols so modules can be tested and swapped independently.
- **Small, Single-Responsibility Files:** Keep files focused and cohesive (aim for under 250–300 lines per file). When a file grows beyond one clear responsibility, split it into dedicated modules with explicit domain names rather than generic `Helpers.swift` or `Utils.swift` dumping grounds.
- **Dependency Injection over Singletons:** Pass dependencies explicitly via initializers using protocol abstractions. Avoid global mutable state or hidden singletons except where Apple frameworks strictly require a static entry point.

## 4. Anti-Bloat & Minimalist Engineering

- **Zero Speculative Abstraction:** Do not build plugin frameworks, unused configuration layers, generic wrappers over simple Apple APIs, or "future-proofing" abstractions for hypothetical requirements. Solve today's exact problem cleanly.
- **Delete Dead Code Immediately:** Never leave commented-out code blocks, unused variables, obsolete debug print statements, or fallback paths that are never called.

## 5. Code Readability & Naming

- **Self-Documenting Names:** Name types, functions, and variables after their domain intent and units (e.g., `wristToMiddleMCPDistance`, `typingSuppressionWindowSeconds`, `normalizedLandmarks`), not abbreviated math symbols (`d`, `tmp`, `val`, `arr`).
- **Flat Control Flow:** Prefer early `guard` returns over deeply nested `if/else` pyramids. Keep functions short enough to read without scrolling.
- **Explicit State Machines:** Model complex lifecycle states (e.g., `idle`, `armed`, `trackingContinuous`, `suppressedByTyping`) using Swift `enum`s with associated values rather than combinations of multiple boolean flags (`isTracking`, `isPaused`, `isTyping`).

## 6. Accurate, High-Signal Comments

- **Explain Why, Never What:** Do not write comments that restate the code (`// Increment counter by 1`). Write comments only to explain non-obvious domain math, coordinate-space conventions (e.g., Vision normalized bottom-left origin vs. Quartz top-left screen origin), hardware quirks, or edge-case invariants.
- **Keep Comments Synchronized:** Whenever you modify logic, thresholds, or signatures, update or delete any adjacent comments immediately. Outdated comments are treated as bugs.

## 7. Performance, Concurrency & Safety

- **Predictable Threading & Real-Time Discipline:** Keep the 30 FPS camera capture and Vision inference off the main thread; only the HUD renders at 60 FPS. Never allocate heavy objects, perform disk I/O, or block inside the per-frame video callback. Use Swift structured concurrency (`actor`, `@MainActor`, `Sendable`) cleanly without data races.
- **Deterministic Math & Coordinate Hygiene:** Explicitly document and enforce coordinate space conversions at module boundaries so 2D camera space, normalized hand space, and screen space never silently mix.
- **Actionable Error Handling:** Never silently swallow errors with `try?` on critical paths (permissions, camera setup, Accessibility hooks). Surface clear, structured error states to the UI.

## 8. Workflow & Execution Protocol

1. **Plan Before Coding:** For every milestone, first propose the exact directory/file tree, protocol interfaces, existing SDK/library choices, and data flow, and wait for confirmation before generating implementation files.
2. **Build & Verify Incrementally:** Implement one vertical slice at a time, ensure it compiles cleanly with zero warnings, and verify runtime behavior before moving to the next layer.
3. **Independent Review for Every Commit:** Before each commit, a separate agent that did not write the code reviews the staged diff against `PRD.md` and this file, looking for bugs, concurrency problems, scope creep, and rule violations. Give it the diff and the requirements, not your own conclusions. Fix every confirmed finding before committing, and report any finding you reject and why.

## 9. Context & Session Management

- **One Task per Session:** Start a new session for each milestone and for any new or separate task. Corrections and follow-ups to the current task stay in its session. Steps that depend on each other or touch the same files stay together, and two sessions never edit the same files at once.
- **Hand Off Through Files, Not History:** Record agreed decisions in `PRD.md` (Section 6) as they are made. A new session starts from `CLAUDE.md`, `PRD.md`, and a short brief naming the goal, the files involved, and what done looks like. Never paste past conversation into it.
- **Read Narrowly:** Search first, then read only the files and line ranges needed. Do not re-read a file that has not changed.
- **Keep Output Small:** Filter build and test output to errors, warnings, and the final summary. Send long logs to a file and search it.
- **Delegate Wide Reading:** Use a subagent when an answer needs many files or long documents, and bring back only the conclusion.
