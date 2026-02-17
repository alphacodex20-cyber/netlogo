# Empirically Calibrated NetLogo ABM: Vishing/Smishing Resilience in Kenya

This repository contains a NetLogo model (`kenya_vishing_smishing_resilience.nlogo`) for simulating vishing and smishing fraud dynamics among Kenyan mobile users (2018–2024 context).

## Model scope

- **Time step:** 1 tick = 1 day.
- **Run length:** designed for at least 365 ticks.
- **Agents:**
  - `victims` (mobile users) with demographic, psychological, behavioral, and technology variables.
  - `attackers` with attack modality, impersonation strategy, adaptation, and wave behavior.
- **Network:** scale-free social graph generated via preferential attachment (hub structure + vulnerability clustering).

## Scenario selector

Set global `scenario` in the Interface before `setup`:

- `"no-intervention"`
- `"awareness-campaign"`
- `"mfa"`
- `"social-verification"`
- `"combined"`

The combined scenario intentionally applies smaller intensities than the sum of individual scenarios to reflect diminishing returns.

## Realism constraints implemented

- Non-uniform initialization (beta-like, weighted categorical draws).
- Socioeconomic calibration rules (income/location effects).
- Bounded-rational decision model with stochastic noise.
- Wave-based attacker cadence (spikes, cooldowns, strategy shifts).
- Learning, awareness diffusion, memory decay, and intervention friction.
- Reporting delay and partial suppression (never instant elimination).

## Core outputs available

The model maintains metrics for:

- total compromised users,
- compromise rate over time,
- attack success rate,
- awareness diffusion,
- resilience score,
- vulnerability cluster index (`vulnerability-cluster-index`),
- time-to-stabilization.

## Validation workflow suggestions

1. **Face validation:** compare compromise wave shapes and annual rates against Kenya fraud trend narratives.
2. **Calibration:** tune `base-attack-contact-rate`, victim vulnerability distributions, and `attack-frequency` to keep annual compromise in 5–20% for baseline.
3. **Sensitivity analysis:** vary selected parameters ±10–30% one-at-a-time and via Latin hypercube.
4. **Monte Carlo:** use `run-monte-carlo` reporter for repeated 365-day runs per scenario.
5. **Emergence checks:** inspect hub vulnerability and persistence of non-zero fraud after natural learning.

