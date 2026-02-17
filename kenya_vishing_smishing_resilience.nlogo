extensions [ nw ]

globals [
  day
  scenario
  base-attack-contact-rate
  response-delay-days
  awareness-campaign-intensity
  mfa-rollout-intensity
  social-verification-intensity

  total-compromised-ever
  daily-compromised
  compromise-rate
  attack-success-rate
  awareness-mean
  resilience-mean
  time-to-stabilization

  recent-compromise-window
  compromised-history
  awareness-history
  attack-success-history
]

breed [ victims victim ]
breed [ attackers attacker ]
undirected-link-breed [ social-links social-link ]

victims-own [
  age-group
  income-level
  location-type

  awareness-level
  trust-level
  fear-sensitivity
  urgency-susceptibility
  authority-bias
  social-proof-bias

  verification-tendency
  past-exposure-count
  learned-awareness
  compromised?
  resilience-score

  smartphone-user?
  mfa-enabled?
  receives-awareness-training?

  last-exposed-day
  last-near-miss-day
  report-propensity
]

attackers-own [
  attack-type
  impersonation-type
  attack-frequency
  sophistication-level
  urgency-intensity
  authority-intensity
  adaptation-rate
  success-rate-history

  reported-pressure
  pressure-release-day
  wave-phase
]

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; SETUP
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

to setup
  clear-all
  set-default-shape victims "person"
  set-default-shape attackers "bug"

  setup-parameters
  setup-victims 1200
  setup-attackers 24
  setup-network
  compute-all-resilience
  initialize-tracking

  reset-ticks
end

to setup-parameters
  set day 0

  ;; scenario options:
  ;; "no-intervention" "awareness-campaign" "mfa" "social-verification" "combined"
  if scenario = "" [ set scenario "no-intervention" ]

  set base-attack-contact-rate 0.018
  set response-delay-days 7

  set awareness-campaign-intensity 0
  set mfa-rollout-intensity 0
  set social-verification-intensity 0

  if scenario = "awareness-campaign" [
    set awareness-campaign-intensity 0.45
  ]

  if scenario = "mfa" [
    set mfa-rollout-intensity 0.50
  ]

  if scenario = "social-verification" [
    set social-verification-intensity 0.55
  ]

  if scenario = "combined" [
    set awareness-campaign-intensity 0.32
    set mfa-rollout-intensity 0.38
    set social-verification-intensity 0.40
  ]
end

to setup-victims [ n ]
  create-victims n [
    setxy random-xcor random-ycor

    ;; demographics (Kenya-relevant stylized proportions)
    set age-group weighted-one-of [["youth" 0.40] ["adult" 0.48] ["elderly" 0.12]]
    set income-level weighted-one-of [["low" 0.56] ["middle" 0.33] ["high" 0.11]]
    set location-type weighted-one-of [["urban" 0.62] ["peri-urban" 0.38]]

    ;; psychological initialization (non-uniform)
    set awareness-level bounded-random-beta 1.5 4.2
    set trust-level bounded-random-beta 3.0 2.3
    set fear-sensitivity bounded-random-beta 2.4 2.6
    set urgency-susceptibility bounded-random-beta 2.8 2.7
    set authority-bias bounded-random-beta 2.9 2.4
    set social-proof-bias bounded-random-beta 2.5 2.8

    ;; behavior: generally low verification baseline unless trained
    set verification-tendency bounded-random-beta 1.8 4.8
    set past-exposure-count 0
    set learned-awareness 0
    set compromised? false

    ;; tech adoption (majority smartphones, minority MFA)
    set smartphone-user? (random-float 1 < 0.74)
    set mfa-enabled? (random-float 1 < 0.28)
    set receives-awareness-training? (random-float 1 < 0.24)

    set report-propensity bounded-random-beta 2.0 4.0
    set last-exposed-day -999
    set last-near-miss-day -999

    ;; socioeconomic effects
    if income-level = "low" [
      set urgency-susceptibility clamp01 (urgency-susceptibility + random-float 0.18)
      set verification-tendency clamp01 (verification-tendency - (0.10 + random-float 0.10))
    ]

    if location-type = "urban" [
      set awareness-level clamp01 (awareness-level + random-float 0.08)
    ]

    if receives-awareness-training? [
      set awareness-level clamp01 (awareness-level + 0.12 + random-float 0.08)
      set verification-tendency clamp01 (verification-tendency + 0.15 + random-float 0.06)
    ]

    recolor-victim
  ]
