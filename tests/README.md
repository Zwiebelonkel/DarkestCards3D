# Feature checks

`door_sign_visibility_test.tscn` loads the full Main scene and checks all eight
signs from the actual hub/room camera positions. Each sign must face its room
and sit beyond the exposed leaf surface, rather than facing into the connector.
A rendered run captures all eight closed doors with dark and lit lettering in
`test-user/door-sign-*.png`. Marker: `DOOR_SIGN_VISIBILITY_TESTS: PASS`.

`access_key_tray_test.tscn` also verifies the supplied door-sign model on all
eight moving leaves, the four destination names and return labels, dark unused
keys, a single flicker on successful key opening, steady light after reload and
scene recreation, normal room travel and reset for a new profile. Its rendered
run captures the dark signs and each opened destination. Marker:
`ACCESS_KEY_TRAY_TESTS: PASS`.

`used_toilet_paper_test.tscn` verifies the stained sheet's real forward rigid-body
throw, floor collision, shared dissolve shader, three-second hold and 0.8-second
disappearance. Marker: `USED_TOILET_PAPER_TESTS: PASS`. A rendered run captures
the intact/stained and dissolving sheet under `test-user/used-paper-*.png`.

`card_heal_sweep_test.tscn` checks the pixelated 0.7-second healing sweep,
shared body/art coordinates, measured height, blood/Holo/poison coexistence,
per-card materials, snapshot/zero-heal exclusions, replay and setup/death cleanup.
Use an isolated fixture and marker `CARD_HEAL_SWEEP_TESTS: PASS`; a rendered run
captures bottom/middle/top/finished phases in `test-user/heal-sweep-*.png`.
`healing_syringe_test.tscn` also verifies the sweep on production regeneration,
neighbor healing, Heal events and deduplicated fighter/spectator healing RPCs.

`story_item_use_test.tscn` checks real tray clicks, the tracked eye toss without
hands, pulling from the roll's actual strand, tearing a separate sheet and moving
it fully below the screen, bounded downward camera motion, all room
contexts, recipient exclusions, repeat/cancel/focus-loss/teardown, camera and
input restoration, used-paper completion/cancellation/cleanup, and unchanged
inventory/save bytes, and the roll's complete exit below the moving camera
without a visibility pop (44 checks). Run an
isolated match-feature fixture with `STORY_ITEM_USE_TESTS: PASS`; a rendered
run captures gesture phases in `test-user/item-use-*.png`. The existing
`prisoner_trade_test.tscn` and `boiler_puzzle_test.tscn` cover the NPC exchanges.

`card_status_vfx_test.tscn` checks the supplied Poison and Curse shaders on
real Card3D instances: status lifetime/cleansing, reapplication, blood/Holo
coexistence, one-shot curse casts, duplicate/live/joining snapshots, curses at
zero attack, stolen cards, setup and death cleanup. Use an isolated match-feature
fixture and marker `CARD_STATUS_VFX_TESTS: PASS` (25 checks). A rendered run
captures the real table and diagnostic details under `test-user/status-vfx-*.png`.

`deck_progress_hints_test.tscn` checks recursive optimal deck selection against
exhaustive search, upgraded stats, exact owned copies, save rollback, opening
slots, deck count/hover, the Repair Bot terminal secret, one-time key redemption,
angel clues, level-up popups and per-profile first-game hints. Create an isolated
copy with `tools/ux/prepare_validation.ps1`, then run the scene with marker
`DECK_PROGRESS_HINTS_TESTS: PASS`. A rendered run captures the deck, hovered
values, Repair Bot back, level popup and tutorial in `test-user/ux-*.png`.

`shotgun_presentation_test.tscn` checks the real victory choice, breathing idle,
minimal mouse rotation with offscreen clamping and focus-loss recovery, upward
recoil/backward flight, bounded camera shake, one gameplay shot, cancellation
during raise/flight and later replay in 16:9 and 4:3. Run through
`tools/shotgun/prepare_validation.ps1` with isolated saves and marker
`SHOTGUN_PRESENTATION_TESTS: PASS` (35 checks). A rendered run saves captures
and motion samples under `test-user/shotgun-presentation/`.

`shotgun_finisher_test.tscn` verifies the optional weapon choice after each owned
Story victory, real button input, original pistol route, hidden inventory gun,
3D shotgun shot, floor-mesh contact, disabled sprite/material billboards,
fast camera route, authored fist frames, distinct Space presses, idle recovery,
20-punch Kill sequence, saved ending, interruption cleanup and mode gates.
It also covers the growing blood.png pool, one BloodBurst per hit, particle
cleanup/budgets, floating fists and the short camera pull/return on every hit.
It now includes the hit-18 mercy dialogue, explicit choices, both saved endings,
white fade, increasing blood border, a pause before newPlayer rises, shared
intro text with Steam/Du labels, cancellation during the intro and both actual
automatic transitions to `credits.tscn` (155 checks).
Run with isolated saves and `SHOTGUN_FINISHER_TESTS: PASS`. The former
`shotgun_encounter_test.tscn` now runs the same replacement coverage.

