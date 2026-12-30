# Cursor Pointing — Product Requirements Document (PRD)

**Status:** Phase 0 is done (2026-12-29). Its results are in Section 9, and the rules in Section 5 are those that were tried last, with three corrections made afterwards (Section 13). The user on that version: "it works". **Phases 1 and 2 are approved** (2026-12-29: "Yes, build it"). Phase 1 is built into the app (Section 13). The user has not tried it there yet, and its load is not measured.
**Product:** SpatialGesture. This document covers one feature and stands on its own. `PRD.md` stays the product's document. Section 14 lists what this changed there.
**For a quick read:** Sections 1 to 3 and 9. The rest is for review and for building.
**In the notes, not here:** the version that was approved for Phase 0 (`PRD-cursor-pointing-phase-0.md`), all evidence (`cursor-pointing-evidence.md`), the technical design for the next phases (`cursor-pointing-design-draft.md`), and every review, recording and change (`cursor-pointing-review-log.md`).

---

## 1. Summary

Raise only your index finger, and the Mac's cursor follows it. Point at a link, lower your hand, and press the trackpad: the cursor is still on the link.

- **The finger is in charge.** The cursor follows only while the index finger is up. There is one exception: when you let go, the app moves the cursor back to where it was. If you lower your hand, you see the cursor run away with it for a moment first (Section 3).
- **The first version only moves the cursor.** Clicking stays on the trackpad.
- **The eyes come second.** Your decision stays: they bring the cursor close, and the finger does the rest. But first the finger has to feel right in the app, and a short test has to show that this camera sees your eyes well enough. That test has its own page and needs its own yes (Section 6).
- **It works in the try-out version, but not everything reached its goal.** The cursor was back before the hand touched the trackpad in all 25 presses. In 21 of them it was on the dot, and 22 were needed. Zooming out from pointing missed its goal too, and you want it to stay as it is. Long moves down often jumped back up. That was found afterwards and corrected. You say it works now, but there is no recording of it. Section 9 has all results.
- **It is slower than the goals for the finished app.** In Phase 0 it took 2.0 s to reach a dot in the middle case, and once 9.3 s (Section 9).
- **Scrolling, swiping and zooming feel as they do now.** New are the switch between them and pointing, and that a zoom out needs the thumb out to the side (Section 3).

### What the approval covers
**The user approved Phases 1 and 2 on 2026-12-29:** building the finger part into the app, and tuning it. The user is still asked each time before something is recorded or tested with the camera, and before every commit.

The eye test needs a yes of its own.

---

## 2. Goals and non-goals

### Goals
1. Move the cursor to anything on the built-in screen with the index finger, precisely enough for ordinary buttons and links.
2. Let the user press the trackpad right after pointing, with the same hand, and hit what was pointed at.
3. Keep accidental movement rare and small, and never move the cursor against the trackpad.
4. Keep every existing gesture as it is.

### Non-goals
- **No clicking, dragging or selecting by hand.** Decided by the user.
- **No cursor control by the eyes alone.** Decided by the user.
- **Not as fast as the trackpad.** It will be slower (Section 10).
- **No moving between displays.** The cursor stays on the display it is on.
- **No snapping to buttons and no new settings window.**
- **No use of the eyes.** They are decided, but come later (Section 6).

### Situations it is made for
- Leaning back, reading or watching, and pointing at a link, a tab or a player button before pressing the trackpad.
- Moving to the area to scroll or zoom next, without reaching for the trackpad in between.
- Showing something on the screen to somebody.

---

## 3. Decisions

### Made by the user (2026-12-29)

| Decision | In the user's words |
|---|---|
| The eyes bring the cursor close, the finger does the rest | "yes, like that." |
| Only the raised index finger moves the cursor | "the cursor should only move when in the index finger up position, and the eyes help" |
| No clicking in the first version | "Only moving first" |
| Zooming from pointing starts as it does without pointing: fingers together first zooms in, apart first zooms out. A second way, in which closing always zooms out, was built and turned down | "i want zoom out and in to be how it has been" |

### Proposed here
Most of this was in the try-out version. The rows marked **not tried yet** were not. Approving this document accepts all of it for the app.

| Proposal | Why |
|---|---|
| **Exception to the second decision:** after you let go, the app moves the cursor once more, back to where it was before you bent the finger or lowered the hand | Letting go also moves the fingertip. A falling hand looks like a move down at first, so you will see the cursor run away with it for a moment, and then jump back. Without this you would press the trackpad in the wrong place |
| **The thumb rests** next to the knuckle of the index finger or across the palm when pointing starts | Index finger up with the thumb out to the side starts a zoom |
| **A zoom out starts only with the thumb out to the side,** also without pointing before it | Today a long index finger alone is far enough from a resting thumb to start one. Pointing would turn into zooming all the time. In the old recordings this changes no movement of the page |
| **If you change to the pointing pose while scrolling or zooming, that stops after 0.3 s.** From scrolling: curl the middle finger, with the thumb against the hand. From zooming: lay the thumb against the hand | Today one finger alone can keep a scroll or zoom going |
| **While pointing, moving the thumb out must last 0.3 s** before it zooms, instead of 0.12 s. If it is spread wide, 0.12 s is enough | A thumb that drifts out for a moment must not shrink the page |
| **After the trackpad was used, the cursor ignores the finger for 1 second,** or only until the button is released if a press hardly moved the cursor (T2) | The trackpad always wins |
| **Not tried yet: pointing pauses in coding apps,** like scrolling and zooming today. The same switch in the menu allows all three, and gets a name that says so | A cursor that moves by accident can disturb your work there. One rule for all gestures is easier to remember |
| **Not tried yet: no own switch.** Turning off **Enable Tracking** turns off pointing too | Fewer settings. Easy to add if pointing gets in the way |
| **A few accidental movements are accepted** | The 42 minutes of existing recordings contain 6 false starts. The largest moves the cursor by 3 cm, the others by less than 2. In these recordings you were making gestures all the time. Ordinary work is tested separately (Q5) |
| **Recordings for pointing also hold the place of the cursor, the dots shown, and the times at which the trackpad was used,** in Phase 2 as in Phase 0 | Without these three nobody can tell whether the cursor was back in time and at the right place. Still no pictures, and nothing of what is on the screen (V3) |
| **The eyes wait until the finger feels right** | They cannot repair a finger that does not, and nobody knows yet how well this camera sees them |

The times in this table may still change a little during tuning. If a change is big enough to feel, the user is asked.

---

## 4. Words and measures