end

to setup-attackers [ n ]
  create-attackers n [
    setxy random-xcor random-ycor
    set size 1.3
    set color red

    set attack-type weighted-one-of [["vishing" 0.42] ["smishing" 0.58]]
    set impersonation-type weighted-one-of [["bank" 0.31] ["telecom" 0.29] ["government" 0.14] ["mobile-money" 0.26]]

    set sophistication-level bounded-random-beta 2.5 2.5
    set urgency-intensity bounded-random-beta 2.8 2.3
    set authority-intensity bounded-random-beta 2.7 2.4
    set attack-frequency 0.15 + random-float 0.20
    set adaptation-rate 0.05 + random-float 0.08
    set success-rate-history []

    set reported-pressure 0
    set pressure-release-day 0
    set wave-phase random 90
  ]
end

to setup-network
  ;; scale-free topology for clustered vulnerability and hubs
  let victim-n count victims
  nw:generate-preferential-attachment victims social-links victim-n 2

  ask social-links [ set color gray + 2 set thickness 0.1 ]

  ;; spatially separate attackers from social graph for readability
  ask attackers [
    set xcor max-pxcor - 2 - random-float 4
    set ycor min-pycor + 2 + random-float (world-height - 4)
  ]
end

to initialize-tracking
  set total-compromised-ever 0
  set daily-compromised 0
  set compromise-rate 0
  set attack-success-rate 0
  set awareness-mean mean [awareness-level] of victims
  set resilience-mean mean [resilience-score] of victims
  set time-to-stabilization -1

  set recent-compromise-window []
  set compromised-history []
  set awareness-history []
  set attack-success-history []
end

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; MAIN LOOP
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

to go
  if ticks >= 365 [ stop ]

  set day ticks
  set daily-compromised 0

  apply-interventions
  run-attack-wave
  diffuse-awareness
  decay-learning
  update-attacker-adaptation
  compute-all-resilience
  update-metrics

  tick
end

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; ATTACK DYNAMICS
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

to run-attack-wave
  ask attackers [
    update-wave-state

    let exposures round (count victims * attack-frequency * wave-multiplier * base-attack-contact-rate)
    set exposures max (list 0 exposures)

    repeat exposures [
      let target pick-target self
      if target != nobody [
        conduct-attack self target
      ]
    ]
  ]
end

to update-wave-state
  let cycle-day (day + wave-phase) mod 90

  ;; 30-day spikes, 30-day medium, 30-day cooldown
  if cycle-day < 30 [
    set attack-frequency clamp01 (attack-frequency + 0.03)
    set urgency-intensity clamp01 (urgency-intensity + 0.02)
  ]

  if cycle-day >= 30 and cycle-day < 60 [
    set attack-frequency clamp01 (attack-frequency - 0.01)
  ]

  if cycle-day >= 60 [
    set attack-frequency clamp01 (attack-frequency - 0.02)
  ]

  ;; periodic strategy shift
  if cycle-day = 0 [
    set impersonation-type weighted-one-of [["bank" 0.24] ["telecom" 0.34] ["government" 0.18] ["mobile-money" 0.24]]
    set attack-type weighted-one-of [["vishing" 0.46] ["smishing" 0.54]]
  ]

  ;; reporting pressure fades with delay; never zeroes-out attacker
  if day > pressure-release-day [
    set reported-pressure max (list 0 (reported-pressure - 0.04))
  ]
