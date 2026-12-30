# Clicking by Hand — Plan

**Status:** fifth draft, 2026-12-29, rewritten for the knuckle tap and checked by a separate agent. The user approved building the two tests of Section 6 on 2026-12-29 ("Yes, build them"). They are built and checked by a separate agent, without camera and without real clicks. The user tried test 1 on 2026-12-29: "feels right, but can it be a bit more sensitive?" A version that also counted lighter taps came next: "u made it worse, now its harder, maybe we should just ship the other one". So the rules are again those that felt right, with one change the user asked for: the pause after a click is 0.4 s instead of 1 s. On that version: "better i think, still a little missing", and "if itll cause more damage to change more, let me know". On the recordings, every change that catches clearly more taps also brings the first accidental click, so the advice was to leave it. The user then asked to try the looser limits and chose them: "it felt the best". Test 2a was tried on 2026-12-30 and stopped after 2.2 of 5 minutes. It counted 3 clicks. They look like taps on purpose, and the limits before count the same 3. The user has not said yet whether they were on purpose. Test 2b has not been done. A test app of another session with real clicks everywhere and the swipe fix came next (2026-12-30): **"it works perfect now, i fixed the swipe issue. Lets integrate it into the main software and do the procedures to commit it"**. That is the second yes. On the plan for the app in Section 7: "use the settigns from the new click everywhere test". It is built into the app with exactly those settings and has not been tried there yet. The check of the app's code added two things for safety that do not change the feel: quitting waits for the release (K4), and a click that is late by more than 0.5 s is left out (K7). Apart from that, only numbers and wording were brought in line with what was built since the approvals. It was committed on 2026-12-30 before the user's verdict on the app, because they asked for it ("Upload it now"). What they find when trying it is changed in later commits.
**Product:** SpatialGesture. This plan adds to `PRD-cursor-pointing.md`. Names like F13 or T2 are rules in that plan. It adds one exception there: F8 allows the cursor to jump only in F13 and F14, and now also for the small step back before a click (K3).
**For a quick read:** Sections 1, 2 and 6.
**In the shared notes, not here:** the plan up to the knuckle tap with all earlier tests (`hand-clicking/plan-until-the-knuckle-tap.md`), the evidence and its programs (`evidence.md`), and every point of the reviews (`review-log.md`).

---

## 1. Summary

Point at something with your raised index finger. Tap the knuckle at the bottom of that finger quickly with your thumb. That is one normal click, at the place where you were pointing before the thumb moved.

- **It clicks when the thumb bounces off again,** about 0.2 s after the touch. A thumb that stays on the knuckle does not click.
- **When in doubt, it does not click.** A missed click costs you a second tap. A click by accident can send or delete something.
- **It is not perfect.** On your three recordings, a little more than 4 of 5 first taps would click (53 of 60). Otherwise you tap again. In your two tests it was 16 and 14 of 20, with earlier rules.
- **Scrolling and zooming stay exactly as they are.** Pointing too, except for a small step back at every click.

### What approval covers
The first yes covered the two tests in Section 6, the second one building it into the app and committing it after the usual checks. You are still asked each time before the camera is turned on.

---

## 2. Decisions

### Made by the user (2026-12-29)

| Decision | The user's answer |
|---|---|
| Clicking means clicking in the air while pointing, without touching the trackpad | "Yes, in the air" |
| The first version does a single left click only | "Single click only" |
| The movement: the thumb taps the knuckle of the pointing finger. The user's own idea, after a finger tap (1 of 20) and a raised thumb (11 of 20, then 3) had failed | "What if we make it so if my thumb taps my knuckle […] then its a click" |
| Taps are told apart by their speed | "maybe we accoutn speed more?" |
| It feels right. More sensitive would be nice | "feels right, but can it be a bit more sensitive? i had to do a little unnatrually hard click a couple times for it to work" |
| The version with lighter taps is dropped, the one that felt right is kept | "u made it worse, now its harder, maybe we should just ship the other one" |
| The pause after a click is 0.4 s instead of 1 s, so that quick taps one after another all count | "Shorten the pause" |
| Slightly smaller taps count (0.18 instead of 0.2), and the fingertip may move a little more before the tap (1.5 instead of 1.25). Chosen although it brings one accidental click in the recordings | "the one i just tested, which i think is looser. it felt the best" |
| Clicking goes into SpatialGesture, together with the fix for the sideways swipes, and is committed after the usual checks | "Lets integrate it into the main software and do the procedures to commit it" |
| The app has the settings of the last test app, the Click Everywhere Test | "use the settigns from the new click everywhere test" |
| The knuckle tap is taken although it missed its goal of 17 first taps of 20 (it had 16, then 14) | "i think it was good", then "Yes, write the plan" |