- **Hand length:** wrist to middle knuckle, as in the app today, about 9 to 10 cm. Distances of the hand are given in hand lengths, so they do not depend on the distance to the camera.
- **Hand size:** the middle value of the hand length while the start pose is held. It stays fixed until pointing ends, so that neither tilting nor leaning back changes how fast the cursor moves.
- **Tilted:** within 0.4 s, the hand length has dropped below 0.85 of what it was, or the palm is not visible while the fingertip is. It lasts until the hand is back above that 0.85, and at most 2.5 s. A hand that gets smaller slowly is not tilted: the user is leaning back.
- **Ratio of a finger:** distance from fingertip to wrist, divided by the distance from its middle joint to the wrist. Above about 1.2 it is straight, below about 1.05 curled. As in the app today.
- **Straight although tipped:** the ratio also drops when a straight finger tips towards the camera, as it does in a long move down. So a finger only counts as bent if it is bent at its joints too: the straight way from its knuckle to its tip is less than 0.9 of the way along its joints. If one of these joints is not seen, the ratio alone decides.
- **Thumb out to the side:** the thumb tip is at least 0.6 hand lengths (while pointing 0.8) to the side of the index knuckle, measured across the hand, and the thumb points at least 40 degrees away from the index finger. The distance to the fingertip says little, because it grows with a long finger. A thumb across the palm lies below the knuckle, not to the side.
- **Points:** screen points. The built-in screen has 1728 x 1117. One centimetre is 50 points.
- **Falling:** the palm moves down faster than 0.6 hand lengths per second, now or at some moment in the last 0.15 s. For F14 this speed is the middle value of the speeds of four joints (wrist and the knuckles of index, middle and little finger), taken from the camera's positions without smoothing. Any three of them are enough. A joint counts if it is seen in this picture and was seen at most 0.1 s before. One joint that jumps does not change the middle value.
- **Beginning of a fall:** start at the last picture in which the palm moved down faster than 0.6 hand lengths per second, and go back as long as it moved down faster than 0.4. A single slower picture in between does not count. Pictures without a palm speed are skipped, but for at most 0.1 s: a longer gap ends the way back. The beginning is the picture just before the first of these fast ones.
- **Nearly still:** the smoothed fingertip is slower than 0.4 hand lengths per second.
- **Gate:** a point at which work stops, the results are looked at, and the user decides how to go on.

**Rules and start values.** What happens is a rule. Every number in Section 5 is a start value, found in recordings or papers, corrected in Phase 0, and may be tuned further. Numbers in **bold** are different: changing them needs the user's yes, because they change what this document promises.

---

## 5. Requirements for the finger

### 5.1 Pose and start

**F1. Pose.** This table is the complete rule for when the cursor may follow.

| | To start | To go on | Otherwise |
|---|---|---|---|
| Index finger | ratio above 1.30 | above 1.22, or straight although tipped (Section 4), or hand tilted (F9) | The cursor stops at once. After 0.1 s pointing ends as a lift-off (F13) |
| Middle, ring, little finger | each below 1.05 | the middle finger below 1.15, and at most one of the other two above it, or hand tilted | The cursor stops at once. After 0.1 s pointing ends |
| Thumb | tip within 0.7 hand lengths of the index knuckle, or across the palm (below the knuckle and less than 0.4 to the side). At least 0.5 from the index fingertip | not out to the side, and more than 0.3 from the index fingertip. In a tilted hand it may look closer | The cursor stops at once. If the thumb comes back before a zoom starts (Section 5.4), pointing goes on |
| Hand | in the usual active zone, large enough | palm not lower than when zooming today (0.18 of the picture height) | The cursor stops at once. After 0.1 s pointing ends |
| Not seen | - | - | F10 |

A middle, ring or little finger that is not detected counts as unchanged for 0.1 s. After that it counts as open. In a hand that points forward, the ring or little finger alone is often seen in the wrong place, so one of them does not end pointing. If the index finger bends while others open, it is a lift-off (F13). A thumb that is not detected changes nothing while pointing. At the start, a picture without a thumb does not break the hold, but the thumb must have been seen in its place at least once during it. In the recordings the thumb is missing in fewer than 1 in 100 pictures of such a hand, and never for a whole hold. Movement while the cursor is stopped never counts later.

**F2. Start.** Following begins when all of these are true:
- the pose has been held for 0.15 s. When a scroll or zoom is running, 0.3 s (G2). A wrong picture does not break the hold if the pose is back within 0.08 s, except when coming from a scroll or zoom
- the hand has been up for the 0.2 s that every gesture needs. Both times overlap
- the hand has arrived: the palm rises slower than 0.3 hand lengths per second, and falls slower than 0.6. Here the smoothed palm counts, as in today's gestures

**F3. Raising the hand does not count.** What the finger did before following began is ignored for good. The cursor continues from where it is. What is left of the raising afterwards moves it by at most 30 points in 9 of 10 cases (calculated).

**F4. Going on quickly.** Within 1 s after pointing ended, 0.06 s of the pose is enough, so that lifting off and going on feels like one movement. The other conditions of F2 stay, so a falling hand cannot start pointing again. This applies only if no scroll or zoom has started since pointing ended. Otherwise the 0.15 s of F2 or the 0.3 s of G2 count.

### 5.2 Following

**F5. Relative movement.** The cursor moves by what the fingertip moves, in the same direction as the user sees it, from wherever the cursor is. It does not matter whether finger, wrist or arm moves. Either hand works.

**F6. Speed.** A slow finger moves the cursor little, for precision. A fast one moves it far.
In points per hand length, with `v` in hand lengths per second: `140 + 1260 / (1 + e^(-2 (v - 2.3)))`. That is about 150 at rest, 770 at 2.3 and 1400 when much faster. Crossing the whole screen takes about 1.2 hand lengths at top speed and 2.2 at medium speed.

**F7. Stillness.** With a hand held still, the cursor wanders by at most **10 points** within 0.67 s in 9 of 10 cases.

**F8. Smooth.** The cursor moves on every screen refresh, not in steps of the camera. It never moves past the place that the finger's movement calls for, and stops when the finger stops. The only jumps are the ways back of F13 and F14.

**F9. Tilting is not letting go.** Pointing down or towards the camera makes the fingers look short. While the hand is tilted, the cursor goes on following, and the ratios of the fingers do not end pointing. A scroll or zoom that starts still takes over. After 2.5 s the ratios count again, and the way the hand looks then is the upright one from there on. So it can tilt further. If the palm is not visible for 2.5 s, pointing ends. Somebody who leans back while pointing can let go at any time, because that is not a tilt.

