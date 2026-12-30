# SpatialGesture — Product Requirements Document (PRD)

## 1. Product Overview & Objective
**SpatialGesture** is a native, non-sandboxed macOS (macOS 15+) menu-bar application that uses the built-in MacBook Pro webcam to provide low-latency, zero-false-positive touchless control for blanket vertical scrolling and custom user-recorded shortcuts (including system media/volume controls)—paired with an optional toggleable 60 FPS wireframe HUD.

### Core Success Criteria
1. **Zero "Midas Touch" False Positives:** Normal typing, trackpad use, face touching, or reaching across the desk never triggers unintended OS actions.
2. **Low-Fatigue Ergonomics:** Continuous scrolling works reliably with elbows resting on the desk (no prolonged mid-air arm holding).
3. **Verified Customizability:** The user can record and verify any custom static pose or dynamic hand gesture in two quick takes and bind it to a media control, keyboard shortcut, Apple Shortcut/URL, or script.

---

## 2. Explicit Non-Goals (Out of Scope — Do Not Build)
- **No mouse replacement** beyond the pointing described in `PRD-cursor-pointing.md` and the single click in `PRD-hand-clicking.md`.
- **No Wrist-Rotation / Dial Gestures (No Air-Dial):** Two-Finger Vertical Scroll is the sole built-in continuous gesture; volume, playback, and other actions are handled via custom gestures.
- **No Cloud, Telemetry, or Network Calls:** 100% local on-device execution; zero analytics, accounts, or network sockets.
- **No iPhone / Multi-Camera Streaming in V1:** Target `AVCaptureDevice.default(for: .video)` (standard macOS camera input only).
- **No Multi-Hand Gestures in V1:** Track a single dominant hand (`maximumHandCount = 1`) to halve Vision compute and eliminate multi-hand ambiguity.
- **No Custom ML Model Training Pipeline:** Use Apple's native Vision hand pose landmarks and lightweight Dynamic Time Warping (DTW) / cosine-angle matching—do not build CoreML training scripts or Python bridges.
- **No Browser Tab Inspection / Private APIs:** Do not inspect browser tabs via AppleScript or use private `MediaRemote` frameworks.
- **No Unrequested UI Bloat:** No onboarding wizards, themes, sound packs, or complex preference panes beyond what is specified in Section 4 (FR-6).

---

## 3. Technical Stack, Distribution & Concurrency Mandate
- **Language & Target:** Swift 6 (strict concurrency enabled), macOS 15.0+ (Apple Silicon).
- **Distribution & Entitlements:**
  - **Non-Sandboxed** (`com.apple.security.app-sandbox = false`, direct distribution) to permit global keyboard monitoring, `CGEvent` injection, and AppleScript/shell execution.
  - Required `Info.plist` keys: `NSCameraUsageDescription`, `NSAppleEventsUsageDescription`.
  - Required runtime permissions: **Camera** (capture), **Accessibility** (global `.keyDown` monitoring and `CGEvent` injection), and **Input Monitoring** (if using a `CGEventTap` fallback).
- **Required Native Frameworks (Use Before Writing Custom Code):**
  - `AVFoundation` — Webcam frame capture up to 30 FPS (negotiated to hardware max).
  - `Vision` (`DetectHumanHandPoseRequest` / `VNDetectHumanHandPoseRequest`) — 21-point hand landmark extraction.
  - `simd` — All 2D/3D vector subtraction, normalization, dot products, and Euclidean distances (do not write custom `Vec2`/`Vec3` structs).
  - `CoreGraphics` (`CGEvent`), `AppKit` (`NSWorkspace`, `NSEvent`), & `CoreAudio` — Standard key/scroll injection, system-defined media key events (or `CoreAudio` default output volume control), active app detection, and global typing detection.
  - `SwiftUI` (`Canvas`) + `AppKit` (`NSPanel`/`NSWindow`) — Menu bar UI, custom gesture manager window, and click-through 60 FPS wireframe HUD (do not use Metal for V1).