This opens what two documents exclude: "No Cursor / Mouse Pointer Replacement" in `PRD.md`, Section 2, and "Only moving first" in the pointing plan.

### Proposed here

| Proposal | Why |
|---|---|
| Slower taps count too, if the thumb bounces off at once. This loosens your own idea about speed | 6 of 60 first taps were lost because they were a little slow. The other rules stop nearly all slow movements that are no taps. The three that were left took 0.17 s or longer to open again, real taps mostly 0.1 s |
| The fingertip may still move a little before the tap | You often tap right when you arrive |
| **No click if a zoom has started,** also not one that has only just started. This takes back the change from the last test | In the second of the three recorded tests, the page would have shrunk by about 14% just before such a click, so it could land on something else. It costs about 2 taps in 60 |
| No click for 1 s after a scroll or zoom | It removes the only accident left in the older recordings, and no first tap is lost |
| The cursor is not held still during the tap. It goes back a small step for the click | The step is 6 points in the middle case, 18 in 9 of 10, 49 at most. Holding it would change how pointing feels |
| No click on a coding app's window while gestures are paused in coding apps, even if another app is in front | A click there can press a button or take the keyboard. A scroll cannot |
| A click that is late by more than 0.5 s is left out. Added on 2026-12-30 after the check of the app's code | If the Mac hangs for a moment, a click could still come when you no longer expect it. It changes nothing in normal use |
| No sound and no extra mark, for now | The button or link reacts by itself. You decide after trying it |
| No switch for clicking alone, for now | You decide after the tests, when you know whether it gets in the way |

### Not in the first version
Double click, right click, dragging, selecting text, holding the button down, clicking without pointing first, and any other click movement.

---

## 3. Rules

Distances are in hand lengths (wrist to middle knuckle, about 9 to 10 cm), speeds in hand lengths per second. **Thumb distance** is the distance from the thumb tip to the index knuckle. It is taken from the joints as the camera sees them, without smoothing.

**K1. What a tap is.** The closing begins where the thumb was still furthest out, looking back at most 0.35 s from the picture in which it is fast enough. While a thumb rests, it seems to tremble a little, so the beginning can be found up to 0.35 s too early. The hand then has to be calm that much earlier too. All of these are true:

| | Number |
|---|---|
| The thumb closes: the thumb distance shrinks | by at least 0.18 |
| It closes fast, measured over 3 pictures | at least 1.5 |
| It opens again | by at least 0.12, within 0.5 s of the closest moment. The whole tap takes at most 0.9 s |
| If it closed slower than 2.5, it also has to bounce | closed within 0.5 s, and open again at most 0.14 s after the closest moment |
| In the 0.3 s before, the hand points | the fingertip is slower than 1.5 |
| The index finger stays straight | ratio above 1.25 (the pointing plan explains the ratio) |
| The palm stays where it is | moves less than 0.2 |
| The fingertip stays where it is while the thumb closes | moves less than 0.2 |

A hidden joint rules nothing out, with three exceptions. In the picture in which the closing begins, palm and fingertip must be seen. The hand length must be known from the last 1 s. And the speed of the fingertip must be known at least once in the 0.3 s before.