**F10. Short losses.** The fingertip is not seen for:
- up to 0.1 s: its movement in that time counts when it is back
- up to 0.35 s: the cursor stays, and goes on from there without a jump
- longer: pointing has ended

If the finger was already bending when it disappeared, pointing ends after 0.1 s as a lift-off (F13). If the hand was falling too, it counts as lowered instead (F14), also after 0.1 s. For both, the bend must have been seen with every joint of the finger. With a hidden joint, a bent finger looks like a straight one that tips forward, and sending the cursor back could undo a move down. The price is in Section 13. A straight finger that disappears while the hand moves down is not enough either, as long as the palm is seen: long aimed moves down look like that too.

**F11. Edges.** The cursor stops at the edge of the display it was on when pointing started. The edges are read from macOS at that moment. They are not fixed numbers, and can be negative for a display to the left or above. The right and lower edge do not belong to the display themselves, so the cursor stops 1 point before them. The Dock and the corners still react there (tried in Phase 0). Movement beyond it is dropped, so turning back works at once.

**F12. A real cursor.** Buttons light up, the cursor changes its shape, the Dock and hot corners react as with the trackpad.

**F13. Lifting off.** Bending the index finger while the hand is upright lets go. The user can bring the hand back and go on, as when lifting a finger from a trackpad. After a rest, the cursor ends within **10 points** of where it was when the finger began to bend, in 9 of 10 cases. In the middle of a stroke that is not possible, because the cursor moves about 40 points or more from one camera picture to the next. There, at least half of the way that the stroke has made is kept.
- The fingertip already moves before the bend can be recognized. So when pointing ends by a bend, the cursor goes back in one step, as in F14.
- Where to: the last picture in which the finger was nearly still, if that was at most 0.25 s before the first picture with a bent finger. Otherwise, the last picture in which the ratio was no more than 0.05 below its middle value of the last 0.5 s, which is just before the finger began to bend. Without such a picture the cursor stays. The 0.25 s keep a lift-off in the middle of a stroke from undoing the whole stroke. Only a stroke that began less than about 0.25 s earlier can still be undone.
- **A finger that tips forward first:** a relaxing hand often lets the straight finger tip forward, and only then bends it or falls. If the finger had been tipped (ratio below 1.22) for at most 0.5 s, the cursor goes back to where it was before that. If it was tipped for longer, it was a move down, and that stays. The same counts for F14.
- **Corrected after Phase 0:** until then, a straight finger that tipped down counted as bent. In the final check that ended 6 of 10 moves down, and the cursor jumped back up by 100 to 800 points. Calculated with the corrected rule on the same hands, it happens in 1 of 10, and there the finger really folded.
- **Known limit:** a finger that folds slowly, over about 0.4 s, takes the cursor along. Once in Phase 0 it stayed about 80 points too low.

**F14. Lowering the hand, to rest or to press the trackpad.** The cursor is back within **10 points** of where the user left it, before the hand touches the trackpad, in 9 of 10 cases. A 24-point button has 12 points on each side of its middle.
- The hand counts as lowered as soon as one of these is true:
  - the palm falls faster than 3.5 hand lengths per second, in a single picture
  - the palm is falling and gets below 0.18 of the picture height
  - the palm is falling when it was last seen, and the hand is not seen for 0.1 s
  - the palm jumps further down than one hand can move (F15), and was falling just before or jumps mostly down. A quick hand blurs, and its palm is then found again in the wrong place
- As soon as one of these is true, this rule comes before F10, F13 and F15. It also counts while the cursor is stopped because a finger is bending, as long as pointing has not ended yet.
- Pointing then ends at once, and the cursor jumps to where the user left it, in one step.
- **Where the user left it:** the last picture in which the finger was nearly still, within the second before the beginning of the fall. If there is none, the picture of that second in which it was slowest. Only pictures count in which the cursor followed since pointing started this time. If there are none at all, the cursor stays.
- If the finger bends first, F13 has already brought the cursor back. When the hand falls after that, nothing more happens.
- **Aimed moves down are not taken back, except very quick ones with the whole hand.** Up to 900 points in 0.9 s stay. 900 points in 0.6 s reach 3.2, and it depends on the camera's noise how many of them are taken back (calculated: 6 to 55%). 900 points in 0.45 s, or the full height in 0.6 s, reach 3.6 to 3.7 and are undone, for example a flick to the Dock with the whole arm. Moves with the finger or the wrist are far below. A big stroke that starts low can end below 0.18 and would be undone too. In Phase 0, F14 took back none of 14 moves down, 3 of them as fast as the user could. The fastest reached 2.6, so the limit of 3.5 was never put to a real test. (That moves down jumped back for another reason is in F13.)
- A hand that leaves at the top or at the side without falling leaves the cursor where it is.
- **A very slow drop is not recognized reliably.** At 0.6 hand lengths per second (about 6 cm) or faster it is. At 0.5, the cursor comes back in 4 of 10 cases.
- **In Phase 0:** the cursor was back 0.4 to 1.4 s before the hand touched the trackpad, in all 25 presses. It was then 8 points from the middle of the dot in the middle case, and within 12 in 21 of 25.
- **Why this version:** other limits (3.0, 4.0), a cursor that stops for up to 0.2 s first, and a much simpler rule that goes back by a fixed time were calculated on the same 25 presses. Some fixed times were also calculated on 22 hands that fell in old recordings, where nobody was told to lower the hand (Section 11). Other limits and the stop hit just as many presses. The simple rule only keeps up if it goes back so far that it fails in the old recordings. So this rule stays, with 3.5 and without a stop.

**F15. Another hand.** If the camera switches to the other hand or to another person's, pointing ends and the cursor does not move. This is assumed when the palm is more than 0.5 hand lengths away from where it was in the last picture, or 1.0 if a picture was skipped, and F14 does not take the jump for lowering. That is faster than an aimed move can be. Whether the camera says left or right is not used, because in the recordings that flips about twice a minute without any change of hand. With the other hand at the chin and with a cup, the camera never jumped between the hands in Phase 0. Should it happen later, the app would have to look for two hands and stay with one. That would also change what scrolling and zooming get to see, so it is not done without need. A second hand beside the first may also be lower: its own jump does not count as falling. (Corrected after Phase 0, and tested only with a simulated hand.) One case remains: a second hand that is further below the first than beside it looks like a fall, and the cursor goes back to where the finger was last nearly still.

### 5.3 The trackpad always wins