- **Permitted Lightweight Packages (Optional, Vet First):**
  - Existing Swift implementations of One Euro Filter (1€ Filter) or Dynamic Time Warping (DTW) if clean, dependency-free, and maintained; otherwise implement concisely (< 100 lines each) using `simd`.
- **Swift 6 Concurrency Boundary:**
  - Process non-`Sendable` `CMSampleBuffer` frames and Vision requests synchronously on a dedicated serial `DispatchQueue`.
  - Emit an immutable `Sendable` `HandFrame` struct across an `AsyncStream` into the state-machine actor / `@MainActor` UI layer.

---

## 4. Functional Requirements

### FR-1: Vision Capture & Landmark Normalization Pipeline
- **Capture Rate & Power Management:**
  - Capture video frames at up to **30 FPS** (MacBook Pro built-in webcam hardware limit; optionally throttle Vision inference to **15 FPS** while `.idle` to reduce CPU/thermals) on a dedicated serial background `DispatchQueue`, dropping stale frames (`alwaysDiscardsLateVideoFrames = true`).
  - Completely stop `AVCaptureSession` when `.pausedByUser` or `.interrupted` so the macOS green camera indicator LED turns off.
- **Landmark Extraction:**
  - Extract 21 hand landmarks for a single hand (`maximumHandCount = 1`).
- **Aspect-Ratio Correction, Mirroring & Coordinate Normalization:**
  - Convert Vision's normalized `[0, 1]` bottom-left coordinates into **aspect-corrected, horizontally mirrored** coordinates (`x = (1.0 - rawX) * aspectRatio`, `y = rawY`) *before* any distance or angle calculation so 16:9 framing does not distort `simd_distance`.
  - Translate all 21 landmarks so `wrist == (0, 0)`.
  - Normalize scale by dividing all coordinates by `simd_distance(wrist, middleMCP)`.
  - Expose `wristToMiddleMCPDistance` (in aspect-corrected frame units) as the relative Z-depth proxy.
- **Temporal Smoothing:**
  - Apply a One Euro Filter (`minCutoff`, `beta`, `dCutoff`) per landmark coordinate to remove webcam jitter without adding lag to fast flicks.

### FR-2: Anti-Midas-Touch Guardrail State Machine
Model the engine lifecycle using an explicit Swift enum `EngineState`, with all tunable thresholds centralized in a `GestureConfig` struct:
- `.pausedByUser` — Manually toggled off from the menu bar; `AVCaptureSession` is stopped.
- `.interrupted` — Automatically entered on `AVCaptureSession.wasInterruptedNotification` (e.g., Zoom/FaceTime claiming camera), lid close, or `NSWorkspace.screensDidSleepNotification`; resumes cleanly when the interruption ends.
- `.suppressedByTyping(until: Date)` — Triggered via `NSEvent.addGlobalMonitorForEvents(matching: .keyDown)`; blocks all gesture evaluation for **1.5 seconds** after any keystroke.
- `.idle` — No hand detected, hand is outside the active desk ROI (default: center 70% width × upper 75% height), or `wristToMiddleMCPDistance < minActivationHandScale` (default: `0.14`, hand down near keyboard/trackpad).
- `.armed` — Hand scale exceeds `minActivationHandScale` inside the active desk ROI for at least **200 ms** (dwell filter to reject passing/reaching movements).
- `.activeContinuous(.verticalScroll)` — Actively tracking Two-Finger Vertical Scroll. **Precedence rule:** custom gesture matching is suspended while in `.activeContinuous` and resumes only upon returning to `.armed`.
- `.cooldown(until: Date)` — Brief post-trigger refractory period (**500 ms**) after firing a discrete custom gesture so a single motion never double-fires.