**K2. Next to scrolling and zooming.** No click if you scroll or zoom during the tap, or did in the last 1 s before it. This counts from the end of the gesture. After several hard swipes in a row the page can glide a little longer, up to about 1.3 s, but by then only by about 30 points. A thumb that swings far out before the tap starts a zoom after 0.3 s, so it does not click. No click either if pointing ends before the tap is finished, for example because the hand falls (F14).

**K3. Where it clicks.** At the place of the cursor in the last picture before the thumb had come 0.03 closer. If the cursor has moved since, it goes back there for the click. Pointing goes on from there. The places the cursor had during the tap are forgotten, so F13 and F14 cannot bring it back to one of them.

**K4. What it sends.** One press and one release of the left button, with a very short time between them (start value 0.02 s). The release is always sent, also if tracking is turned off or the app is quit in between, and the cursor does not move until then, also not for F13 and F14. So a tap can never become a drag. If macOS cannot make the click, the app says so in the same place as for blocked movement (S4). Keys you hold count as with the trackpad.

**K5. A short pause after a click.** A tap that is finished less than 0.4 s after the last click does nothing. A tap that did nothing does not start the pause again. Two taps after each other are sent as two single clicks. Normal Mac apps then see no double click. An app that times the clicks itself, such as some web pages, may still see one if they come less than about 0.5 s apart.

**K6. The trackpad wins.** This is checked once more directly before the press, after the step back. If the trackpad was used in between, or the step back was not possible, nothing is sent. No click while a real button is down, or while the finger has to wait after the trackpad was used (T1 to T3). The app knows its own clicks by its process number, as its own cursor movements today, so they do not count as use of the trackpad.

**K7. Same guards as pointing.** No click for 1.5 s after a keystroke (macOS reports only those in other apps), with tracking off, if macOS does not let the app see the trackpad or drops its events (S1, T4, S4), or in coding apps while **Enable Gestures in Coding Apps** is off (S2). The last one also counts for a coding app's window that lies under the cursor while another app is in front. Only the window that would really get the click counts, so a menu of another app above it can be clicked. If macOS cannot say whose window it is, there is no click. A click that is not sent within 0.5 s after the end of the tap, because the Mac hangs, is left out. Normally it takes about 0.1 s.

---

## 4. Goals

| | Goal | Where checked |
|---|---|---|
| **C1. The user's verdict** | "feels right" | Test 1, app |
| **C2. Clicks by accident** | **None** in the 12 recordings without clicks and the 37 older ones, none in test 2, and later none in 30 minutes with the app. **Not fully met since the looser limits:** one click in the 12 recordings (`final-b-presses`, at 2.6 s). The user knew that when choosing them. Test 2 decides | Every change, test 2, app |
| C3. The first tap on a dot clicks, within 24 points of its middle | at least 47 of the 60 recorded dots | Every change |
| C4. From the touch to the click | at most 0.2 s in the middle case. The camera and hand detection take 0.08 of them | Every change, test 1 |
| C5. Pointing, scrolling and zooming | The cursor and the page move exactly the same in every recording, before and after. The only exception is the step back for a click (K3) | Every change |

There is no new counted dot test. At about 4 of 5, a test of 20 dots mostly shows luck: it reaches 17 of 20 in about half of the cases.

---

## 5. Evidence

Three recordings of real knuckle taps, 20 dots each, and 17.6 minutes of pointing without clicks. Calculated from the recordings, without camera or cursor.

| Rule | First taps of 60 | One or two taps | Accidents in 17.6 min |
|---|---|---|---|
| As tested in the last of them | 46 | 53 | 0 |
| Rules as built first, thumb 0.2 and fingertip 1.25 | 51 | 56 | 0 |
| **Rules of Section 3, with the looser limits** | **53** | **56** | **1** |