**T1. Stop at once.** After any movement, press or scroll of a real trackpad or mouse, the app sends no further cursor movement. There is no exception, and none is planned. One that was already sent may still arrive, at most one screen refresh later. If the hand uses the trackpad before F14 has acted, the cursor stays where it is. That is a miss, and Q10 counts it.

**T2. Going on.** The finger waits until nothing real has happened for 1 s. One exception: if a press, with the movement just before and during it, moved the cursor by less than 4 points in all, the finger waits only until the button is released. Scrolling that glides on after the fingers left the trackpad does not count as use. The finger then goes on from where the cursor is.

**T3. Held button.** While a real button is down, the app never moves the cursor.

**T4. No blind movement.** If macOS refuses the app a view of the trackpad, or turns it off later, the app does not move the cursor at all. If macOS turned it off because the app was too slow, the app turns it on again at once, and this counts as a use of the trackpad (T2). If it was turned off on request, the app leaves it off, and the menu says why. Turning tracking off and on tries again, without a restart of the app.

**T5. Limit.** macOS has no public way to report a finger that only rests on the trackpad.

### 5.4 Next to scrolling and zooming

**G1. They come first.** The recognizers for scrolling, swiping and zooming see every camera picture as today. Without pointing before them, they behave as today, with one difference: a zoom out needs the thumb out to the side (Section 4). In the old recordings this changes no movement of the page.

**G2. The gesture that starts last wins,** as today:

| From | To | What the user does | Rule |
|---|---|---|---|
| Pointing | Scrolling | Raises the middle finger too | The cursor stops at once (F1). Scrolling starts after 0.06 s, as it does from zooming today. The usual 0.15 s lost the first flicks |
| Scrolling | Pointing | Curls the middle finger | The start pose of F1 for 0.3 s. Then the scroll and its glide end |
| Pointing | Zooming in | Touches the index fingertip with the thumb, then spreads | The cursor stops at once. Zooming starts after its usual time (0.12 s, in one case today 0.35 s), with G5 |
| Pointing | Zooming out | Moves the thumb out to the side, then closes | The cursor stops at once. Zooming starts after 0.3 s instead of 0.12 s, or after 0.12 s if the fingertips are more than 1.8 hand lengths apart |
| Zooming | Pointing | Lays the thumb against the hand | The start pose of F1 for 0.3 s. Then the zoom and its glide end |

**Closing the fingers first, straight from pointing, zooms in once they open again.** That is how zooming works today, and the user wants it to stay (Section 3). To zoom out from pointing, the thumb has to go out first.

A scroll or zoom that starts from pointing needs the hand in the usual active zone, as today, although pointing itself may go lower.

**G3. Why 0.3 s.** The recordings hold 84 moments inside scrolls that look like the pointing pose. The longest lasts 0.10 s, and 0.13 s in an earlier count that was less strict.

**G4. A drifting thumb does not zoom.** While pointing, a thumb that is out to the side for less than 0.3 s changes nothing on the page, on the way out or back. The exception is a wide spread (G2). In the pieces of the final check without zooming (A to D), the fingertips were never that far apart for longer than 0.04 s with the thumb out to the side. "Out to the side" means the same for pointing and for zooming then, measured with the fixed hand size. If the index knuckle is not seen, nobody can tell where the thumb is. A hand that points goes on pointing then. Such pictures do not break the 0.3 s of a thumb that was seen out, as long as at most 0.1 s passes between two pictures with the knuckle. Without pointing, a zoom out starts by the distance of the fingertips alone, as before.

**G5. Bending does not zoom.** A bent index finger can touch a resting thumb. While pointing and for 1 s after it, a touch starts a zoom only if the thumb itself has moved: at least 0.2 hand lengths away from any place it had in the last 1 s, seen from the index knuckle. A touch that was held back stays held back until the fingertips part, the thumb moves or the hand is gone. But every touch in that time makes a spread that follows within 0.7 s a zoom **in**. In a quick pinch, the index finger does most of the movement. Before this was added, quick pinches to zoom in made the page smaller.

**G6. No scroll from one finger at the top of the picture.** Today a scroll can start when the middle fingertip is cut off at the top. While pointing, this exception does not apply: the middle finger has to be clearly straight. This helps only for a moment: with the fingertip cut off, pointing ends after 0.1 s (F1), and one finger can scroll as today.

**G7. Raising the hand with the thumb out to the side** still starts a zoom after 0.12 s, as today. It happened twice in the first sitting, and never in the pieces A to D of the final check. So nothing is changed for it.

**G8. Proof.** Every recording is replayed before and after. The movement of the page must be identical, except where pointing takes over. With the try-out version, 27 of the 31 old recordings are identical. The other 4 differ in 6 short moments, 15 camera pictures in all out of 254,274, each of them while pointing takes over a hand that made gestures. The old recordings hardly test G4, G5 and G6. Those of Phase 0 do, and are replayed too.

### 5.5 Everything around it

**S1. Same guards as the other gestures.** A keystroke stops the cursor and blocks pointing for 1.5 s. If the hand is falling at that moment, the cursor goes back as in F14. Otherwise it stays where it is. macOS hides what is typed into password fields, so typing there does not stop the cursor. That is the same for today's gestures. Turning tracking off, a closed lid, a sleeping display or a camera interruption stop it at once.

**S2. Coding apps.** Pointing pauses there, as scrolling and zooming do today. The switch **Enable Scrolling in Coding Apps** covers pointing too, and is renamed **Enable Gestures in Coding Apps**. The user's current choice is kept.

**S3. What the user sees.** The HUD and the menu show `Pointing` in the color of an active gesture. Nothing else is added.

**S4. Permission.** Accessibility can look granted while macOS drops the app's events. So the app looks at the result while the user really points. Ten times a second while the cursor is being moved, it compares the place that macOS reports with the places it sent itself. If the reported place is more than 20 points away from every place sent in the last 0.2 s, and the trackpad was not used, movement is blocked. The menu then says so, with the existing link to System Settings. The message goes away once the places agree again and the finger has moved the cursor more than 20 points since it last started. The start alone proves nothing, because the cursor has not moved yet. This also notices a block that begins in the middle of a movement. The app never sends test movements. This check was not part of the try-out version.

**S5. Custom gestures.** They come with Milestone 3 and are suspended while pointing, as while scrolling. A custom pose with only the index finger up will not be possible.

**S6. Learning it.** The user learns the pose from a short message at the end of Phase 1. The app gets no tutorial.

---

## 6. The eyes: decided, but separate

**What the user decided stays:** the eyes bring the cursor close, the finger does the rest, and only while the finger is up.