`finisher_credits_transition_test.tscn` keeps Main as the actual current root
scene with an active cinematic during teardown. It checks both automatic
endings, the pause/fade, hidden defeated text/buttons, saved branches and the
unpaused credits (15 checks). Use isolated saves, a rendered job and marker
`FINISHER_CREDITS_TRANSITION_TESTS: PASS`. This fixture exposed null SceneTree
accesses that reparenting Main before the transition had masked.

`story_item_objects_test.tscn` checks the original Silver Bullet, Holy Water,
Crucifix, Jester Eye and Toilet Paper models, spinning acquisitions, disabled
physics picking, upgrade wall/detail, journal articles/gallery and trade tray.
It also checks exact geometry contact on the ritual sockets. Use an isolated
profile and marker `STORY_ITEM_OBJECTS_TESTS: PASS` (88 checks). A rendered run
saves views under `test-user/story-items/`. See
[physical story items](../docs/validation/story-items/contract.md).

`multiplayer_character_creation_test.tscn` checks the first Multiplayer click,
cancel/Escape retry, explicit Apply (including defaults), direct lobby
continuation, saved confirmation, slot/restart persistence and pause cleanup.
Run with isolated settings and marker `MULTIPLAYER_CHARACTER_CREATION_TESTS: PASS`.

Rearrange is covered by `event_cards_test.tscn`: real two-click targeting,
cancel, invalid targets, preserved combat state, new-slot input, replacement
after death, and AI play. `event_cards_network_test.tscn` verifies both fighters,
stale requests, node identity, mirrored positions and duplicate snapshots.
The visual suite saves `event-cards-rearrange{,-first}.png`.

`poison_syringe_test.tscn` verifies the one-second needle entry, separate
plunger stroke and upward exit, actual poison application, multi-hit deduplication,
shield/zero-damage exclusions, periodic ticks, immediate confirmed-death cleanup,
survival saves, target/match cleanup and mirrored
fighter/spectator impacts. Use the isolated fixture and `POISON_SYRINGE_TESTS: PASS`.
The off-desktop `tools/poison_syringe/visual.tscn` runner captures the four phases
and four detail angles; see [poison-syringe.md](../docs/poison-syringe.md).

`random_damage_coin_test.tscn` checks the original model's two faces, metallic
material without emission, per-strike reveal-before-attack timing, damage matching,
multi-hit attacks, normal counters, cancelled matches, repeated attacks after
cleanup, and host-selected faces on mirrored fighter/spectator presentations.
Use the isolated match-feature fixture with `RANDOM_DAMAGE_COIN_TESTS: PASS`.
`tools/random_damage_coin/visual.tscn` captures both faces, side views, flight and
dissolve on the real table; pass `--output=<absolute-directory>` through the owned
render job. See [random-damage-coin.md](../docs/random-damage-coin.md).

`piss_event_test.tscn` checks the targetless legendary event, actual hand click,
AI play, both rows' hidden values and effects, hover and damage-number concealment,
replacement cards, live state changes, blocked passes, two complete affected
turns, refresh, spectators, tabletop trajectory and cleanup. Its rendered run
saves `piss-event-{before,legendary-card,stream-hidden,restored}.png` and a small
30-frame performance sample. Run it with the isolated match-feature runner and
success marker `PISS_EVENT_TESTS: PASS`. `event_cards_network_test.tscn` also
checks Piss from either fighter over ENet, mirrored durations, spectator views,
duplicate snapshots and stale requests. See [event-cards.md](../docs/event-cards.md).

`eternal_suffering_test.tscn` covers Credit Card's innate-only sacrifice,
escalating persistent damage, neighbor cleansing and Draw on Death on both
sides. `eternal_suffering_network_test.tscn` checks the suffering state and
private death rewards across two real local ENet peers. The rendered local
suite saves `eternal-suffering-active.png` and `eternal-suffering-cleansed.png`.
See [eternal-suffering.md](../docs/eternal-suffering.md).