- **Real taps:** the thumb comes 0.2 to 1.0 closer and is open again about 0.1 s after the touch. Many normal thumb movements are as fast and bounce too. The rules about palm, index finger and fingertip stop them, not the speed alone.
- **Why first taps are lost** (11 in the first calculation, which counted failed tries more strictly than the finished code): 2 started a zoom, 2 came right after one, in 2 the palm still moved, in 1 the fingertip, 1 was too weak, 1 came while the cursor was more than 24 points away, 1 with a bent finger low on the screen, and 1 was seen by the app but not by the program that counted here.
- **Older recordings:** 37 files of scrolling and zooming, almost without pointing. 0 clicks. Without the 1 s of K2 it was 1.

- **Light taps are missed now and then.** In the test that felt right, 7 light taps did nothing: the thumb rested close to the knuckle and moved by only 0.13 to 0.21. You had to tap harder then. A rule that also counted those was tried and dropped, because it felt harder to you. The numbers are in the notes.

**Honest limits**
- **The numbers were chosen on the same recordings that test them.** They look better than they will be. The safety margin is small in places: with a fingertip limit of 2 instead of 1.5, there would be more accidents.
- **The looser limits may not be what felt better.** In the test after which you chose them, all 5 clicks would also have come with the limits before. In your other tests they add 8 clicks to 62.
- **A thumb that goes up and quickly back down can click.** In the two recordings in which you raised your thumb on purpose, it would have clicked 4 and 15 times. In normal pointing you hardly do that, and test 2 checks it.
- **A second tap by accident clicks again.** With 1 s, 11 of your 50 good taps in test 1 did nothing, because you tap again after 0.5 to 0.75 s. With 0.4 s they all count. But so does a tap too many: in the two tests with dots there were 6 clicks within 1 s after another one, in 40 dots. If you did not mean it, it can land on something new.
- **Small buttons are harder.** On a dot of 24 points, 42 of the 60 first taps clicked on the dot itself, the others next to it, up to 12 points outside. Of the taps later than 0.7 s after arriving, all 9 hit. Many buttons and links are wider.
- **One accident in 17.6 minutes** says little about how often it happens, because the rules were chosen on these minutes. Test 2 and ordinary use say more.
- **Low on the screen** the camera can lose the hand. Then neither pointing nor clicking works.
- All of this is one person.

---

## 6. The two tests

In the Clicking Try-Out that exists already, outside the repository. Only one app that uses the camera runs at a time.

| Test | What you do | Time | What it decides |
|---|---|---|---|
| **1. Try it** | A test window opens with buttons, links, checkboxes and a menu, in usual sizes. Click whatever you like. **These are real clicks, but only in this window and in the menu it opens.** Anywhere else, a tap does nothing. The window with the start buttons is hidden meanwhile. The links lead nowhere | about 3 min, or as long as you like | Whether it feels right (C1), and whether you want a mark or a sound at every click |
| **2a. Don't click, while pointing** | Point around, scroll, zoom, let go, rest your hand at your chin, and move your thumb as you normally do, without tapping. Clicks are only counted, not sent | about 5 min | C2 |
| **2b. Don't click, while working** | Work as usual, with typing, trackpad and reading. Pointing is on, as it would be in the app. Clicks are only counted, not sent | 15 min on the side | C2 |

- Test 1 comes first, because your verdict decides whether test 2 is worth your time. The tests can be on different days.
- **After test 1, the report says** for every tap whether it clicked, where, and if not, which line of Section 3 it missed.
- **In test 2, the report says** for how long the cursor followed your finger, and lists every counted click with its time. Clicks that K5 to K7 held back are listed separately.
- Recordings hold no pictures, only numbers: the positions of the hand's joints and how sure the camera is of each, the cursor, the taps, the use of the trackpad, and the rules in use. They stay on this Mac.

**Checked before you are asked to test,** without the camera: C2 to C5 on all recordings, a simulated user, and a check of the code by a separate agent. That one tap gives exactly one click, that the button is always released, and that a tap over another window sends nothing, is checked with a stand-in that only notes what would be sent. No real click is sent before test 1. There, the window counts what arrives, and the report compares it with what was sent.

**If it does not work**