end

to-report pick-target [ atk ]
  let candidate-pool victims

  ;; urban and low-income populations face higher exposure probability
  let weighted-pool (turtle-set
    n-of (max (list 1 (round (0.50 * count victims)))) victims with [location-type = "urban"]
    n-of (max (list 1 (round (0.30 * count victims)))) victims with [income-level = "low"]
    n-of (max (list 1 (round (0.20 * count victims)))) victims)

  if any? weighted-pool [ set candidate-pool weighted-pool ]

  report one-of candidate-pool
end

to conduct-attack [ atk v ]
  ask v [
    set past-exposure-count past-exposure-count + 1
    set last-exposed-day day

    let action decide-action atk

    if action = "comply" [
      let compromised-now apply-compromise atk
      if compromised-now [
        set compromised? true
        set daily-compromised daily-compromised + 1
      ]
    ]

    if action = "verify" [
      set learned-awareness clamp01 (learned-awareness + 0.03 + random-float 0.05)
      set verification-tendency clamp01 (verification-tendency + 0.01 + random-float 0.04)
      set last-near-miss-day day
    ]

    if action = "report" [
      report-attack atk
      set learned-awareness clamp01 (learned-awareness + 0.04)
      set last-near-miss-day day
    ]

    if action = "ignore" [
      set learned-awareness clamp01 (learned-awareness + random-float 0.015)
    ]

    recolor-victim
  ]
end

to-report decide-action [ atk ]
  let base-susceptibility (0.12
    + 0.24 * urgency-susceptibility
    + 0.18 * authority-bias
    + 0.16 * social-proof-bias
    + 0.14 * fear-sensitivity
    + 0.10 * trust-level)

  let attack-drive ([urgency-intensity] of atk * urgency-susceptibility) +
                   ([authority-intensity] of atk * authority-bias) +
                   ([sophistication-level] of atk * trust-level)

  let protective-drive ((awareness-level + learned-awareness) * verification-tendency)
  let noise random-normal 0 0.08

  let p-comply clamp01 (base-susceptibility + 0.40 * attack-drive - 0.52 * protective-drive + noise)

  ;; MFA dampens compromise probability, but does not eliminate risk
  if mfa-enabled? [
    set p-comply p-comply * 0.72
  ]

  ;; bounded rationality: even aware users can still fail, and vice versa
  let p-verify clamp01 ((verification-tendency + awareness-level) * 0.50 + random-normal 0 0.06)
  let p-report clamp01 (report-propensity * 0.35 + awareness-level * 0.25 + social-verification-intensity * 0.20 + random-normal 0 0.05)

  let roll random-float 1
  if roll < p-comply [ report "comply" ]

  let residual (1 - p-comply)
  if roll < p-comply + residual * p-verify [ report "verify" ]

  if roll < p-comply + residual * (p-verify + p-report) [ report "report" ]

  report "ignore"
end

to-report apply-compromise [ atk ]
  ;; attacker pressure and victim safeguards interplay, with non-zero floor
  let effective-defense (0.35 * awareness-level + 0.35 * verification-tendency + 0.20 * learned-awareness)
  if mfa-enabled? [ set effective-defense effective-defense + 0.18 ]

  let attacker-edge (([sophistication-level] of atk + [urgency-intensity] of atk + [authority-intensity] of atk) / 3)
  set attacker-edge attacker-edge * (1 - 0.25 * [reported-pressure] of atk)

  let p-success clamp01 (0.08 + 0.62 * attacker-edge - 0.55 * effective-defense + random-normal 0 0.05)

  report (random-float 1 < p-success)
end

to report-attack [ atk ]
  ask atk [
    set reported-pressure clamp01 (reported-pressure + 0.06)
    set pressure-release-day day + response-delay-days
  ]
end