`card_combat_indicators_test.tscn` verifies shrinking/fading consumed one-use
seals, live hover updates, colored poison/stun/curse indicators, their lifecycle,
network snapshots, stolen-card redraws, and production poison hits/ticks. Its
rendered run saves `battle-indicators-{before,consuming,after}.png`.
See [card-combat-indicators.md](../docs/card-combat-indicators.md).

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/card_combat_indicators_test.tscn' -SuccessMarker 'CARD_COMBAT_INDICATORS_TESTS: PASS' -ImportAssets
```

`character_customization_test.tscn` checks dynamic face/hat/mouth discovery,
no-mouth defaults and legacy saves, all composites and shared eye/mouth colors,
saving, responsive main-menu controls, the static local microphone avatar with
voice-level shake, multiplayer
portraits and the production roster RPC across host, guest and spectator ENet
peers. Run with isolated saves using `run_match_feature_tests.ps1`,
`-ImportAssets`, `-TestScene res://tests/character_customization_test.tscn` and
`-SuccessMarker 'CHARACTER_CUSTOMIZATION_TESTS: PASS'`. Add `-Visual` for captures.
`run_character_catalogue_export_test.ps1 -Godot <engine.exe>` separately tests
folder discovery from an actual exported PCK. See `docs/character-customization.md`.

`multiplayer_character_exit_test.tscn` checks the actual winner/loser cinematic
for host and guest, plus disconnected exits: keep the opponent through the
shot, restore standard Satan while hidden below the scene or behind blackout,
reject late avatar reapplication, and restore the chosen look in the next match.
Use the isolated runner with success marker `MULTIPLAYER_CHARACTER_EXIT_TESTS: PASS`.

`crucifix_return_test.tscn` checks the one-time Satan sequence on returning
from the graveyard after the Jester trade, the separate Holy Water flag,
all five languages, camera/audio restoration and failed-save retry. The
existing `holy_water_return_test.tscn` exercises the original return dialogue.
`basement_item_return_test.tscn` reuses the Crucifix checks for a basement
return ending at the pack shop. All three verify the inward-facing arrival,
idle stability, subsequent A/D turns and a later return without a dialogue.

`boiler_puzzle_test.tscn` checks the numbered 3.4 / 5.1 / 5.8 / 1.3 solution,
first cocaine use, actual valve release and tray input, atomic failed-save
recovery, the Jester Eye → Crucifix exchange, Story Cards grouping and reload.
Marker: `BOILER_PUZZLE_TESTS: PASS`. See [boiler-puzzle.md](../docs/boiler-puzzle.md).

`satan_playtime_test.tscn` covers the global 150-minute timer, persistence,
slot independence, deferred hub encounter, Steam name, continuous laughter,
input locks and camera/pause restoration. Use isolated saves; marker:
`SATAN_PLAYTIME_TESTS: PASS`. See [satan-playtime.md](../docs/satan-playtime.md).

`npc_prisoner_animation_test.tscn` checks delayed table appearances after real
key use and turning toward Satan, rising/fading, departures on the actual
victory shot, left/right movement, the Jester/Prisoner handoff and skip cleanup.
Marker: `NPC_PRISONER_ANIMATION_TESTS: PASS`. See
[npc-rescue.md](../docs/npc-rescue.md).

`npc_rescue_test.tscn` checks hidden/free NPCs, key activation, the Jester →
Prisoner sequence, blocked services, persistence and the Angel's first-station
camera/dialog. See [npc-rescue.md](../docs/npc-rescue.md).

`npc_rescue_intro_test.tscn` covers each rescued NPC's one-time first-station
greeting, face approach, exact camera return, input locks, persistence,
translations and interrupted visits. Marker: `NPC_RESCUE_INTRO_TESTS: PASS`.

`prisoner_trade_test.tscn` checks the near-prisoner Klopapier exchange, real tray
input, atomic consumption/reward, context gates and Holy Water's Story Cards
group. See [prisoner-dialogue.md](../docs/prisoner-dialogue.md).

`weed_reward_test.tscn` checks the story-level-seven weed drop, the admin drop
button, real hover/pickup, 60-second camera/audio effect with five-second fades,
emissive Hint1, persistence and cleanup. `pump_puzzle_backend_test.tscn` checks
all switch combinations, the first-trip gate and atomic Klopapier acquisition;
the pump and key-tray suites also cover the real reward reveal and collection.
Prepare isolated
saves with `tools/weed/prepare_validation.ps1` and run through Godot MCP. See
[weed-reward.md](../docs/weed-reward.md).

`achievement_manager_test.tscn` checks the ten Steam achievements, all eight
rarity acquisition triggers, persistence and failed Steam store retries with a
fake backend. The Satan stream/jumpscare suites also exercise their actual
achievement hooks. See [steam-achievements.md](../docs/steam-achievements.md).

`bed_seating_test.tscn` checks both authored jackpot-room beds: yellow hover,
walk/turn/sit, facing the opposite bed, Escape return, exact camera restoration,
approach clearance, repeat input and Pause. Use an isolated project; marker:
`BED_SEATING_TESTS: PASS`. See [bed-seating.md](../docs/bed-seating.md).

The Jester station/focus suites exercise explicit Sacrifice / Do not sacrifice
buttons and the card's synchronized slide-in. Text/outside clicks leave the
choice open. See [jester-offering.md](../docs/jester-offering.md).