| Result | What happens |
|---|---|
| Test 1 does not feel right | You say what is wrong. One change, then test 1 once more. If it still does not feel right, there is no clicking by hand for now |
| Test 2: any click | If the limits before (0.2 and 1.25) would not have clicked there, they come back. Otherwise the rule is made stricter in another way, without losing C3. Then test 2 again, once. If both cannot be had, you decide whether you accept it |

---

## 7. How it is built

### Try-out (outside the repository)

| File | What it does |
|---|---|
| `Pointing/KnuckleTapConfig.swift`, `KnuckleTapRecognizer.swift`, `WatchedPicture.swift`, changed | The rules K1 to K3. They know nothing about macOS. The change for a zoom that has just started goes out again |
| `Cursor/ClickDecider.swift`, new | Decides whether a finished tap may click: the pause after a click, trackpad, window under the place (K5 to K7). In test 1 only if that window belongs to the try-out itself, which includes its menu |
| `Cursor/WindowFinder.swift`, new | Says whose window would get the click. Asks Apple's `NSWindow.windowNumber(at:belowWindowWithWindowNumber:)` which window would get the click, and leaves out windows that let clicks through, like the HUD. Then `CGWindowListCopyWindowInfo` for the app that owns it. An app's own open menu is missing there, so the app's own windows are asked first. Only for a finished tap, and the window once more directly before the press. The first one counts from the bottom left, so the point is turned over right there |
| `Cursor/ClickInjector.swift`, new | Sends the press and the release (K4), with Apple's `CGEvent` |
| `Cursor/TapClicker.swift`, new | The order at a finished tap: ask, step back, look again, press and release. In test 2 it only gives the answer |
| `Cursor/CursorMotion.swift`, `CursorAnimator.swift`, changed | A new step back that does not end pointing, unlike the one of F13 and F14. It forgets the places since then, and holds the cursor until the button is released. The check of the trackpad before every single movement stays (T1) |
| `Cursor/RealPointerMonitor.swift`, changed | Asks for the state of the real buttons only, so that the app's own press can never look like a held button |
| `FromApp/CodingApps.swift`, `FrontmostAppMonitor.swift`, copied from the app | Test 2b pauses in coding apps, as the app does (S2). The try-out did not need this before |
| `Stage/ClickTest.swift`, `PracticeWindow.swift`, new | The three tests with their times, and the window of test 1 |
| `Analysis/ClickReport.swift`, changed, `RecordedClicks.swift`, new | The reports of both tests, and C2 to C5 on the recordings |
| Tests | K1 to K7, each once where a tap must click and once where it must not, and the release after an interruption |

The dots, buttons and texts of the earlier click tests are removed.

```swift
protocol Clicking: Sendable {
    /// One press and release of the left button. Quartz points, origin at the top left of the main display.
    /// Throws if macOS cannot make the two events. Then neither is sent. Whether macOS lets events through is checked before (S4).
    /// Returns after the release. Cancelling does not skip it.
    func click(at position: CGPoint) async throws
}
```

**Order for every camera picture:** the hand's joints are found, once. Then scroll, zoom and pointing decide, as today. Then the tap rules look at what they decided. If a tap is finished, `ClickDecider` is asked. Only if it says yes: cursor back to the place of K3, trackpad and window checked again, press, release.

**Libraries:** only Apple's own. Nothing is downloaded.

### In the app (second yes given on 2026-12-30)

Clicking needs pointing, which was built into the app right before. It was written anew for the app, and the user had only tried the version of the try-out. So one test by the user covers pointing, clicking and swiping in the real app.

**What the user sees:** the same clicks as in the last test app. No new menu item: **Enable Tracking** turns clicking off together with everything else, and **Enable Gestures in Coding Apps** also decides whether coding apps can be clicked. If macOS cannot make a click, the menu says so where it reports blocked movement (K4).

