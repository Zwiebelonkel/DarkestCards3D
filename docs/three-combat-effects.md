# Eternal Rage, Sauna Infusion and Insurance

All three effects are rollable through the existing acquisition and upgrade
paths. Eternal Rage and Sauna Infusion are Epic; Insurance is Rare. Their icons
use the supplied `eternalRage.png`, `sauna.png` and `insurance.png`. Names, rules
and value badges are translated in all five supported languages.

## Rules

- **Eternal Rage:** A confirmed damaging attack, counterattack or Cleave kill
  transfers its excess damage after the victim's armor and Bodyguard split.
  Two living direct neighbors split it evenly, with an odd point going left;
  a single living neighbor receives everything. Further kills transfer only
  their own remaining excess. Each recipient uses its own armor, shield,
  Bodyguard and survival effects. Survival saves and Execute continuations
  produce no false overkill. Completed kills still transfer their excess when
  the original attacker dies to the counter. Only cards present at contact
  are eligible; drawn replacements are excluded. Spill contributes actual HP
  damage to Lifesteal and confirmed kills to Chain Attack, without copying
  Poison, Stun, Curse or Thorns triggers onto those secondary hits.
- **Sauna Aufguss:** At the start of the owner's turn, each living source heals
  every living allied tabletop card, including itself, by half the remaining
  combat reserve rounded down. Event cards and already deployed cards do not
  count. Multiple sources add their healing. HP cannot exceed maximum HP;
  dead cards remain dead. Healing precedes periodic damage and does not cleanse
  Eternal Suffering.
- **Versicherung:** Each direct damaging contact adds one hit, including the
  lethal hit. Attack strikes, counters, Cleave, rage spill and Bodyguard damage
  count; fully blocked or zero-damage hits, poison ticks, suffering, reflected
  Thorns, Execute continuations and self-sacrifice do not. Actual death awards
  the current owner one base Soul Coin per hit, with existing coin bonuses.
  Survival saves do not pay early. Hit counts travel with stolen cards and
  network snapshots and reset for fresh battle instances. Currency saves are
  atomic and failed claims can be retried. No payout goes to an offline bot,
  a spectator or training. Online authoritative totals are separate for each
  fighter; repeated or stale snapshots cannot pay again.

## Verification

Run with isolated saves through `tests/run_match_feature_tests.ps1`:

| Scene | Marker | Checks |
| --- | --- | ---: |
| `new_combat_effects_test.tscn` | `NEW_COMBAT_EFFECTS_TESTS: PASS` | 97 |
| `combat_effect_audit_test.tscn` | `COMBAT_EFFECT_AUDIT_TESTS: PASS` | 333 |
| `card_effect_unit_test.tscn` | `CARD_EFFECT_UNIT_TESTS: PASS` | 106 |
| `shiny_balancing_test.tscn` | `SHINY_BALANCING_TESTS: PASS` | 52 |

The focused suite exercises actual guest snapshot reconciliation, death payouts,
duplicate and stale snapshots, and spectator exclusion without transport.
`new_combat_effects_network_test.tscn` additionally exercises real ENet peers,
overflow presentation, team healing and guest-wallet claims through production
RPCs. Its parent harness reports `EVENT_CARDS_NETWORK_TESTS: PASS` on success.
The current sandbox blocks even a minimal UDP loopback exchange, so this
transport suite cannot connect here and still needs a run where local UDP is
allowed. It fails explicitly rather than reporting skipped transport as a pass.