### FR-3: Built-In Continuous Micro-Gesture (Elbow-on-Desk Mode)
1. **Two-Finger Vertical Scroll (Blanket Scrolling):**
   - **Entry:** `indexTip` and `middleTip` extended while `ringTip` and `littleTip` are curled toward the palm for >= **150 ms**.
   - **Curl Metric:** A finger is extended when `simd_distance(tip, wrist) > simd_distance(pip, wrist) * 1.15`, and curled when below `1.05`.
   - **Tracking:** Map vertical wrist displacement (`dy`) into smooth `CGEvent(scrollWheelEvent2Source:...)` events with a deadzone (`|dy| < 0.008`) to prevent drift.
   - **Exit:** Require **100 ms exit hysteresis** after the finger pose breaks before exiting scroll lock, preventing stutter from single-frame landmark flicker.

### FR-4: Two-Take Verified Custom Gesture Recorder & Matcher
- **2× Setup Verification Flow:**
  1. User opens **Manage & Record Custom Gestures...** from the menu bar, enters a gesture name, and maps an action (see Action Bindings below).
  2. **Take 1 (Learn):** User clicks **Record**, sees a 3-second countdown, and performs the gesture once (up to a 2.0-second capture window).
  3. **Take 2 (Verify):** User sees a second 3-second countdown and repeats the same gesture. The engine compares Take 2 against Take 1:
     - If they match within the verification tolerance, the gesture is marked **Verified**, its personal matching threshold is auto-calibrated from the Take 1–Take 2 distance, and it is ready to save.
     - If they do not match closely enough, the UI prompts the user to retry.
  4. **Daily Execution:** Once saved, performing the gesture **once** while `.armed` fires its bound action immediately—even when the wireframe HUD is hidden.
- **Static vs. Dynamic Classification & Trimming:**
  - Automatically apply **motion-energy trimming** to strip leading and trailing stillness from each recording.
  - Classify trimmed recordings as either a **Static Pose** (low total landmark displacement; matched via single-frame cosine/Euclidean distance held for **250 ms**) or a **Dynamic Gesture** (variable-length sequence matched via DTW).
- **Feature Representation & Persistence:**
  - Store each frame as a scale-invariant feature vector of normalized joint positions + key inter-finger angles, along with the calibrated threshold and action binding, persisted locally to a single JSON file at `~/Library/Application Support/SpatialGesture/gestures.json`.
- **Real-Time Matching & Calibration:**
  - Maintain a rolling ring buffer (2.0 seconds) of normalized frames while in `.armed` state only.
  - Compare against saved dynamic templates via DTW with early-abandon pruning and strict null-rejection so random desk movements never match.
  - Include a 3-step global sensitivity setting (**Strict / Balanced / Loose**) and a live **match score vs. threshold** readout inside the Custom Gestures window.
- **Action Bindings (V1 Scope):**
  1. **System Media Controls (One-Click Presets):** Dropdown for **Play/Pause**, **Volume Up**, **Volume Down**, **Mute**, **Next Track**, and **Previous Track**—dispatched via system-defined media key events (`NSEvent.otherEvent(with: .systemDefined, subtype: 8, ...)`) or `CoreAudio` for volume/mute.
  2. **Keyboard Shortcut (Press-to-Capture):** Interactive shortcut recorder field that captures any physical key combo (e.g., `Space`, `Cmd+Shift+M`, `Cmd+]`) and injects it via `CGEvent`.
  3. **Open URL / Apple Shortcut:** Text field for a URL or deep link (e.g., `shortcuts://run-shortcut?name=...` or Raycast URL scheme).
  4. **AppleScript / Shell Command:** Optional text field to execute a custom script or command.

### FR-5: App-Aware Scroll Context
- Observe `NSWorkspace.shared.frontmostApplication?.bundleIdentifier` strictly:
  - **Default (Blanket Scrolling Across macOS):** Two-Finger Vertical Scroll and all custom gestures are active across all standard apps (browsers, Preview, Spotify, Finder, Slack, Notes, etc.).
  - **Coding / Terminal Apps** (`com.apple.dt.Xcode`, `com.microsoft.VSCode`, `com.todesktop.230313mzl4w4u92` [Cursor], `com.apple.Terminal`, `com.googlecode.iterm2`):
    - Two-Finger Vertical Scroll is **paused by default** to prevent accidental viewport jumps while coding; custom gestures remain active.
    - User can override this anytime via the **Enable Gestures in Coding Apps** toggle in the menu bar.

