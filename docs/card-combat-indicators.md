# Battle seals and status indicators

Shiny grants show a persistent rainbow `+N` beside both printed stats on every
recipient, including the source. It stays visible until the corresponding Shiny
source dies or leaves that team. Each recipient remembers the latest grant from
each source; surviving sources retain their own display contribution when another
dies. Earned battle stats are unchanged by removing a source's display. The
labels follow stat bobbing and card movement, with no expiry, fade or upward drift.
Ordinary attack/HP text excludes tracked Shiny gains; only the rainbow labels
present that bonus. Actual battle stats still include the gains, and snapshots
and theft retain the display offset. Fresh setup resets it.
Attack leaves room for Swarm Power; HP places its bonus on the left. Larger
glyphs use ordinary depth testing, so knives and other foreground objects occlude them.

The display is independent of the damage-number preference. Hidden stats conceal
it temporarily; fresh setup and recipient death clear it. Source IDs and active
amounts travel in battle snapshots, so even an initial client snapshot displays
the current bonus. Duplicate snapshots preserve the rainbow clock. No source IDs
or presentation state are saved to the permanent collection.

Insurance adds an amber seal using `insurance.png` in the same upper status row
as Poison, only on cards deployed in combat. Collection, deck and journal previews
do not show the counter seal. It starts at zero and counts actual damaging contacts, including the
lethal hit, using the same `insurance_hits` state as its payout. Shields, zero
damage and periodic damage do not increment it. Snapshot restoration and theft
retain the exact counter; fresh setup resets it. Hidden values conceal the whole
seal and death retires it. Five simultaneous status seals use tighter spacing.
All numeric status-seal counters use large centered white VCR digits, with a
dark outline and automatic fitting for longer values. Numbered seals dim the
underlying artwork to a faint silhouette while keeping the colored rim bright;
unnumbered seals retain the original icon brightness.

`shiny_stat_bonus_test.tscn` checks persistent grants, separate sources, source
death and survival saves, initial and duplicate snapshots, colors, visibility and
spacing. It passes 53 headless checks and 72 rendered checks. Rendered captures
include the actual tabletop camera with bonuses still visible after three seconds
and their removal after the source dies. `insurance_badge_test.tscn` checks the
live counter, ownership/state restoration, concealment and five-seal layout (21
rendered checks before the combat-only gate; its focused combat-context suite
passes 23 headless checks). Existing Shiny balancing, combat and status suites cover the
shared gameplay and indicator paths.

The three consumable defensive effects (`shield_first_hit`, `last_stand`,
`grave_return`) lose their printed seal as soon as their actual combat charge is
used. Each seal shrinks and fades over 0.32 seconds. Its hover area and its entry
in an already-open effect overview become unavailable immediately. Other seals
keep their original slot. The owned card and shared catalogs are unchanged;
fresh battle setup restores the charges and full-size seals.

Applied statuses appear in a compact row starting at the card's upper-right
corner, using the existing effect symbols:

| Status | Color | Value |
| --- | --- | --- |
| Poison | Green | Remaining owner-turn damage ticks |
| Stun | Yellow | Icon until the next selected attack is skipped |
| Curse | Purple | Attack removed by applied curses |
| Insurance | Amber | Collected damaging hits, starting at zero |

New statuses pop into view. Expired poison and consumed stun shrink and fade
away; refreshing either during its exit cancels the pending hide. Curse lasts
for the battle instance. Event Block uses an embedded knife for its remaining
owner turns; see `docs/event-block-knife.md`.

`Card3D` owns gameplay state and updates `CardCombatIndicators`, which handles
only presentation. Poison application and ticking now use card methods so the
display updates at the same combat boundary as the state. Curse's transient
penalty is included in network and stolen-card snapshots. Repeated snapshots of
unchanged card data update combat state without rebuilding the artwork or
restarting seal animations. Initial snapshots and stolen-card redraws hide
already-spent seals immediately.

## Swarm Power multiplier

On table cards, Swarm Power appends a smaller orange `×2`, `×3`, etc. to the
printed base attack. A single living copy has no suffix. For example, `2 ×3`
means six outgoing attack damage before other damage modifiers; HP stays
unchanged. As in combat, only identical card IDs count, including living copies
on either side. Different Swarm species do not combine. Counterattack damage
continues to use the base attack.

The table derives the suffix from its current board each frame, using the same
copy-count helper as combat. Only factor changes rebuild the suffix. Draws,
deaths, growth and online snapshots therefore update it without extra network
state or changes to owned cards. The suffix follows the attack number's motion,
adapts its spacing to curses/strength changes, and hides with obscured stats or
the card's death dissolve.

`tests/swarm_power_display_test.tscn` covers one/two/three/ten copies, different
species, current attack changes, hidden stats, local fighter/spectator snapshot
reconciliation, death/refill and Chick growth. Its rendered run captures the
actual match table and closeups in `docs/validation/swarm-power-display/`.

## Validation

`tests/card_combat_indicators_test.tscn` checks actual damage and survival calls,
mid-animation scale/opacity, immediate hover updates, untouched passive seals,
duplicate snapshots, new replicas, theft/redraw, status reapplication during
exit, fresh-battle resets, death during consumption, and the production poison
hit and turn-start paths. The rendered run saves before/during/after images.

```powershell
./tests/run_match_feature_tests.ps1 -Godot 'C:/path/to/godot.exe' -TestScene 'res://tests/card_combat_indicators_test.tscn' -SuccessMarker 'CARD_COMBAT_INDICATORS_TESTS: PASS' -ImportAssets
```

On 2026-11-17 the rendered focused suite passed 52 checks. The existing
card-effect unit, combat-effect audit, online bodyguard impact, and event-card
suites passed another 509 headless checks. Network coverage exercises local
snapshots and fighter/spectator packet handling; live Steam multiplayer and
exported builds were not tested. Results and inspected images:
`docs/validation/card-combat-indicators/`.