**Nothing in this document uses the eyes.** Whether they help depends on one number that nobody has: how far off this camera is with this user's eyes. From published studies, 5 to 8 cm are likely in daily use. At that distance they help only on the longest moves, or not at all. At 3 cm they would help clearly.

**What comes next for them:** after Gate 1, and only if the finger feels right, the user is asked about a short test. It looks at dots on the screen, changes nothing in the app, and needs its own yes. The test, its privacy rules, what follows from each result, and the evidence are on a page of their own in the notes (`cursor-eye-test-note.md`). If the test goes well, the eyes get their own PRD.

---

## 7. Privacy

- **V1.** Pictures never leave memory. They are not stored, logged or sent. This holds for the app, the recording and the test programs.
- **V2.** The camera is turned on for a recording or a test only after the user said yes to that one.
- **V3.** Recordings hold positions of hand joints only. Those for pointing, in Phases 0 and 2, also hold the place of the cursor, the places of the dots shown, and the times at which the trackpad was used. Nothing of what is on the screen is recorded. They stay on this Mac, outside the repository, as long as they are needed to test changes. The user can have them deleted at any time.
- **V4.** Nothing here looks at the eyes or the face.

---

## 8. How quality is measured

### 8.1 The pointing test
It is needed at Gate 1 only, and is built in Phase 2. It measures the trackpad and the finger in the same way: 117 targets to reach and hold, and 60 where the user points, lowers the hand and presses. How it counts is in the notes (`cursor-pointing-design-draft.md`).

One user is enough to decide whether it works for that user. It says nothing about other people.

### 8.2 Goals

| | Goal | Basis | Checked at |
|---|---|---|---|
| Q1. 24-point targets reached and held within 4 s | 95% | judgment. Phase 0: 17 of 22 dots, so this would be missed today | Gate 1 |
| Q2. Bits per second, finger alone | at least 2.0 | Finger in the air with a special sensor: 2.7 to 2.8. Trackpads: 2.3 to 5 (Section 11). Phase 0: roughly 1.8, so this would be missed today | Gate 1 |
| Q3. Slipping out of a target again | at most once in 3 targets | judgment | Gate 1 |
| Q4. False starts in the existing recordings (42 minutes) | at most 25. At most 3 leave the cursor more than 100 points away, none more than 200 | Replayed with the try-out version: 6, one of them over 100 (155) | Every change |
| Q5. 30 minutes of ordinary work: typing, reading, trackpad, hand at the face | The app moves the cursor by more than 20 points at most once | judgment | Gate 1 |
| Q6. Raising the hand | F3. Following starts within 0.6 s of raising the hand in the middle case, and within 1 s in 9 of 10 | Phase 0: 0.33 to 0.50 s in the middle case in each piece. 9 of 10 within 0.47 to 1.1 s, once 1.7 s. Left out here: 2.95 s in the press test and 1.24 s in the other moves | Gate 1 |
| Q7. Holding still, lifting off, lowering | F7, F13, F14. 20 times each | Phase 0: letting go 2 to 11 points off, holding still 6 points and once 43 (Section 9) | Gate 1 |
| Q8. Existing gestures | G8 | - | Every change |
| Q9. The user's verdict | "feels right", after a day of ordinary use | The user judges by feel | Gate 1 |
| **Q10. Point, lower the hand, press:** 24-point targets hit by the first press | at least 90% | judgment. This is what the feature is for. Phase 0: 21 of 25, and 30 of 35 with the press test before it. **When the user lowered the hand without being told to: 0 of 3** | Gate 1 |

If a number and the user's verdict disagree, both are reported and the user decides.

### 8.3 Performance

| | Requirement | Today, on this Mac (M5 Pro) | Checked at |
|---|---|---|---|
| P1. Camera picture taken until the cursor starts to follow it | 110 ms in the middle case, 130 ms in 95%. No camera setting is clearly quicker (Phase 0) | 91 and 111 ms. The camera itself takes 81 of them | Gate 1 |
| P2. Load with a hand up and the HUD visible | at most **45%** of one core, as in `PRD.md` | About 40%. Moving the cursor and watching the trackpad are not measured yet | End of Phase 1 |
| P3. Power with a hand up | at most 10% more while pointing than while scrolling: average power of processor, graphics and Neural Engine together, in milliwatts, from Apple's `powermetrics`, 15 minutes each, same brightness, on battery | Not measured. Camera and hand detection run in both cases. The tool needs the user's password, so the user starts it | Gate 1 |
| P4. Load without a hand | stays under 10% of one core, as in `PRD.md` | 9.2% | End of Phase 1 |
| P5. Even movement | fewer than 1 in 100 screen refreshes are missed while the cursor moves and the HUD is visible | Not measured | Right after the core of Phase 1, before anything is built on top |

In all, the user feels about 150 ms of delay in quick moves, and up to about 250 ms in the tiniest corrections of 3 to 5 points, where the smoothing takes longer. These are added up from parts, not measured. Gate 1 measures it from finger to screen with a phone that films both in slow motion, if the user agrees to that.

---

## 9. Phases and gates

| Phase | What is done | What the user can try |
|---|---|---|
| **0. Try it first.** Done | Checks of macOS, a check of the camera's delay, a throwaway try-out version, and recordings while it was used | The cursor really followed the finger, outside the app |
| **1. Finger,** after a yes | First the core: F1 to F3, F5, F6, F8, F11, F13, F14, T1 to T4, G1 to G3, S1, S2. P5 is measured right after it. Then the rest of Section 5 | **Points with the finger and presses the trackpad,** right after the core. Zooming from pointing, tilting and short losses are still rough then |
| **2. Tuning** | Start values on the real camera, first the way back of F14. Pointing test. 30 minutes of ordinary work | Everyday use |

Each phase that changes the app ends with an independent review, a commit when the user says so, and an update of this document. Each phase runs in its own session.

### Results of Phase 0 (2026-12-29)

**The Mac and the camera.** All checks of macOS passed: moving the cursor, buttons, Dock and corners, the trackpad taking over at once, presses at the new place, clocks and permission. Both permissions, Accessibility and Input Monitoring, were granted. Whether Accessibility alone is enough has not been checked yet. No setting of the camera is clearly quicker than today's, so it stays. (Its delay was 75 ms in this check and 81 ms in an earlier one. The difference is not explained.)

**The final check,** with the user, in five short pieces:

| Check | Needed | Result | |
|---|---|---|---|
| **Pressing after pointing:** the cursor is on a 24-point dot when the hand touches the trackpad | 22 of 25, and 8 of the 10 slow ones | 21 of 25, and 8 of 10. But the slow ones were hardly slow (see below) | **One short** |
| - in time | before the hand touches | 25 of 25, 0.4 to 1.4 s before | Good |
| The pose is seen within 0.3 s, and then holds | 9 of 10, and 95% of the pictures | 58 of 63, and 96 to 100%. In the piece for letting go only 5 of 8 | Good |
| No zoom while only pointing | 0 | 0 in pressing, moving down and letting go | Good |
| Moving down is not taken for lowering, pointing low does not end | at most 1 of 10, and none | 0 of 10, and 0 of 3 | Good |
| **Moving down does not jump back up** (not asked for in the plan, found afterwards) | - | It did in 6 of 10, by 100 to 800 points. Calculated with the corrected F13: 1 of 10, where the finger really folded | **Corrected.** The user: "it works". Not recorded |
| No jump to the other hand | 0 | 0 | Good |
| Letting go after a rest, within 10 points | 8 of 10 | 3 of 4 (2, 4, 4 and 11 points). A fifth did not count, because the hand left the picture. Two more in an earlier recording: 4 and 4 | **Open:** too few tries |
| Letting go in a stroke, half of the way is kept | 9 of 10 | 3 of 3 | **Open:** too few tries |
| Scrolling from pointing and back | 17 of 20 ways | 8 of 10, after a change 6 of 6 (3 there, 3 back) | Good after the change, few tries |
| Zooming in from pointing and back | 17 of 20 ways | 7 of 10, after a change 10 of 10 (5 there, 5 back) and 2 of 2 | Good after the change, few tries |
| **Zooming out from pointing and back** | 17 of 20 ways | 6 of 10, then 4 of 10. In a third try all 5 were done, but in 4 of them the page got bigger first | **Missed, and accepted by the user** |

- **Pressing.** The four misses were 17 to 20 points from the middle of a dot with a radius of 12. In three of them the user then moved the cursor onto the dot with the trackpad, and pressed. So 24 of the 25 presses themselves were on the dot. With the press test before it (9 of 10), 30 of 35.
- **Told to lower the hand, or not.** The page asked for the press once the cursor had rested on the dot. Where the user waited for that, 21 of 22 presses hit. Three times the hand went down before, as it would in daily use, and all three missed. That is the most important thing to tune.
- **Slow presses.** The hand should come down in about 1.5 s. It really took 0.8 to 1.1 s. So truly slow lowering is known only from calculation.
- **Speed.** From dot to dot it took 2.0 s in the middle case and 9.3 s at most, 17 of 22 within 4 s. That is roughly 1.8 bits per second. For the goals of Q1 and Q2 it has to get quicker.
- **Letting go.** How the distance is measured was corrected after the recording: from the beginning of the bend, not from the moment the app noticed it. Measured the old way, 2 of 5 were within 10 points.
- **Zooming out.** The user closes the fingers first, and that is how zooming in starts. Closing first could zoom out instead. The user turned that down: "i want zoom out and in to be how it has been".
- **Zooms while only pointing.** In the pieces for scrolling and zooming, two zooms started before the dot asked for one. In both, the thumb really went out wide.
- **Holding still** was not good every time. 6 points in one recording. In the other 43, from one moment in which the finger dipped for 0.3 s.
- **In the user's words,** in this order: "when i could use it, it felt pretty good. However, it kept switching to zoom and when i tried to move to the right, it didnt move". Then "not the best, i couldnt move the pointer well at all". After changes "Much better". About the first long sitting "it didnt go well at all". After the thumb rule was changed "It feels good", and on zooming in from pointing "Zooming feels right". About the version with the last corrections: "nevermind it works".

**What was done differently from the plan for Phase 0**
- The first sitting was stopped after 16 of 66 dots. It was too long, and the thumb rule was wrong. Two short tests with fewer repetitions replaced it.
- The second sitting was split into five pieces, each sorted by kind. All 25 presses stayed. Of everything else, about half was done.
- The rule for the way back was not chosen after the first sitting, because there were too few presses. It was compared on the 25 presses of the final check instead. By the letter of the plan, going back by a fixed 0.2 s with a limit of 3.0 would have won, as the simplest rule (21 hits, 7 of them slow). It was not taken, because it does worse on hands that nobody told to come down: 15 instead of 18 of 22 (Section 11).
- With 21 of 25, the plan asks for one change and a repetition of all 25 presses. No version that was planned hits more, so nothing was repeated. **The user decided to go on with 21.**
- Scrolling and zooming were changed after the final check and done again, zooming out three times.
- F13 and F15 were corrected after the final check, and the start of F1 was made stricter. This was calculated on the recordings: all 25 presses, letting go and the old falls come out the same or better, and of 214 real starts none is lost and 3 come later.
- One of the 10 dots of the press test is counted as missed, because the trackpad reported nothing for 18 s.

**First step of tuning in Phase 2.** Going back one camera picture further than F14 says would have hit 22 of the 25, and changes nothing in the old recordings. The plan for Phase 0 ruled out more versions of F14, and this one was found on the same presses. So it is an idea and no result. Approving this document allows it to be tried in Phase 2.

**Second idea for tuning.** At the start of a hold, two wrong pictures in a row could be allowed instead of one (0.115 s instead of 0.08). In the recordings of Phase 0, 21 of 268 times of pointing would begin 0.04 to 0.5 s earlier, and none is added. The old recordings stay the same.

**If pressing fails at Gate 1,** the user picks:
- press the trackpad or a key with the other hand
- a click by hand. That changes the decision "Only moving first", and is planned in a session of its own already
- stop

### Gate 1: after Phase 2
Q1 to Q10 and P1 to P5.
- **All met, and it feels right:** the finger part stays. The eye test is offered (Section 6).
- **Something is missed:** one more round of tuning. Pressing is the likeliest: at the 84 to 86% of Phase 0, Q10 is missed. Then the user decides: keep it as it is, keep it with a switch of its own, or remove it.
- If the finger does not feel right, the eye test is not started. The eyes cannot repair it.

---

## 10. Risks and honest limits