to update-attacker-adaptation
  ask attackers [
    let todays-success ifelse-value (daily-compromised = 0) [0] [daily-compromised / (count victims)]
    set success-rate-history lput todays-success success-rate-history
    if length success-rate-history > 30 [
      set success-rate-history but-first success-rate-history
    ]

    let recent-success mean-safe success-rate-history 0

    ;; adaptive behavior with friction (no runaway perfection)
    if recent-success < 0.010 [
      set sophistication-level clamp01 (sophistication-level + adaptation-rate * 0.6)
      set urgency-intensity clamp01 (urgency-intensity + adaptation-rate * 0.5)
    ]

    if recent-success > 0.030 [
      set authority-intensity clamp01 (authority-intensity + adaptation-rate * 0.3)
      set attack-frequency clamp01 (attack-frequency + adaptation-rate * 0.2)
    ]

    if recent-success >= 0.010 and recent-success <= 0.030 [
      set sophistication-level clamp01 (sophistication-level + random-normal 0 0.01)
      set urgency-intensity clamp01 (urgency-intensity + random-normal 0 0.01)
      set authority-intensity clamp01 (authority-intensity + random-normal 0 0.01)
    ]
  ]
end

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; LEARNING, MEMORY, NETWORK SPILLOVER
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

to diffuse-awareness
  ask victims [
    ;; direct learning from exposure/near-miss
    let direct-gain 0
    if day - last-exposed-day <= 1 [
      set direct-gain direct-gain + 0.004 + 0.003 * (ifelse-value compromised? [0.5] [1.0])
    ]
    if day - last-near-miss-day <= 2 [
      set direct-gain direct-gain + 0.010
    ]

    ;; social diffusion from neighbors in hub-and-spoke topology
    let nbrs link-neighbors
    let social-gain 0
    if any? nbrs [
      let informed-neighbors nbrs with [awareness-level + learned-awareness > 0.55]
      set social-gain 0.015 * (count informed-neighbors / count nbrs)
      set social-gain social-gain * (0.6 + social-proof-bias)
    ]

    set learned-awareness clamp01 (learned-awareness + direct-gain + social-gain)
    set awareness-level clamp01 (awareness-level + 0.35 * direct-gain + 0.20 * social-gain)
  ]
end

to decay-learning
  ask victims [
    ;; forgetting/decay ensures no permanent immunity
    let base-decay 0.0028 + random-float 0.0016

    if receives-awareness-training? [
      set base-decay base-decay * 0.78
    ]

    set learned-awareness clamp01 (learned-awareness - base-decay)
    set awareness-level clamp01 (awareness-level - base-decay * 0.55)

    ;; compromise status can recover behaviorally over time
    if compromised? and random-float 1 < 0.12 [
      set compromised? false
    ]

    recolor-victim
  ]
end

to apply-interventions
  if awareness-campaign-intensity > 0 [
    ask n-of (round (count victims * (0.018 + 0.012 * awareness-campaign-intensity))) victims [
      set receives-awareness-training? true
      set awareness-level clamp01 (awareness-level + 0.01 + random-float 0.02)
      set verification-tendency clamp01 (verification-tendency + 0.008 + random-float 0.015)
    ]
  ]

  if mfa-rollout-intensity > 0 [
    ask victims with [not mfa-enabled? and smartphone-user?] [
      if random-float 1 < (0.002 + 0.003 * mfa-rollout-intensity) [
        set mfa-enabled? true
      ]
    ]
  ]

  if social-verification-intensity > 0 [
    ask victims [
      set report-propensity clamp01 (report-propensity + random-float 0.004 * social-verification-intensity)
      set verification-tendency clamp01 (verification-tendency + random-float 0.003 * social-verification-intensity)
    ]
  ]
end

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; METRICS + VALIDATION HELPERS
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