`collection_escape_test.tscn` checks Escape and outside-click closing for card
details and empty/populated deck views, including entry/return animations,
held gestures, repeated Escape and precedence over Pause and MenuNavigation.
Use an isolated project with redirected saves. Marker: `COLLECTION_ESCAPE_TESTS: PASS`.

`card_detail_rotation_test.tscn` checks left-button drag rotation in both card
detail views, back-face regrabbing, full turns, release outside, pause/focus
cancellation, card switching and an overlapping real Add to Deck button.
Run with isolated saves; see [card-detail-rotation.md](../docs/card-detail-rotation.md).

Pack finish checks and render fixtures are documented in
[pack-surfaces.md](../docs/pack-surfaces.md). `pack_surface_test.tscn` checks all
three heightmaps, laminate profiles and shop previews; `pack_surface_context.tscn`
captures a purchase in the actual hub. Run with isolated saves. The existing
`pack_foil_test.tscn` covers the full purchase/peel/reward/reset regression.

`basement_pump_control_test.tscn` checks real basement door travel, cabinet
hover/camera focus, all five independent switches and their yellow/up and
green/down lamps, rapid clicks, journal/pause/turn locks, session state and
unchanged save files. Run with `run_match_feature_tests.ps1`,
`-TestScene 'res://tests/basement_pump_control_test.tscn'`,
`-SuccessMarker 'BASEMENT_PUMP_CONTROL_TESTS: PASS'` and `-ImportAssets`.
The visual run also captures the initial mixed, all-up and all-down positions.

The [basement cat encounter](../docs/basement-cat.md) has a dedicated atomic
save/reward backend runner and `basement_cat_test.tscn` for actual door, D-key,
hover and click input. The integration suite verifies both choices, pauses,
failed-save retry, the shared gun effects, permanent absence and the looping
`catSpare` animation after reload. Use `-QuitAfterFrames 12000` for the visual
suite, which visits the basement repeatedly with fresh scene instances.

Black Market coverage is documented in [black-market.md](../docs/black-market.md).
The dedicated backend runner checks daily offers, direct purchases, profile
isolation and failed-save recovery. `black_market_room_test.tscn` uses actual
pointer input and the shared camera for room travel, board focus, purchases,
upgrade previews and pause/turn/travel locks.