| Risk or limit | What it means | What is done about it |
|---|---|---|
| The thumb out to the side while raising the hand | Starts a zoom instead of pointing. Ignoring the thumb would take over about 140 zooms in the recordings | G7. Not seen in the final check |
| Zooming out straight from pointing | The user closes the fingers first out of habit. Then the page gets bigger first. In the last try this happened in 4 of 5 | Kept on purpose: the user wants zooming as it has been |
| The press misses | The most serious risk of this feature. The cursor was always back in time, but in 4 of 25 presses 5 to 8 points beside a 24-point dot, mostly because it had not settled when the hand went down | F14, Q10. The first thing to tune in Phase 2. If Gate 1 fails, the user picks another way to press (Section 9) |
| An aimed move down is taken back | Either it looks like lowering the hand, which needs a very fast move with the whole arm: none of 14 in Phase 0. Or the finger bends on the way: 6 of 10 before the correction, 1 of 10 calculated after it | F13, F14. The user says it works. It is measured again right after the core |
| The cursor comes back to the wrong place | It happens when the hand drops while the finger is still moving, right after a last correction without a pause, and when the finger folds slowly before the hand falls. In Phase 0 the user was told when to press, so there was nearly always a short pause. In daily use there may be none. The three presses without it all missed | F13, F14, Q9, Q10 |
| False starts | About one in seven minutes with a visible hand, nearly all under 2 cm | Q4, Q5. A switch at Gate 1 if it disturbs |
| Delay of 0.15 to 0.25 s | The cursor trails the finger, and can overshoot small targets. In a study, pointing got worse by about a fifth of a mouse's performance for every 50 ms beyond 58 ms | Quicker smoothing for the pointer. The camera's delay cannot be lowered (Phase 0). If it still bothers the user, looking ahead by one camera picture is tried. That would soften F8, so the user is asked |
| Slower than a trackpad | Roughly 1.8 bits per second in Phase 0. 2 to 2.5 are hoped for after tuning and practice. This is a judgment: no study of a finger with a laptop camera was found | Said openly. Q1, Q2 |
| Small buttons | A window button is 12 to 14 points. The cursor wanders by 6 to 9 | Slow speed at rest (F6). No promise below 24 points |
| Tooltips may not appear | They need a cursor that is completely still | Ignoring movements below 1.5 points was tested and does not solve it: the cursor would stay still for half a second in only 18% of the held moments. Looked at again in Phase 2 if the user misses them |
| Pressing the trackpad with the other hand nudges the cursor | The target can be missed at the last moment | T2. If it happens often, clicking by hand is the next question |
| Hot corners | A fast finger can run into one. The one that macOS sets by default (Quick Note, bottom right) needs a click to open | As with the trackpad (F12) |
| Tired arm | Unknown with the elbow on the desk | Small movements (F6), quick lifting off (F4, F13). Asked in Q9 |
| The hand leaves the picture at the bottom | The cursor stops. In the first sitting the hand was out of the picture 45% of the time | The HUD shows the hand and whether the app sees it |
| Fingertip leaves the picture at the top | Pointing up with a high hand stops | F10 |
| macOS 27.3 has a stricter setting for apps that control the Mac. | Pointing, and also today's scrolling and zooming, may stop until the user changes a setting | S4 notices it and says so. To be checked before the user updates |
| The start values were chosen on the same recordings that test them | The numbers look better than they will be | The final check in Phase 0 used fixed rules, except for scrolling and zooming (Section 9). Phase 2 uses the live camera |
| Clicking by hand is being planned in a session of its own | It touches the same files, above all `GestureEngine`. Two sessions must not change them at the same time | One after the other. The second starts from the finished work of the first |

---

## 11. Evidence

The short version. What the user really did in Phase 0 is in Section 9. All results, with their programs, are in the notes (`cursor-pointing-evidence.md`, `cursor-pointing-review-log.md`). *Measured* means on this Mac or on the older recordings: positions only, 42 minutes with a visible hand, nobody pointing on purpose.

**Where the cursor goes back to.** Share within 10 points. *Calculated* on two kinds of real hands: the 25 presses of the final check, where the user was told when to lower the hand, and 22 hands that fell in the older recordings, where nobody was.

| | 25 presses: on the dot | 22 older falls: within 10 points |
|---|---|---|
| **F14, limit 3.5** | 21 | **18**, with the corrected F13 19 |
| F14, limit 3.0 or 4.0, with or without a stop | 21 | not calculated |
| Fixed 0.10 / 0.13 s | 11 to 14 / 15 to 16 | not calculated |
| Fixed 0.20 s, limit 3.0 / 3.5 / 4.0 | 21 / 20 / 17 | 15 / 14 / not calculated |
| Fixed 0.3 s, limit 3.5 | 23 | 13 |
| Fixed 0.4 s, limit 3.5 | 24 | 15 |
| F14, one camera picture further back | 22 | 18 |
| F14, 0.07 to 0.1 s further back | 23 | 17 |

A fixed time looks better on the presses the longer it is, because the user stood still on the dot until told to press. In the older falls it leaves the cursor more than 100 points away in 3 to 5 of 22, F14 in 1, and in none with the corrected F13. Everything else in this table was calculated before that correction.

**Slow falls, made up** over the recorded noise of still fingers: with F14 the cursor comes back in 94 to 100% of smooth ones (6 to 12 cm in 1.5 s), 97% at a steady 0.6 hand lengths per second, and 41% at 0.5. A last correction without any rest before the fall is kept in only 31%.

**Aimed moves down with the whole hand.** For a smooth stroke, the highest speed is 2.4 hand lengths per second for 500 points in 0.7 s, 3.2 for 900 in 0.6 s, and 3.7 for 900 in 0.45 s. Another shape of the stroke changes the second one to between 2.9 and 3.3. Share of moves of 900 points in 0.6 s that are taken back, with the noise of a still hand and with the most noise that a moving hand may have. *Calculated:*

| Limit | Still hand | Most noise | Falls seen by speed |
|---|---|---|---|
| 3.0 in one picture | 100% | 99% | 80% |
| **3.5 in one picture** | 6% | 55% | 73% |
| 4.0 in one picture | 0% | 6% | 63% |