### FR-6: Menu-Bar UI & Toggleable Wireframe HUD
- **Menu Bar (`MenuBarExtra`, `LSUIElement = true`):**
  - Dynamic icon reflecting current `EngineState` (Active, Typing Paused, Interrupted, Disabled).
  - Current status & frontmost app badge (e.g., `Armed • Safari`, `Scroll Paused • VS Code`).
  - Toggles:
    - **Enable Tracking** (turns `AVCaptureSession` on/off).
    - **Show Wireframe HUD** (shows/hides the 60 FPS overlay; custom gestures and scrolling continue working when hidden).
    - **Enable Gestures in Coding Apps** (overrides the Coding/Terminal scroll pause).
  - Button: **Manage & Record Custom Gestures...** (opens the compact SwiftUI manager window with action picker, 2-take recording/verification flow, sensitivity selector, live match score readout, and delete controls).
  - Permission status indicators with direct deep links to System Settings (**Camera**, **Accessibility**, and **Input Monitoring** if applicable), plus **Quit**.
- **Wireframe HUD Overlay:**
  - Transparent, click-through (`ignoresMouseEvents = true`), floating `NSPanel`/`NSWindow` (`level = .floating`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`) spanning the active screen (screen containing the frontmost window, falling back to `NSScreen.main`).
  - Rendered via **SwiftUI `Canvas`** at **60 FPS** (interpolating between 30 FPS Vision frames):
    - **Color-Coded 21-Point Hand Wireframe:** Keypoints and bone connections colored by state (`Dim gray` = `.idle`, `Crisp cyan/white` = `.armed`, `Bright green` = `.activeContinuous`, `Muted amber` = `.suppressedByTyping`).
    - **Subtle Active Zone Brackets:** Four faint corner brackets indicating the active desk ROI while `.idle`, fading out once `.armed`.
    - **Compact Frosted-Glass Status Pill:** Displays current `EngineState` and briefly flashes a confirmation label when a custom gesture fires (e.g., `✓ Volume Up`, `✓ Play/Pause`).

---

## 5. Phased Milestones & Acceptance Criteria

### Milestone 1: Vision Pipeline, State Machine & Wireframe HUD (No OS Injection Yet)
- **Deliverables:** Non-sandboxed macOS 15+ Swift 6 project setup, 30 FPS camera capture with `AVCaptureSession` start/stop lifecycle, Vision single-hand detection, aspect-corrected `simd` normalization, One Euro filter, `EngineState` machine (including `.interrupted` and 1.5s typing suppression), menu-bar dropdown, and 60 FPS interpolated SwiftUI `Canvas` wireframe HUD (color-coded wireframe, `.idle` corner brackets, status pill).
- **Acceptance Criteria:**
  - Capture/Vision runs at up to 30 FPS and HUD renders smoothly at 60 FPS with < 8% CPU on Apple Silicon.
  - Toggling **Enable Tracking** off (`.pausedByUser`) immediately turns off the MacBook's green camera LED.
  - Typing rapidly in any app immediately switches state to `.suppressedByTyping` and blocks hand tracking for 1.5s.
  - Hands resting down near the keyboard stay `.idle`; raising a hand into the ROI transitions cleanly to `.armed`.

### Milestone 2: Blanket Two-Finger Vertical Scroll & App-Aware Pause
- **Deliverables:** Two-Finger Vertical Scroll (geometric curl metric + deadzone + 100 ms exit hysteresis), `CGEvent` scroll wheel injection, Accessibility permission checker with System Settings deep link, and `NSWorkspace` Coding/Terminal scroll pause with menu-bar override toggle.
- **Acceptance Criteria:**
  - Two-Finger Vertical Scroll smoothly scrolls across Safari, Preview, Spotify, and Finder without stuttering across brief landmark flickers.
  - Switching to Xcode, VS Code, Cursor, or Terminal automatically pauses scrolling (reflected in the menu-bar badge) unless **Enable Gestures in Coding Apps** is toggled on.

### Milestone 3: Two-Take Verified Custom Gesture Recorder & Matcher
- **Deliverables:** **Manage & Record Custom Gestures...** window, 2-take recording/verification flow with 3-second countdowns and threshold auto-calibration, motion-energy trimming, static pose vs. dynamic DTW classification, JSON persistence, rolling ring-buffer matcher with Strict/Balanced/Loose sensitivity + live score readout, and action runner (one-click System Media presets, press-to-capture Keyboard Shortcuts, URL/Apple Shortcuts, AppleScript/shell).
- **Acceptance Criteria:**
  - Recording and verifying a custom static pose or dynamic gesture in 2 takes reliably triggers its bound action (e.g., Play/Pause, Volume Up, or custom shortcut) on a single execution in `.armed`—even with the wireframe HUD hidden.
  - Custom gesture matching stays suspended during `.activeContinuous(.verticalScroll)` and silent during normal desk movement.

---

## 6. Agreed Amendments (2026-12-27)
These override the sections above where they differ.

- **CPU target (Milestone 1):** < 10% of one core while `.idle` with the HUD hidden (measured 9.2% on an M5 Pro). The 15 FPS idle throttle in FR-1 is therefore required. With a real hand up, `.armed` and the HUD visible, it measured about 40% of one core on an M5 Pro, nearly all of it Apple's hand detection. The limit for that state is 45%.
- **Camera interruption (FR-2):** `.interrupted` covers a session interruption reported by macOS, a closed lid (`AVCaptureDevice.isSuspended`) and a sleeping display. Tracking does not pause during Zoom, FaceTime or other calls: macOS lets apps share the camera, and `AVCaptureDevice.isInUseByAnotherApplication` stayed `false` in testing while Photo Booth was using it. The user turns off **Enable Tracking** instead.
- **Camera choice (Section 2):** built-in camera only, never a Continuity Camera iPhone. Center Stage is disabled and Reactions gestures default to off, because both alter the frame.
- **HUD placement (FR-6):** a 320 x 180 pt corner preview, bottom-right above the Dock on the active screen, instead of spanning the screen. It shows the camera's whole view uncropped, with the brackets, wireframe and status pill inside it.
- **Typing suppression (FR-2):** blocks gesture evaluation only. Landmark detection keeps running so the HUD can draw the amber wireframe.
- **Permissions (Section 3):** Accessibility is needed from Milestone 1 for typing detection. Typing detection does not use Input Monitoring. Watching the trackpad for cursor pointing can need Input Monitoring too: without that view, pointing stays off and the menu says so. Whether Accessibility alone is enough for it has not been checked yet.
- **Smoothing order (FR-1):** One Euro filtering runs in aspect-corrected frame space, before wrist translation and scaling. Each `HandFrame` carries both frame-space and normalized landmarks, because the wrist is always at the origin in normalized space.
- **Single hand (Section 2):** the tracked hand is the one Vision returns. Smoothing resets when the hand switches.
- **Active zone test (FR-2):** the middle knuckle (`middleMCP`) decides whether the hand is inside the ROI.
- **Tracking loss (FR-2):** `.armed` tolerates 100 ms of lost or out-of-zone tracking before returning to `.idle`.
- **Joint confidence (FR-1):** joints below 0.3 confidence are ignored. Arming needs a reliable wrist and middle knuckle. A scroll in progress needs only the index finger, because tipping the fingers forward hides the palm.
- **Menu toggles (FR-6):** remembered between launches. Tracking and the HUD are on at first launch.
- **Vision API (Section 3):** `VNDetectHumanHandPoseRequest`, because `DetectHumanHandPoseRequest` is async-only and cannot run synchronously on the capture queue.
- **AppleScript usage text (Section 3):** `NSAppleEventsUsageDescription` is added in Milestone 3, together with the AppleScript action that needs it.
- **Scroll movement (FR-3):** scrolling follows index finger swipes, not the wrist. On the real camera the user swipes by tipping the fingers, which barely moves the wrist and often hides it. This replaces the wrist displacement and the 0.008 deadzone.
- **Scroll direction (FR-3):** flicking the fingers up reads further down, and dropping them goes back up. Moving back after either one does not scroll. One swipe on its own often looks the same as moving back, so the app keeps an estimate of the direction. Every move adjusts it: swipes are usually faster than moving back, and a move down that ends with a hanging hand is usually the start of a flick up. The direction can change at any time without leaving the pose. A swipe about 1.7 times as fast as the latest move the other way changes it at once. A less clear one can take a second swipe, and until then moving back can scroll instead. A later swipe the same way may be slower, down to about 60% of the speed of moving back. During rapid swiping the fingers come back about as fast as they swiped, so after two moves in a row of at most 0.25 seconds each the direction stays until a short pause or a slower move. Accepted limit: outside rapid swiping, fingers that come back as fast as they swipe can keep the page going the wrong way until a clearly faster swipe or a slower move back. The motion alone cannot tell these apart. The user was offered a thumb signal and a tilt control instead, and chose to keep the estimate.
- **Whole-hand movement (FR-2, FR-3):** raising, lowering or shifting the whole hand does not scroll up or down, and says nothing about that direction. The fingertip must travel at least twice as far as its knuckle. If the fingers fall first when the hand is lowered, that part can still count as a drop.
- **Scroll speed (FR-3):** 110 points per hand length of fingertip travel, or the glide wherever that is faster. A swipe is recognized a moment after it starts, and at most one hand length of what it covered until then counts. The speed is the same near the camera and far from it, and is tuned on the real camera.
- **Smoothness and glide (FR-3):** the page moves on every screen refresh. After a swipe it glides on and slows down within about a second. The glide starts at a speed that grows with the square of the finger's speed, up to 4,000 points per second, so a small gentle swipe moves the page a little and a big fast one about a screen. A slow move stops with the finger. Swipes the same way within 0.5 seconds of each other build up speed: each glides 35% faster than the first would alone, up to 2.5 times, or 10,000 points per second. A keystroke, turning tracking off or an interruption stops it at once.
- **Scroll pose (FR-3):** a finger between 1.05 and 1.15, or with an undetected joint, is unclear and cannot start a scroll. The exception is the middle finger while the fingertips are at the top edge of the picture, where it is often cut off. The 150 ms hold and the 200 ms arming dwell overlap.
- **Scroll exit (FR-3):** fingers tipped forward hide the pose, so scrolling goes on for up to 2.5 seconds without seeing it. Curling the index finger, or extending the ring and little fingers, ends it after 0.7 seconds instead of 100 ms, because the fingers can stay bent almost that long between two swipes. While going back, curling the hand to stop can therefore count as one more drop. Losing the hand ends it after 350 ms, because a fast swipe blurs the fingertip for up to 0.3 seconds.
- **Interrupted scrolls (FR-2, FR-5):** a keystroke, a change of frontmost app or a change of the **Enable Gestures in Coding Apps** toggle stops a scroll and its glide at once. After an app or toggle change the pose must be held for 150 ms again.
- **Scroll target (FR-3, FR-5):** macOS sends scroll events to the window under the pointer, while the coding-app pause follows the frontmost app. With a normal app in front, a coding app's window under the pointer still scrolls.
- **Sideways scroll (Sections 2 and 5):** the two-finger pose also scrolls sideways, added before Milestone 3. It moves the page like two fingers on a trackpad and never goes back or forward, or changes a tab or desktop. The scroll events carry no phases for that reason, because browsers go back or forward on sideways scrolls that have them. Speed and glide are those of scrolling up and down, except that swipes in a row do not build up speed. `.activeContinuous(.verticalScroll)` is now `.activeContinuous(.scroll)` and covers both directions. Confirmed by the user on the real camera.
- **Sideways direction:** the page goes where the fingers go. Fingers moving from left to right show what is further left, which the user calls swiping left. Fingers moving from right to left show what is further right, which the user calls swiping right.
- **Sideways swipes:** a quick move of the fingertips to the side, with the fingers alone or the whole hand, by at least 0.7 hand lengths and reaching at least 6 hand lengths per second. The first swipe after a rest must also set off at about 6.5 or more. A slower move does nothing. The index and middle fingers must go the same way. A fast swipe can hide the fingertips from the camera. That time counts as at most 0.12 seconds for the speed. If the middle fingertip is lost before the index fingertip has gone half of its way, only the index finger counts, because the camera often mixes up the two just before. Added after the user noticed missed swipes, and tried by them on the real camera.
- **Which sideways move counts:** every swipe comes with a move the other way, which gets the hand ready before it or brings it back after it. That move does not scroll. Both can reach the same top speed, but a swipe sets off faster, so the app compares how fast each move covers its first 0.7 hand lengths with the latest move the other way, and keeps an estimate of the direction. While there is none to compare to, a typical speed stands in. After a rest of half a second the next swipe may go either way. Accepted limits: without a rest, a change of direction can take one or two swipes, and a quick move that gets the hand ready for the first swipe can count.
- **One direction at a time:** the page never moves diagonally. A swipe to the side holds back up and down until the fingers clearly move up or down again, for at most a second, because the fingers also rise and sink on their way.
- **Sideways exit (FR-2, FR-3):** for 1.5 seconds after a sideways swipe the hand may sink to the bottom of the camera frame, and scrolling survives 0.8 seconds without a visible index finger instead of 350 ms. In the user's recordings the palm sank to 3% of the frame's height, and a hand turned to the right hid the fingertips for up to 0.6 seconds. A zoom still starts only from the usual area.
- **Pinch zoom (Sections 2 and 5):** a second built-in continuous gesture, added before Milestone 3. Two-Finger Vertical Scroll is no longer the sole one. The PRD's other non-goals stand.
- **Zoom pose:** thumb and index finger, with the middle, ring and little fingers curled. The index finger bends to reach the thumb, and must be straight when the fingertips are more than 0.8 hand lengths apart.
- **Zoom direction:** where the fingertips start decides it. Held together for 120 ms, spreading them zooms in. Held apart for 120 ms (at least 1.2 hand lengths), closing them zooms out. In between, nothing starts. A touch right after a scroll can last only 130 ms, and one that is missed turns the spread hand into a start apart. Together means at most 0.3 hand lengths apart and at least once within 0.17, because a fist opening into another pose passes 0.19. If the hand comes up spread and the fingers close before it is armed, a touch within the next second needs 350 ms, because that close was meant to zoom out. Moving back never zooms, and the next stroke goes the same way, from where the fingers turned around. A distance below 0.3 counts as 0.3, because fingertips that touch hide each other.
- **Pulling to zoom out:** fingers that snap shut while the whole hand jerks upward zoom out, also after zooming in, and the direction then stays. The fingers must close at 13 hand lengths per second or more while the palm rises by at least 0.28 hand lengths. In the user's recordings the palm rose by at most 0.24 when the fingers only moved back this fast, and by 0.29 to 0.87 in most pulls. The speed of the fingers alone does not tell the two apart. A first zoom out without a pull can still be taken for zooming in. Confirmed by the user on the real camera.
- **Changing the zoom direction:** lower the hand out of view or open it for a moment, then start from the other position. An open hand ends the zoom after 0.15 seconds. A tight fist, a bent index finger resting away from the thumb, any other pose, or no hand ends it after 0.5 seconds. Shorter gaps do not end it, because fast moves blur the hand. While zooming, the hand may sink to 18% of the camera frame's height instead of 25%, because it often does between two strokes. Starting again needs the hand back above 25%. A loose fist looks like touching fingertips and never ends it. After the fingers rest for 2.5 seconds, the next move zooms whichever way it goes, unless they had come back to where the last direction starts. In the user's recordings a move back came after rests of up to 1.8 seconds.
- **Changing the pose after a zoom:** opening the hand never zooms in while the index finger is bent, as when relaxing or lowering the hand, or while the middle finger opens too with the fingertips at most 0.8 hand lengths apart, as on the way to two fingers. Closing always counts, because a hidden fingertip makes a real pinch look like a relaxing hand. Relaxing a spread hand after zooming out can therefore zoom out once more.
- **Zoom size and smoothness:** a factor of 1.4 per hand length, so a slow full spread of about two hand lengths doubles the size, near the camera or far from it. The page follows on every screen refresh. As with scrolling, it glides on after a stroke, at a speed that grows with the square of the fingers' speed, up to 6 hand lengths per second, and slows down within about a second. A slow stroke stops with the fingers. Strokes the same way within 1 second of each other build up speed: each glides 25% faster than the first would alone, up to 1.5 times. Confirmed by the user on the real camera.
- **Zoom event (Section 3):** macOS has no documented way to send a trackpad zoom. The user chose the smooth zoom after being told so. The app sends a `CGEvent` of type 29 with integer field 110 = 8, integer field 132 = phase (1 began, 2 changed, 4 ended) and double field 113 = magnification of the step. A macOS update can break it; a test checks that AppKit still reads the event as a zoom. It goes to the app in front, while scroll events go to the window under the pointer.
- **Zoom limits of apps:** Chrome ignores the first 1.5 times of every separate zoom, and cannot pinch below 100%. Strokes less than half a second apart are therefore sent as one zoom, which crosses that threshold only once.
- **Scroll and zoom together:** the gesture that starts last ends the other. A zoom takes over from a scroll once its start has been held for 120 ms. A scroll that has already ended glides on until the zoom moves the page, because closing the hand after a swipe can look like a zoom start. A scroll takes over from a zoom once the two-finger pose has been held for 60 ms instead of 150 ms, because the user's first swipe after a zoom can come 70 ms after the pose. Scrolling that does not follow a zoom keeps the full hold. In the Milestone 2 recordings none of this changes any scroll movement.
- **What stops a zoom (FR-2, FR-5):** the same as a scroll: a keystroke, turning tracking off, an interruption, or a change of app or toggle. Zoom also pauses in coding apps and follows **Enable Gestures in Coding Apps**.
- **Scroll pause badge (FR-6):** `Scroll Paused` replaces `Idle` and `Armed` in the menu while a coding app is in front and **Enable Gestures in Coding Apps** is off.
- **Cursor pointing (Sections 2 and 5):** a third built-in continuous gesture, added before Milestone 3. The cursor follows the raised index finger. `PRD-cursor-pointing.md` has its requirements, results and phases. It changes two things here: a zoom out also needs the thumb out to the side, because a long index finger is far from a resting thumb too, and **Enable Scrolling in Coding Apps** is now called **Enable Gestures in Coding Apps**, because it covers all three gestures.
- **Clicking by hand (Sections 2 and 5):** while pointing, a quick tap of the thumb on the knuckle at the bottom of the index finger is one left click, added before Milestone 3. It goes to where the finger pointed before the thumb moved. `PRD-hand-clicking.md` has its requirements and results. There is no double click, right click or dragging by hand. The gesture is not a state of the engine: it happens while pointing. **Enable Gestures in Coding Apps** also decides whether the window of a coding app can be clicked, even with another app in front, because a click can press a button there.
- **Identity:** bundle ID `com.spatialgesture.app`, team `JUL6YYVAYM`, Apple Development certificate for development builds.
- **App icon:** the hand as dots and lines, like the wireframe in the HUD, chosen by the user from six drawings. It shows in Applications, Spotlight and System Settings. The menu bar keeps its own icon, which shows the engine state (FR-6).

### To settle before Milestone 3
- A custom two-finger pose can never fire where scrolling is active: scroll claims it at 150 ms, static poses need 250 ms.
- Keyboard shortcuts the app injects must be tagged and ignored by its own typing monitor.
- "Zero false positives" needs a measurable test, such as none in a 30-minute desk session.
- Scrolling ends 0.7 seconds after another pose appears, or up to 2.5 seconds after the pose was last seen. Custom matching is suspended until then, so a gesture made right after a scroll would be ignored or cut short.
- Recorded gestures go through the same smoothing that scrolling is tuned with. Changing it later would shift every saved gesture, so the file needs a format version or its own smoothing settings.