Egg hatching uses the real table death/replacement flow. The dedicated suites
cover the 25% hatch chance, ownership-independent Chick creation in the Egg's
slot, ordinary draws after failed hatches, protection from lethal damage,
unchanged decks, multiple deaths, poison/combat, resets and duplicate removal.
The network suite uses real ENet peers to check authority, shared identities,
in-place hatching alongside normal draws, repeated snapshots and spectator state.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/egg_hatch_test.tscn' -SuccessMarker 'EGG_HATCH_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/egg_hatch_network_test.tscn' -SuccessMarker 'EGG_HATCH_NETWORK_TESTS: PASS' -ImportAssets
```

Run from PowerShell with the path to your Godot 4.4.1 executable:

```powershell
./tests/run_progression_tests.ps1 -Godot 'C:/path/to/godot.exe'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/card_death_test.tscn' -SuccessMarker 'CARD_DEATH_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/deck_stack_test.tscn' -SuccessMarker 'DECK_STACK_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/multiplayer_exit_test.tscn' -SuccessMarker 'MULTIPLAYER_EXIT_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/network_lifecycle_test.tscn' -SuccessMarker 'NETWORK_LIFECYCLE_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/upgrade_cost_test.tscn' -SuccessMarker 'UPGRADE_COST_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/god_pack_unlock_test.tscn' -SuccessMarker 'GOD_PACK_UNLOCK_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/holo_match_network_test.tscn' -SuccessMarker 'HOLO_MATCH_NETWORK_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/holo_cards_test.tscn' -SuccessMarker 'HOLO_CARDS_TESTS: PASS' -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/replacement_network_test.tscn' -SuccessMarker 'REPLACEMENT_NETWORK_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/card_blood_test.tscn' -SuccessMarker 'CARD_BLOOD_TESTS: PASS' -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/special_cards_test.tscn' -SuccessMarker 'SPECIAL_CARD_TESTS: PASS' -Visual -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/collection_interaction_test.tscn' -SuccessMarker 'COLLECTION_INTERACTION_TESTS: PASS' -Visual -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/eimer_card_test.tscn' -SuccessMarker 'EIMER_CARD_TESTS: PASS' -Visual -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/lava_effect_test.tscn' -SuccessMarker 'LAVA_EFFECT_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/event_cards_test.tscn' -SuccessMarker 'EVENT_CARD_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/event_cards_network_test.tscn' -SuccessMarker 'EVENT_CARDS_NETWORK_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/event_cards_visual_test.tscn' -SuccessMarker 'EVENT_CARDS_VISUAL_TESTS: PASS' -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/pack_foil_test.tscn' -SuccessMarker 'PACK_FOIL_TESTS: PASS' -Visual -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/pack_quantity_test.tscn' -SuccessMarker 'PACK_QUANTITY_TESTS: PASS' -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/pack_batch_test.tscn' -SuccessMarker 'PACK_BATCH_TESTS: PASS'
```

Pack quantity checks click the real machine screen through its world-to-viewport
input forwarding. They cover the level-2 unlock, compact red/white controls,
the 41-coin/eight-pack limit, total prices for multiple pack types, dynamic
balance changes, and the existing God Pack lock. Two paid Basic packs then
run through foil tearing, reveal and collection in sequence, charging once
and unlocking the shop only after both are collected. The visual run saves
`pack-quantity-level-1.png`, `pack-quantity-8-packs-limit.png`, and
`pack-quantity-2-packs.png` in the isolated test directory.

Pack batch checks exercise the screen's level-2 guard, invalid and overflowing
quantities, total payment, synchronous signal reentry, sequential foil/reveal/
collection, and the eight-pack purchase with 41 coins. Unused packs still waiting
in the queue are refunded when leaving the screen or loading after interruption;
the pack already handed to the player remains charged. Wallet checks cover atomic
debit and queue persistence, failed saves and retries, exactly-once recovery,
stale reservations after reset, and simultaneous pending slot-payout recovery.

Pack foil checks exercise purchases, progressive tearing, reverse pulls,
release and regrab, focus loss, automatic detachment, reveal, collection and
reset for Basic, Ultra and God packs. They check the deformed grip's real
collision bounds, isolated mesh/material resources, original pack artwork,
single charges and exactly 5/7/10 collected cards. The visual run saves
`pack-foil-<type>-<stage>.png` for sealed, partial, released and detached foil.
The foil follows the camera-projected seam; perpendicular dragging lifts the
free strip. Releasing preserves the tear and lets the strip relax. Tuning lives
in PackOpeningScreen's `Pack Top Drag` / `Rip Physik` inspector groups.

The progression tests use a small temporary project. The match tests copy the
project and its imported assets to a temporary directory, redirect saves there,
and replace the Steam transport with a fixture. Import the project in Godot before
running these match tests. Add `-Visual` to render spectator and 3D visor views
(`level-visor-opening.png`, `level-visor-open.png`, `level-visor-main-menu.png`)
in the printed test directory. The tests never modify the player's saved profile.
Use `-ImportAssets` when testing newly added art; imports run in the temporary copy.

Coverage includes level boundaries, XP overflow, level bonuses, legacy saves,
profile reset, live 3D progress, persistent hinges, fullscreen top-pixel hover,
hinge interaction and removed status labels,
physical coin-clicker input in the main menu and spectator view, persistent
per-click rewards, immediate coin balance, and blocked clicks behind the visor,
exact hundredth-coin accumulation, fractional purchases and legacy balance migration,
role capacities and admission, spectator
departure, spectator board/camera/input, normal client board mirroring, and
duplicate result rewards. Match reward checks cover win/draw/loss coins with
and without a level-up, one combined saved balance, host/client results and
offline game-over checks. These checks do not replace a live four-client Steam test.

Combat regressions cover prompt replacement draws during the full death flight,
resetting both active animations safely, draw origins at the current pile top,
and exact remaining-card stack heights from 100 down to zero. Exit tests cover
deferred and idempotent transport teardown and the host waiting for the guest
to disconnect after both cinematics. Native Steam crashes still require a live
run with both Steam clients; the automated exit tests use a transport fixture.
The replacement-network test uses two real local ENet peers to exercise the
production guest RPCs, queued snapshots, consecutive double deaths, early
replacement draws, and late packets after the retired cards have been freed.
It also injects late battle packets after cinematic cleanup while the transport
is still connected for the exit handshake. Exit checks cover the corresponding
presentation barrier and stale Steam lobby callbacks.

Card blood checks cover isolated BloodMix materials, timed fading and repeated
hits, snapshot preservation, replacement cleanup, shield blocks, counter and
thorns survival effects, poison, and duplicate remote effects. The visual run
saves `blood-clean.png`, `blood-hit.png`, `blood-fading.png`, and `blood-faded.png`.
Card3D's `Treffer-Blut` inspector group controls fade duration (5 seconds by
default), maximum coverage, and color.

`blood_decal_test.tscn` checks hit and kill stain placement against the imported
tabletop in both GameTable and Main, including animated card heights, all four
mesh corners, inherited table scaling, random rotation, and fade cleanup.
Run with the isolated match test runner and marker `BLOOD_DECAL_TESTS: PASS`.
Rendered runs also save `blood-decal-GameTable.png` and `blood-decal-Main.png`.

Spectators join before the host starts the match. Completed matches award
100/50/25 XP plus 10/5/2 Soul Coins for win/draw/loss. Level-up bonuses are added
on top of those match coins. Level 2 requires 100 XP and grants 25 Soul Coins;
each further level needs 50 more XP and grants 10 more Soul Coins than the last.
The 3D visor's clicker requires ownership of the `clicker` special card. It grants
0.02 Soul Coins plus 0.01 per owned `clicker_upgrade` copy on each left click.
Balances are stored as integer hundredths (`currency/coin_cents`) and displayed
with two decimal places; old whole-coin and fractional saves migrate on load.
Upgrades alone do not unlock the button. The unlock card is obtainable once,
including across cards drawn in the same pack. Existing duplicate unlocks convert
to upgrade copies on load, retaining their instance IDs and total card count.
Both cards are in normal pack pools and are excluded from decks,
AI combat pools, multiplayer payloads and combat upgrades. Their ownership
persists in the existing collection save.

Collection checks cover top-right amount labels, hover after detail close and
navigation, deck-fan transitions, and unavailable deck actions for special cards.

Eimer is an uncommon combat card with 1 attack, 5 HP and the Lava effect, available
in the usual uncommon pack pool. Lava hits every living opposing card on the
board together at attack impact, using normal damage mitigation. Only the
selected defender counters. A multi-strike can hit surviving original targets
again, but never cards drawn as replacements during the same action. Lava does
not add a second Cleave splash. Its standalone upgrade-effect rarity is legendary
because its damage scales with the attack of the card carrying it.

The Eimer card test checks collection/deck and pack availability, upgrade/effect
preservation, artwork and effect-icon loading, plus a real Card3D preview. Lava
combat tests exercise full-board hits, defense effects, simultaneous deaths,
replacement safety and normal single-target combat regressions.

Event checks cover the finite shared logical deck, effect-only draws, Switch identities,
all Strength tiers, legal targets, one event before an attack, two-owner-turn
Block duration, fully blocked passing, Steel replacement and combat-state
preservation, simultaneous and multiple kill triggers, KI ordering, and reset.
The event network suite uses real loopback ENet peers to check private hands,
host validation, mirrored targets, stale/duplicate/spectator requests, and
presentation barriers. The visual fixture checks the hidden event deck and original
match camera, then renders private hand peek/hover, Block badge, public reveal,
and a narrow viewport. Production Steam
transport still requires a live multiplayer check.

Screen input checks use the production upgrade and pack-shop meshes, collision
signals and SubViewports to verify button hover, press and release across a
3-by-3 grid, including after parent rotation and nonuniform scaling. Run with:

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/screen_input_test.tscn' -SuccessMarker 'SCREEN_INPUT_TESTS: PASS' -Visual
```