**Everything else, in short**
- **False starts:** with the try-out version, 6 in 42 minutes, 7, 38, 50, 64, 95 and 155 points far. With the earlier start at a ratio of 1.25 there were 22. *Measured.*
- **Holding still:** the cursor wanders by 6 points in the middle case, 9 in 9 of 10. *Measured.*
- **Raising the hand:** the first 0.2 s would move the cursor by 16 points in the middle case and 123 in 9 of 10. With F2 it is 1 and 27. *Measured.*
- **The pose:** if the thumb is ignored at the start, pointing would begin about 170 times, about 140 of them inside zooms. *Measured.*
- **Speed curve:** from index finger movements in the air at a laptop, 10 people ([AutoGain](https://arxiv.org/pdf/1611.08154)). F6 is slower for slow movement.
- **Relative, not fixed positions:** 9.6% against 56% errors on the smallest targets, 12 people ([Vogel 2005](https://www.dgp.toronto.edu/public_user/ravin/papers/uist2005_distantpointing.pdf)).
- **Delay:** harmless up to about 58 ms, then about a fifth of a mouse's performance lost for every 50 ms, 12 people ([Pavlovych 2009](https://vvise.iat.sfu.ca/user/data/papers/latencyjitter.pdf)).
- **Other pointers:** finger in the air with a special sensor 2.7 to 2.8 bits per second ([2015](https://pmc.ncbi.nlm.nih.gov/articles/PMC4327015/), [2014](https://vvise.iat.sfu.ca/user/data/papers/inairpointing.pdf)). Laptop trackpads 2.3 to 4.95 ([2019](https://www.yorku.ca/mack/hcii2019.html), [2015](https://www.figlab.com/research/2015/gaze-gesture)).
- **macOS 27.3** has a new setting for apps that control the Mac ([Apple](https://support.apple.com/149699)). That posted events fall under it comes from developers' reports.

---

## 12. Technical points that are settled

Tried on this Mac in Phase 0, and kept for the app. The files and interfaces for Phases 1 and 2 are in the notes (`cursor-pointing-design-draft.md`) and are part of what is approved now.

**Built differently from that design in Phase 1.** None of it changes a rule:
- Tilting (F9) and the check for blocked movement (S4) have files of their own, `HandTilt.swift` and `BlockedMovementCheck.swift`. Otherwise two files would have become too long.
- Starting to watch the trackpad throws no error. The app asks for the state before every movement anyway, and finds the reason there, also before anything is watched.
- While macOS does not show the trackpad to the app, it tries again every 2 s. A permission that is given later works without a restart.
- A button that is already down when the app begins to watch counts as held.

- **Coordinates.** The fingertip comes mirrored, with the origin at the bottom left, and is turned into hand lengths. From there on everything is in macOS screen points, with the origin at the top left.
- **One clock:** the host clock, in seconds. Camera pictures and trackpad events are converted to it where they come in.
- **Before every single event** the app asks whether the trackpad is in use or was used since pointing started. If so, nothing is sent until pointing starts again.
- **Going back.** The app remembers for 10 s where the cursor was for each camera picture. So it stays right at the edges too. It goes back at most once for each start.
- **Where a start begins.** Right after the app has moved the cursor, macOS can still report the older place. So within 0.25 s after its own last movement, the app goes on from the last place it sent, unless the trackpad was used since then, S4 found movement blocked, or that place is on no display any more. Later it asks macOS.
- **The app's own events** are recognized by the process number in each event. It was right for all 600 events of the test, so no extra mark is needed.
- **The trackpad is never held back** after an event of the app: own event source, suppression interval 0, all local events permitted.
- **Scrolling that glides on** (T2) is recognized by the momentum phase in the scroll event.

---

## 13. How this document was checked

Before Phase 0: two internal rounds and four outside reviews. The code of the try-out version was reviewed by two independent agents. After Phase 0, this version was checked against the recordings and the code by an agent that did not write it. It found 20 points, among them the jumps in moves down. All are corrected or named here. All points and what became of them are in the notes (`cursor-pointing-review-log.md`).

**What Phase 0 changed in the rules:** what counts as "thumb out", and that one ring or little finger may open (F1), jumps downward (F14, F15), quicker starts of scrolling and of a wide zoom out from pointing (G2), and a spread right after a touch zooms in (G5). **Changed after the user's last try, from recordings only:** a stricter start and a tipped finger (F1, F13), and another hand that is lower (F15). The user says that version works. It was not recorded, so its numbers are calculated.

**Phase 1.** The app's version was replayed next to the try-out version, on the 31 old recordings and the 12 of Phase 0. The page moves the same in every picture, and all 268 times of pointing in the recordings of Phase 0 start, end and leave the cursor alike. 100 parts of the rules were switched off one after the other, and at least one test fails for each. Two agents that did not write the code reviewed it, a third one reviewed the corrections, and a fourth one the corrections after that. Two corrections had gone too far: a straight finger with a hidden joint could undo a move down once its tip was hidden too (F10), and a thumb that was out for a moment could start a zoom (G4). Both are corrected.
- **Corrected after the review:** a hand that stayed tilted for 2.5 s could not tilt again (F9). A picture without a hand did not break the hold that ends a scroll or zoom (F2). If the finger had been tipped before a press on the trackpad, bending it after the press left the cursor up to 200 points off (F13). A pinch that passed through the pointing pose made the page smaller (G5). A hidden index knuckle could turn pointing into zooming (G4). A bent finger that disappeared while the hand sank slowly left the cursor up to 170 points too low (F10). A permission that was missing at the start was not noticed later (S4). None of these corrections changes anything in a recording.
- **Not followed:** the approved F10 could be read so that a hidden fingertip alone means lowering, whenever the hand moves down. In the recordings that would undo a long aimed move down of about 1,050 points, and improve nothing. So a straight finger needs a hidden palm as well, as in the version that was tried.
- **Known:** if a joint of the finger is hidden just before the fingertip of a really bent finger disappears, the bend is not certain. Pointing then ends only after 0.35 s without the fingertip, and the cursor does not go back. In calculated examples it stays 126 to 430 points off after letting go, more if the finger tipped forward first, and 470 to 560 points too low when the hand falls. Before that was changed, a move down of a straight finger was undone instead. The change made no difference in any of the 43 recordings.
- **Left for Phase 2:** if a joint of the index finger is not seen, a finger that looks short counts as bent at once, even if it is only tipped forward. If the middle joint is not seen, every finger does. A more patient version changes some recordings for the better and some for the worse. A bend with a hidden joint could also count as certain if the finger was not tipped forward before. That brings the cursor back in more cases of letting go and falling, and undoes some moves down (calculated). New recordings have to decide.
- **Known:** the message about blocked movement (S4) stays until the finger moves the cursor again. If macOS ever stopped showing the trackpad without saying so, the app would not notice.

**What nobody has tried yet:** everyday use, the left hand, pointing for longer than a few minutes, and the pause in coding apps.

---

## 14. After approval

1. Phase 2 starts in a new session, from this document. Clicking by hand comes after pointing, because both change the same files.
2. Changed in `PRD.md` with Phase 1: Section 2, "No Cursor / Mouse Pointer Replacement" became "No mouse replacement beyond the pointing described in `PRD-cursor-pointing.md`". Section 6 got one entry that points to this document.
3. `PRD.md` has the new name of the switch for coding apps, **Enable Gestures in Coding Apps**.
4. The try-out version is thrown away when Phase 1 no longer needs it for comparison. Its code goes into the app only with the usual tests and review.
