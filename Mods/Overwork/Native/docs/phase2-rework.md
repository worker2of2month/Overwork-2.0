# Phase 2 rework: 2.0 as a tutorial, 2.5 as the real fight

Plan of record, 2026-12-08, after the author's answers and a critic's review.
Driven by player feedback: phase 2 is too long, the attacks look alike, and
there is little tension. The author is away; the work is reviewed by a critic
subagent after each stage instead of a playtest.

## Decisions

- **2.0 is a tutorial of 6 defenses**, one idea each, normal damage, simpler
  attacks (tier 1, Hard tier 2), 12-15 s each, each closing on a dense phrase.
  Chara only explains SOULs. Order and fixed targets: roots (king; basics,
  roots + echo merged), ring (flower; orange), hedge (king; purple), switchback
  (flower; cyan), iris (king; blue), volley (flower; green then yellow).
- **2.5 is the fight: 12 duets**, 15-20 s of real time each (2.5's attack
  clock runs at tempo 0.85, so give durations in real seconds). Order and fixed
  targets: afterimage (king), vents (flower), hedge (king), switchback
  (flower), scythes (king), fuse (flower), bloom (king), iris (flower), volley
  (king), weave (flower), ring (king), concord (flower; the old finale cut to
  a duet).
- **SOULs: two per duet, three only in the last two duets (ring, concord) and
  in the medley.** The box is empty at every switch and the first hazard comes
  at least 1.0 s after it. Never chain green and purple.
- **Every duet ramps up inside itself**: calm opening, a 0.6-0.8 s empty pause,
  then a 3-4 s climax where both partners strike inside one warning and the
  SOUL is the answer. Escalation across the phase comes mostly from the
  attacks; scene effects stay subtle.
- **Duets need different shapes**, not the same template with new props (the
  critic's main point): today every 2.5 duet is "leader opens, SOUL, 3-4
  alternating beats 1 s apart under gold lanes". Mix: a closing system, a long
  set piece, a true simultaneous combo, one partner owning the box for 4-5 s.
  Give each duet its own signature moment and telegraph.
- **New material**: the arena moves (slides, shrinks, reshapes); king + Flowey
  combos (one sets up the other); new Flowey moves (vines, petals, rings of
  seeds); new king magic (fire rings, waves, columns). Reused from phase 1:
  coloured swings, fire along furrows, the bell (toll ring) and walls with gaps
  (vise / bellows).
- **Medley (~50 s), the last defense**, the king and Flowey together, then the
  existing scene (we strike Flowey, he dies, Asgore breaks everything). Parts:
  relay of four SOULs (~4 s each) early, shield storm (green), and the blue
  platformer last, leading into the strike at Flowey. Through-line: Flowey's
  root floor goes down at the start and stays (deadly floor for blue, stems
  for green, rails for purple); the king's trident is pinned at the start and
  recalled to end it. Built like Waves/ASGORE_phase1_final.lua (one clock,
  parts as factories). No mechanic appears for the first time in the medley:
  ceiling platforms are taught in the 2.5 blue duet (scythes).
- **A checkpoint right before the medley**: a death there retries the medley.
- **Damage**: 2.5 hurts as much as 2.0 (root 16, trident 18, recovery 0.48).
- **Targeting**: each duet has a fixed target, FIGHT goes straight to the
  meter; a missed strike repeats the same duet.
- **Hard**: the same 19 defenses, harsher (denser duets, Hard-only layers, the
  blue duet at full pace); not longer.
- **Blue platformer**: in the 2.5 blue duet (scythes) and in the medley.
- **Green**: the yellow trident circles visibly (~0.25 s) with a trail, holds,
  then lunges; unblocked it stabs into the heart and fades; blocked it recoils.
- **Art**: existing sprites and recolours; at the end, a list for the author
  of sprites to draw.
- **Dialogue**: re-keyed by the dialogue session to 18 turns (1-6 tutorial,
  7-18 fight); hit 19 goes to the final defense.

## Rules every attack must follow

- Cyan means stand still, orange keep moving; never tint attacks cyan or
  orange. Dash-through walls are pale "ghost" white.
- Coloured swings only over a red heart (no SOUL) that can stand still: an
  orange heart cannot stop and a blue one falls.
- New hazards carry danger "root" (Flowey) or "fire" / "trident" (the king),
  so the phase-two spells (chain, rime, breach) still work on them.
- The box is 276 x 144 in many places (cyan dash limits, purple rails -54..54,
  fire-wall and dash-wall spans, the green box save/restore). The orange slide
  follows the live box (SoulSlide.edges); DuetKit refuses to move the box while
  the heart is cyan, purple or green, and guards a.soul / a.blueTrident.
- SOULs carry the difficulty, not raw speed; patterns must be learnable.
- English text is understated, "they" for the player, "-" not an em dash.

## Structure

| Part | Defenses | Hits |
|---|---|---|
| 2.0 tutorial | 6 | 1-6 |
| midpoint (SOULs join, checkpoint) | - | after 6 |
| 2.5 duets | 12 | 7-18 |
| medley (checkpoint before it) | 1 | 19 |

## Stages

1. Structure, auto target, tiers, damage, the 2.0 tutorial, tests, routes.
2. a) A toolkit of new moves for 2.5 (arena motion, king magic, Flowey moves,
   phase-1 reuse), each verified headless and dodgeable by the route bot.
   b) The 12 duets of 2.5, in batches, each re-recorded by the bot.
3. The medley with the platformer, and the checkpoint before it.
4. Hard pass, tuning, the art list, the full suite.

A critic subagent reviews each stage against these decisions; the suite stays
green after every stage.

## Round 3 (author's playtest, same day)

- 2.5 has **16 duets + the medley** (23 defenses in phase 2): afterimage,
  vents, hedge, switchback, scythes, fuse, bloom, thicket (new), iris, volley,
  canopy (new, second blue platformer), weave, pyre (new, the king's fire set
  piece), ring, tempest (new, three SOULs), concord. Checkpoint before the
  medley after hit 22.
- Each 2.5 defense lasts **22-26 s** of real time (they felt too short to
  really fight); the medley about 55-60 s with a longer climb.
- More blue platformer: scythes is a platformer for the whole duet, canopy,
  a longer climb in the medley, platforms in the tutorial's blue lesson.
- Readability: dash-through ghost walls and translucent previews must read
  clearly; warning signs for attacks that enter from outside or cover a
  large area.
- HATE page 2 ("root magic"): five spells that always work - chain (first two
  hits absorbed, nearby projectiles cleared), rime (wave ~15% slower, fire
  doesn't ignite), breach (wider openings, roots half damage), sap (heals
  while unhurt), mend (+24 HP, cooldown). Anchor, extinguish and scorch go.
- Checkpoints in 2.5: after its eighth duet (thicket, hit 14) and after the
  last duet (hit 22), so a death in the medley retries the medley.
- Final critic (round 3): the phase is about 13 min with no deaths (attack
  time 531 s); the author chose 16 duets of 22-26 s, so the count stays and
  the mid-2.5 checkpoint limits replays. Open for the author: cut back to 12
  if it plays too long.