Omit `-Visual` for input-only checks. The visual run also verifies exact CRT
marker bounds at 1000x650 and 1000x720 without a controller script, plus disabled
effect pass-through, and saves `screen-input-crt-*.png` in the isolated test directory.

Room travel checks exercise the standalone hospital door's hover and fixed frame,
camera flights through the two doorways, repeated round trips, A/D alignment in
both rooms, restored hub interactions, and blocked travel during packs, matches,
lobbies and pause. The visual run saves `room-travel-*.png` in the isolated copy.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/room_travel_test.tscn' -SuccessMarker 'ROOM_TRAVEL_TESTS: PASS' -ImportAssets -Visual
```

The reusable scenes are `scenes/props/HospitalDoor.tscn` and
`scenes/rooms/EmptyHospitalRoom.tscn`. The latter is instanced beside the hub in
Main. `scripts/rooms/build_hospital_shell.py` regenerates the textured room shell
with its door opening from the original hospital model; it leaves that model intact.

Starting-hand progression checks cover the five unique special cards, sequential
pack eligibility, duplicate reveal/collection callbacks, exact persisted instances,
resetting all slot unlocks, and exclusion from combat decks and upgrades. The visual
run also saves `starting-hand-cards.png` with all five real card previews.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/starting_hand_progression_test.tscn' -SuccessMarker 'STARTING_HAND_PROGRESSION_TESTS: PASS' -ImportAssets -Visual
```