to compute-all-resilience
  ask victims [
    let secure-tech (ifelse-value mfa-enabled? [0.28] [0]) + (ifelse-value smartphone-user? [0.05] [0.08])
    let behavior-factor 0.36 * verification-tendency + 0.25 * (awareness-level + learned-awareness)
    let risk-factor 0.22 * urgency-susceptibility + 0.19 * authority-bias + 0.16 * trust-level

    set resilience-score clamp01 (0.35 + secure-tech + behavior-factor - risk-factor)
  ]
end

to update-metrics
  set total-compromised-ever total-compromised-ever + daily-compromised
  set compromise-rate (total-compromised-ever / count victims)

  set awareness-mean mean [awareness-level + learned-awareness] of victims
  set resilience-mean mean [resilience-score] of victims

  let active-attacks sum [attack-frequency * wave-multiplier] of attackers
  ifelse active-attacks > 0
    [ set attack-success-rate daily-compromised / (active-attacks * count victims * base-attack-contact-rate + 1e-9) ]
    [ set attack-success-rate 0 ]

  set compromised-history lput daily-compromised compromised-history
  set awareness-history lput awareness-mean awareness-history
  set attack-success-history lput attack-success-rate attack-success-history

  if length compromised-history > 45 [
    set compromised-history but-first compromised-history
  ]

  ;; heuristic stabilization detector
  if time-to-stabilization = -1 and length compromised-history >= 40 [
    let recent mean sublist compromised-history (length compromised-history - 20) (length compromised-history)
    let prior mean sublist compromised-history (length compromised-history - 40) (length compromised-history - 20)
    if abs (recent - prior) < 0.4 [
      set time-to-stabilization ticks
    ]
  ]
end

to-report vulnerability-cluster-index
  ;; mean vulnerability of top-degree nodes to show hub clustering
  let ranked sort-by [[a b] -> count [link-neighbors] of a > count [link-neighbors] of b] victims
  let top-hubs sublist ranked 0 (max (list 1 (round (0.10 * length ranked))))
  report mean [1 - resilience-score] of turtle-set top-hubs
end

;; simple Monte Carlo helper for BehaviorSpace/manual batch
;; returns [mean annual-compromise mean-attack-success]
to-report run-monte-carlo [ runs ]
  let annual-rates []
  let success-rates []

  repeat runs [
    setup
    repeat 365 [ go ]

    set annual-rates lput compromise-rate annual-rates
    set success-rates lput (mean-safe attack-success-history 0) success-rates
  ]

  report (list mean-safe annual-rates 0 mean-safe success-rates 0)
end

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; UTILITIES
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

to recolor-victim
  if compromised? [ set color red + 1 stop ]

  let v 1 - resilience-score
  if v > 0.66 [ set color orange + 2 stop ]
  if v > 0.40 [ set color yellow + 1 stop ]
  set color green + 2
end

to-report wave-multiplier
  let cycle-day day mod 90
  if cycle-day < 30 [ report 1.40 ]
  if cycle-day < 60 [ report 0.95 ]
  report 0.55
end

to-report weighted-one-of [ value-weight-pairs ]
  let total-weight 0
  foreach value-weight-pairs [pair ->
    set total-weight total-weight + last pair
  ]

  let draw random-float total-weight
  let running 0

  foreach value-weight-pairs [pair ->
    set running running + last pair
    if draw <= running [ report first pair ]
  ]

  report first first value-weight-pairs
end

to-report bounded-random-beta [ a b ]
  ;; beta-like approximation from gamma sampling
  let x random-gamma a 1
  let y random-gamma b 1
  if (x + y) = 0 [ report 0.5 ]
  report clamp01 (x / (x + y))
end

to-report clamp01 [ x ]
  report min (list 1 (max (list 0 x)))
end

to-report mean-safe [ xs fallback ]
  ifelse empty? xs [ report fallback ] [ report mean xs ]
end

@#$#@#$#@
NetLogo 6.4.0
@#$#@#$#@
