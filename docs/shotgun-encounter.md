# Optional shotgun victory finisher

After collecting the ritual shotgun, each offline Story win offers **Shotgun**
or **Pistol**. The choice is shown after rewards have been saved. The shotgun
is never equipped from the inventory. Pistol keeps the existing win cinematic;
training, losses, draws and multiplayer never enter this story ending.

Shotgun uses the supplied 3D double barrel and its muzzle/shot effect. Its raise
eases into a small settling motion, then breathes with 6 mm of idle movement.
Smoothed, clamped mouse sway adds at most 0.65 degrees of yaw and 0.42 degrees
of pitch. The aim camera stays fixed. The shot freezes the displayed weapon
pose, kicks the barrel upward, then throws the gun overhead and behind the
camera in 0.42 seconds. The short 70 ms muzzle/light pulse, lower-pitched shot
and 1.5x victory camera shake are specific to the shotgun; pistol defaults are
preserved. Mesh depth testing stays enabled. Reset cancels idle, flight, flash
and sound before another choice can start.

`tests/shotgun_presentation_test.tscn` covers idle, extreme pointer input,
focus loss, one-shot emission, upward/backward flight, camera shake, interruption
and replay, and 16:9/4:3 viewports. Rendered evidence is saved under
`docs/validation/shotgun-presentation/`.

Satan flies behind the table and lies face up on the actual hospital floor. Both the
sprite and material billboards are disabled. Floor height is sampled from the
room mesh, with 0.008 clearance. The camera jumps directly over the table in
1.15 seconds, following a continuous forward arc with 1.6 m of extra height
at its midpoint. Before moving, it raises its gaze for 0.12 seconds
while the table occludes Satan's cropped torso. The jump keeps a gaze
10 degrees above the horizon, leaving the portrait's bottom edge outside the
view. Only once standing over Satan does it tilt down for 0.26 seconds into
the original face close-up. The lower edge remains below / behind the camera
throughout that reveal, including before the fists appear. FOV and the final
punch camera pose are unchanged.

The user's `FinisherCanvas/PlayerFistsMount/fists` supplies the three frames:
frame 0 idle, frame 1 left punch, frame 2 right punch. Each distinct Space press
alternates hands; held keys/echo cannot add hits. Idle returns after 0.18 seconds.
The fists float vertically by 8 reference pixels on a three-second cycle,
including during punches. Every punch snaps the camera 0.12 m toward Satan,
then returns to the exact rest pose over 0.16 seconds without accumulating drift.
It also briefly raises the existing lens blur by 0.12, returning to its original
value within 0.14 seconds. Rapid punches cannot accumulate blur strength.

A flat `blood.png` pool appears beneath Satan on the floor. It grows slowly on
its own and expands smoothly with each punch, up to 3 m. Each distinct hit also
emits the original BloodBurst3D from his face, using 250 particles with a short
lifetime; all effects are cleared on reset. The pool stays below Satan's sprite.
Only finisher burst instances use a face-sized box emitter (0.46 m wide,
0.56 m long and 0.03 m deep), centered on the existing face impact position.
Their particle material is duplicated before configuring the emission area;
the shared BloodBurst3D scene and all other blood bursts keep point emission.

The finisher now has thirty punches: `satanPanic.png` loops from the initial
shot through hit 9, hit 10 switches to `satanPanic2.png`, and hit 20 switches
to `satanPanic3.png`. All three supplied sheets contain two square frames and
loop at 8 fps. Phase changes happen once, so later punches in the same phase
do not reset its animation timer. Each sheet has its own matching emission map.

Satan's sprite trembles continuously while alive, including between punches
and during the plea. Local in-plane amplitudes are 0.002, 0.005 and 0.010 m,
with frequencies 14, 19 and 25 Hz. Motion is always relative to the saved
sprite pose, avoiding floor penetration, camera movement and cumulative drift.
Pause freezes it; Kill, mercy and reset remove the offset completely.

On hit 28 he says
“Du hast gewonnen.” and “Lass mich leben und ich lasse dich gehen.” in the
existing NPC panel. **Weitermachen** resumes the remaining two punches;
**Gnade zeigen** stops the attack and fades to a pure white ending over 1.4 s.
Space and Escape cannot accept a choice accidentally.