Starting-hand backend checks exercise saved sparse slot positions, moving and
swapping chosen copies, replacement from the fan, exact duplicate-copy identity,
legacy decks, random gap filling, short decks with a chosen fifth slot, local
initial dealing and validated online preferences. Empty short-deck positions
never create cards or appear as card data in snapshots. UI checks use real mouse
input and Main's shared camera for locked drops, exact target assignment, gaps,
replacement, swapping, removal, reopening, reset/random decks, pause/focus
interruption and a narrower viewport. The visual run saves `starting-hand-*.png`.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/starting_hand_test.tscn' -SuccessMarker 'STARTING_HAND_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/starting_hand_ui_test.tscn' -SuccessMarker 'STARTING_HAND_UI_TESTS: PASS' -ImportAssets -Visual
```

Deck fan geometry checks inspect actual even- and odd-card layouts and verify
that the imported card faces remain separated, including the middle pair.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/deck_fan_depth_test.tscn' -SuccessMarker 'DECK_FAN_DEPTH_TESTS: PASS' -Visual
```

Startup checks cover fullscreen defaults and reset while preserving saved windowed
preferences, plus Main's five-second wake blur from 5 to 0.265, pause/resume,
material isolation, scene reentry and interrupted teardown. They also run the
actual death/blackout/reveal sequence, verify the faster 2.5-second wake blur,
repeated wake interruptions and exclusion of the shared win/music reveal.
The visual run saves `wakeup-start.png`, `wakeup-settled.png` and
`wakeup-death-midpoint.png` in the isolated copy.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/startup_settings_test.tscn' -SuccessMarker 'STARTUP_SETTINGS_TESTS: PASS' -Visual
```

Cheat checks exercise the actual paused settings menu, exactly one level per
click with its normal coin bonus, fractional coin balances, save/reload, all five
unique starting-hand unlocks, partially unlocked collections, live deck slot
refresh, and coin grants during a pending slot payout. The visual run saves
`settings-cheats.png`.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/settings_cheats_test.tscn' -SuccessMarker 'SETTINGS_CHEATS_TESTS: PASS' -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/slot_machine_test.tscn' -SuccessMarker 'SLOT_MACHINE_TESTS: PASS' -ImportAssets -Visual
```

Slot checks cover the four physical buttons, bets, reel symbols and payouts,
plus all five tiers of reward glow, particles and animated payout announcements.
They verify that failed settlements, duplicate callbacks, losses and off-room
wins cannot trigger a reveal, and that leaving or pausing cancels it safely.
Visual captures include `slot-machine-gold-reward.png` and `slot-machine-win.png`.

Secret door-key checks cover silent knife acquisition, unique saved ownership,
exclusion from random rewards and combat, the collection's rendered **Zur Tür**
action, standalone collection handoff, the actual camera/opening sequence,
locked-door bypass prevention, room return, reset and preserved A/D alignment.
Room-travel and slot suites seed an already-used key to test their own features.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/slot_room_key_backend_test.tscn' -SuccessMarker 'SLOT_ROOM_KEY_BACKEND_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/slot_room_key_ui_test.tscn' -SuccessMarker 'SLOT_ROOM_KEY_UI_TESTS: PASS' -ImportAssets -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/key_door_test.tscn' -SuccessMarker 'KEY_DOOR_TESTS: PASS' -ImportAssets -Visual
```

The pinned knife-card check uses the real Main knife, tests its blade/card
intersection, face-down orientation, paper thickness, disabled card picking,
actual mouse throw, shared flight/rotation/hide and unique secret reward.
Visual runs save `knife-card-table.png`, `knife-card-closeup.png` and
`knife-card-flight.png`.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/knife_card_test.tscn' -SuccessMarker 'KNIFE_CARD_TESTS: PASS' -ImportAssets -Visual
```

Upgrade-collection checks separate combat cards and the key from passive
upgrades without changing owned instances, clicker bonuses or starting slots.
The room integration uses Main's actual travel/turn camera and mouse input to
reach every mounted card, inspect details, close with Escape, pause, update
counts while a detail is open, and return to the hub. Captures are
`upgrade-room-wall.png` and `upgrade-room-detail.png` in the isolated directory.
Settings outline checks cover all seven sliders and both checkboxes, including
disabled/checked states, usable track width and actual volume/pitch drags.