| File | What it does |
|---|---|
| `Clicking/KnuckleTapConfig.swift`, new, in `GestureConfig` as `clicking` | The numbers of K1 to K3 and K5, all as in the Click Everywhere Test, with the looser limits of 0.18 and 1.5. New is only the 0.5 s of K7 |
| `Clicking/TappingHandHistory.swift`, new | What the rules need from every picture of the last 2 s: distances, speeds and the active gesture. Speeds are measured over up to 0.15 and 0.25 s instead of 0.12 and 0.2 s, so that taps also count when the camera gives only 15 pictures per second in dim light. At 30 pictures nothing changes. This was in the version the user liked |
| `Clicking/KnuckleTapRecognizer.swift`, new | K1 to K3 |
| `Clicking/TapClicker.swift`, new | The order at a finished tap, and K5 to K7. Without the modes of the try-out's tests |
| `SystemEvents/ClickInjector.swift`, `WindowFinder.swift`, new | As in the try-out. In addition, quitting the app waits for the release (K4) |
| `SystemEvents/CursorMotion.swift`, `CursorAnimator.swift`, changed | The step back that does not end pointing, and holding still until the button is up |
| `SystemEvents/RealPointerMonitor.swift`, `CursorInjector.swift`, `Pointing/PointingPose.swift`, changed a little | Only real buttons count as held (K6). The other two share what clicking needs too |
| `Engine/GestureEngine.swift`, changed | Says after every picture which gesture is active. Decides nothing about clicks |
| `App/AppModel.swift`, `SpatialGestureApp.swift`, `MenuBar/EngineStatePresentation.swift`, changed | Connects the parts, and the message of K4 |
| `Engine/SidewaysSwipeTracker.swift`, `GestureConfig.swift`, changed | The swipe fix, exactly as the user tried it. One wrong bounce is added in an old recording, and none of 193 good swipes is lost |
| `PRD.md`, Sections 2 and 6 | The new gesture, the decisions and the swipe fix |
| Tests | Those of the try-out for K1 to K7, on the simulated Mac of the app, and those of the swipe fix |

No reports, recordings or test windows go into the app. No package is added.

```swift
protocol Clicking: Sendable { func click(at position: CGPoint) async throws(ClickError) }
protocol WindowFinding: Sendable { func owner(ofWindowAt place: CGPoint) async -> WindowOwner? }
/// Added to `CursorMoving`'s implementation, not to what the engine sees.
protocol CursorHolding: Sendable {
    func clickPlace(atHostTime: TimeInterval) -> CGPoint?
    func hold(atHostTime: TimeInterval) -> Bool
    var isStillHeld: Bool { get }
    func letGo()
}
```

**Checked on the recordings (2026-12-30):** all 69 recordings (532,717 pictures) went through the Click Everywhere Test's code and through the app's own code. The gestures, the page, the cursor and all 270 clicks are the same in every picture. So C2 to C5 are those of the test app: one accident in the 12 quiet recordings and none in the 37 older ones, 53 of 60 first taps, 0.18 s, and nothing but steps back. In the app's code the swipe fix adds 3 swipes to 211 and loses none.

**Order:** 1. copy pointing. 2. swipe fix. 3. clicking. 4. all tests, and C2 to C5 with the app's own code on all recordings. 5. a separate agent checks everything. 6. three commits, one each for pointing, the swipe fix and clicking. 7. the user tries the real app for about 5 minutes. The last two were the other way round until the user asked for the commits first.

---

## 8. Risks, and what comes after

| Risk | What is done about it |
|---|---|
| An accidental click sends or deletes something | C2, and when in doubt no click. Real clicks outside the test window only in the app, after the second yes |
| First taps that do not count get annoying | C1. Your verdict decides, not the count |
| The thumb swings out and starts a zoom | No click then (K2). Zooming itself is not changed |
| A page that moves by itself puts something else under the cursor | The same as with a trackpad |
| The pointing rules still change | Every recording notes its rules and can be replayed with new ones |
| macOS refuses clicks by apps on some security windows | Accepted. The trackpad is used there |

**After trying the app:** 30 minutes of normal use without an accidental click (C2), and the user's verdict on clicking a coding app's window, double clicks and a switch of its own.