Hit 30 plays the new two-frame Kill sheet once at 10 fps, keeping the second
frame displayed after completion. The Kill emission map was rebaked to match
the new sheet. The camera then stands up on Satan's
side of the table over 1.2 s. The opposite seat stays empty for **1 s**
(`new_player_pause_duration`), before `newPlayer` rises from under the table
over 1.1 s. This actor uses only `player/faces/1.png`: no hat, white emissive
eyes and a dark silhouette. Its ordinary depth test lets the table hide the
lower body during the rise.

The five original introductory sentences are shared with `SatanGreeting`.
They now appear under the player's Steam persona, or localized **Du** when no
name is available. The anonymous new arrival is addressed as **Abschaum**.
After either ending, **ENDE** remains for two seconds, then fades out over
0.8 seconds and automatically opens `scenes/ui/credits.tscn`. The additional
defeated sentence and credits button are hidden. A failed save alone exposes
the existing retry control. Credits own their existing music and roll.

Every real punch also increases the existing blood-border shader's opacity
and width. Its pattern stays stable and the strength persists between hits.
Each hit additionally sprays six independent screen droplets through
`bloodOnScreen.gdshader`. They slowly roll downward with thin trails and fade
over 4.5–6.5 seconds; later hits do not restart older droplets. Up to 48 droplets
share one shader pass, with oldest slots replaced during rapid punching.
Reset clears this cumulative effect and restores the normal timed overlay's
defaults. Ending overlays render above all blood/lens passes for a pure white
mercy screen. `metadata.story_ending` stores `kill` or `mercy`; only the kill
branch sets the historical `satan_finished` flag.

Current validation (2026-11-20): `tests/shotgun_finisher_test.tscn` passed
**236 checks** headless and rendered, including the 10/20/30 hit boundaries,
three increasingly strong trembling phases, pause, drift-free sprite reset,
both new Kill frames and both endings. The rendered run passed again after
reducing tremble amplitudes by roughly one third at the user's request.
`character_eye_glow_test` passed 291 checks with the new maps.
Phase/Kill captures and the report are in `docs/validation/shotgun-finisher/panic-phases/`.
Camera-approach validation additionally samples seventeen points across the
entire bottom edge on each walking/reveal frame: no sampled point entered
the frustum (0/1564 headless, 0/1360 rendered). The face remains in the final
frame. Chronological rendered views were inspected; the storyboard, final
close-up and report are in `docs/validation/shotgun-finisher/camera-approach/`.
Full-scene runs retain the existing ObjectDB exit-leak warning.

The current compressed import of player face 1 also exposed a pre-existing
CPU image-compositing issue during the ending fixture: image copies now
decompress before conversion and tinting. The full ending renders without
engine errors. The broader character-customization fixture still assumes
uncompressed source images in its pixel comparisons and cannot validate the
current compressed face import; it was not counted as a passing check.

Earlier validation: `tests/shotgun_finisher_test.tscn` passed **155 checks**, including real
GUI clicks, ownership/reload, exact horizontal floor contact, hand alternation,
rapid input, camera pull/return, blood growth/bursts/cleanup, fist bobbing,
cancellation, excluded modes, both mercy choices, saved branches, both automatic
credits transitions, Steam/fallback speaker labels, the empty-seat pause and
interruption during the final dialogue. Its rendered run used isolated saves
and Dummy audio, with no engine errors. The 42 original greeting checks also
passed; that fixture intentionally emits a save-failure error to test rollback.
Normal exit regression coverage passes 290 checks. A separate 15-check root
scene fixture reproduces the original null `paused` error before the fix and
checks both transitions with the cinematic still locked. `GameTable` marks
its teardown before emitting completion, so Main cannot restore controls in
rooms that have already left the tree. Normal completion remains synchronous.
Live Steam and
exports were not tested. Current ending evidence is in
`docs/validation/shotgun-finisher/mercy-ending/`.

The previous clicker-rack equip/shoot/dialogue flow is superseded. Its historical
captures remain under `docs/validation/shotgun-encounter/`. Current captures and
reports are under `docs/validation/shotgun-finisher/`.