Wall-camera checks move the actual pointer over a backing gap, verify closer
framing without oscillation, and animate the actual mounted card to detail and
back without a duplicate or close button. They check intermediate flight poses,
camera/control locks until return completes, rapid close during entry, repeated
close, and preserved card identity across collection refresh. The standalone
wall check also resets the collection during both flights. Pointer exit, pause,
turning, room travel and a return visit to the PackShop exercise camera cleanup.
Visual runs save `wall-focus-before.png`, `wall-focus-focused.png`,
`wall-focus-card-entry.png`, `wall-focus-card-detail.png`,
`wall-focus-card-return.png` and `wall-focus-released.png`.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/collection_filter_test.tscn' -SuccessMarker 'COLLECTION_FILTER_TESTS: PASS'
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/upgrade_room_collection_test.tscn' -SuccessMarker 'UPGRADE_ROOM_COLLECTION_TESTS: PASS' -ImportAssets -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/wall_collection_focus_test.tscn' -SuccessMarker 'WALL_COLLECTION_FOCUS_TESTS: PASS' -ImportAssets -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/settings_outlines_test.tscn' -SuccessMarker 'SETTINGS_OUTLINES_TESTS: PASS' -Visual
```

Card-fusion checks cover all six rarity transitions, exact consumed copies,
deck and starting-hand reservations, protected cards, mixed rarities, stale
selections, duplicate callbacks, save failure and reload. The workbench test
uses the real room camera and mouse rays to page, filter, select and fuse
physical cards, pause and return to the hub with current collection counts.
It checks that right-clicking creates no enlarged preview, preserves the
selection and leaves room controls available, and that extra instruction
and consumption text is absent from the workbench.
It also pauses during fusion and unloads Main before the animation finishes,
then reloads the saved reward to check interrupted exchanges.
The visual run saves `fusion-workbench-{overview,selected,reward,empty}.png`.
Use `-ImportAssets` to register the new workbench script in the isolated copy.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/card_fusion_test.tscn' -SuccessMarker 'CARD_FUSION_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/fusion_workbench_test.tscn' -SuccessMarker 'FUSION_WORKBENCH_TESTS: PASS' -ImportAssets -Visual
```

Journal checks cover the complete card/event/effect catalogs and game rules without
changing ownership, decks, upgrades, currency, or random outcomes. Integration
uses J/Escape and actual mouse rays to open, browse, and close the physical book
in both rooms and during battle. It checks camera and graphics restoration,
interrupted animations, blocked world input, and real incoming online attacks
while reading. The visual run writes `journal-*.png` in the isolated copy.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/journal_content_test.tscn' -SuccessMarker 'JOURNAL_CONTENT_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/journal_test.tscn' -SuccessMarker 'JOURNAL_TESTS: PASS' -ImportAssets -Visual
```

Localization coverage validates all five UTF-8 CSV columns, formatting placeholders,
scene captions, native Godot imports, language persistence and live language changes.
The world test checks pack quantity, selected upgrades, forge inputs, currency and
card state, and writes screenshots of the pack and upgrade screens in each language.
Card and journal tests also measure translated text against the actual 3D surfaces.

```powershell
python -X utf8 tests/audit_localization.py --scenes
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/localization_ui_test.tscn' -SuccessMarker 'LOCALIZATION_UI_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/localization_table_test.tscn' -SuccessMarker 'LOCALIZATION_TABLE_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/card_localization_test.tscn' -SuccessMarker 'CARD_LOCALIZATION_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/model_localization_test.tscn' -SuccessMarker 'MODEL_LOCALIZATION_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/journal_localization_test.tscn' -SuccessMarker 'JOURNAL_LOCALIZATION_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/world_localization_test.tscn' -SuccessMarker 'WORLD_LOCALIZATION_TESTS: PASS' -ImportAssets -Visual
```

Catalog structure and authoring rules are documented in [localization.md](../docs/localization.md).

Damage-number checks exercise actual local attacks, counters, thorns, multiple
strikes, lava, cleave and poison, including armor, blocked hits and lethal damage.
They verify mirrored clients and spectators, duplicate and stale packet rejection,
snapshot updates without replay, and cleanup when the match ends. Numbers show
the damage taken; a completely blocked hit displays `0`.
Settings coverage also verifies that disabling numbers immediately clears active
popups while paused, preserves combat and blood effects locally and online, and
does not replay old hits when numbers are enabled again.
The visual test checks the 3D pop, blink, rise, separate simultaneous numbers and
fade without changing card state. It saves `damage-number-flash.png`,
`damage-number-blink.png` and `damage-numbers-simultaneous.png` in the isolated copy.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/damage_numbers_test.tscn' -SuccessMarker 'DAMAGE_NUMBERS_TESTS: PASS' -ImportAssets
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/damage_number_visual_test.tscn' -SuccessMarker 'DAMAGE_NUMBER_VISUAL_TESTS: PASS' -ImportAssets -Visual
```

Presentation preferences default to enabled and persist independently. Settings
tests cover existing config files, save/reload, reset, live checkbox updates and
all five translations. Turn-arrow tests use Main and real pointer events to
check edge visibility, click-only rotation, both rooms, modal input locks and
the retained A/D controls. The arrows render beneath the existing lens and CRT
filters and disappear when their setting is disabled.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/presentation_settings_test.tscn' -SuccessMarker 'PRESENTATION_SETTINGS_TESTS: PASS' -ImportAssets -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/graphics_settings_test.tscn' -SuccessMarker 'GRAPHICS_SETTINGS_TESTS: PASS' -Visual
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/turn_arrows_test.tscn' -SuccessMarker 'TURN_ARROWS_TESTS: PASS' -ImportAssets -Visual
```
