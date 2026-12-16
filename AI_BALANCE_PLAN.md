# V5.9.8 — Tactical AI and balance plan
Status: shared coordinator implemented in 5.9.8; first individual utility implementation in 5.9.8.1. CI verification and manual gameplay review remain separate. No artistic changes.

## Architecture
Deterministic utility-based tactical AI with a team coordinator and per-player role/state (press, cover, mark, support, run into space, receive, carry, pass, shoot). Keep fixed-step physics and real swept contacts. Decisions use observable ball state, reachable trajectories and player positions, never the gesture endpoint or future human input. Update decisions at fixed intervals; hysteresis avoids role thrashing.

## Iterations
1. Instrument attack/defense/4v4 with structured offline telemetry: legal/invalid gestures, time-to-contact, possession changes, shots on target, goals, recoveries, turnovers, pass completion, role switches, spacing, retries, Flow usage, runtime.
2. Team coordinator: one primary presser per team, unique marks with stable assignments, cover and width, prevent crowding, defensive transitions. Evaluate 3v3/4v4, no hardcoded roster count.
3. Decision utility for rivals in possession: rank viable passes, carries and shots by interception risk, space, angle, distance, receiver availability and player archetype. Use actual physics; no guaranteed goals, magical interceptions, endpoint snapping, or speed outside limits. Ensure human receives meaningful defensive choices. Allies support the user's decisions rather than automatically winning.
4. Distinct profiles: Isagi space/anticipation; Bachira width and runs; Rin balanced positioning and passing; Barou pressing and shooting; Nagi first touch/aerial reception; Grise user-controlled. Generic fourth slots until character choices are approved.
5. Difficulty via reaction delay, decision quality, planning horizon and coordination, not invisible boosts or artificial errors. Preserve fair limits and readable animations. Seeded variability if introduced, record RNG state for rewind.
6. Reproducible parameter sweeps: built-in 12 x 4 levels, 3v3 and 4v4, curated defensive/transition cases, Flow on/off and mirrored layouts. Compare completion and event rates by scenario, not just aggregate wins. Test deterministic replay and checkpoint integrity, no regression in existing suites.
7. Human playtest on Android: measure clear control, fairness, retries, challenge and perceived opponent intelligence. Choose difficulty thresholds only after baseline telemetry; document sample size and limitations.

## Acceptance
No omniscient decisions, no teleporting, unique role assignments, stable role changes, plausible contact/velocity, no automatic scoring for a turnover, no regression on 3v3 or training, repeatable inputs, explicit non-guarantee of playability for all custom scenarios, both exports. Record automated results separately from device and human playtest results. Keep 4v4 editor and checkpoint compatibility.

## 5.9.8.1 scope and remaining work
- Shared 3v3/4v4 player profiles evaluate lane clearance, space, depth, width, movement cost and teammate spacing. Local support refinement is limited to 0.56 m relative to the team destination; physics remains unchanged. Existing challenger biases are centralized, not boosted. Rival pass receiver ranking and post-turnover shot target selection use visible geometry. Scripted pass/carry/shot drills retain their action type; autonomous action-type selection and full defensive contact by teammates are not implemented yet.
- 15 dedicated assertions cover contrasting profiles, mirrored shot choices, deterministic/bounded support, no hidden gesture dependency, and rival shot integration for both rosters. CI also retains 46 team/roster assertions and all earlier suites. Physical device playtest, 2v2 integration, adaptation, profiling and difficulty tuning remain open.
- 5.9.8 initial CI run 48971687192 reached 46 passing roster checks but had a stale expected count of 26. Fixed in f8eb9d4; rerun 48971983565. 5.9.8.1 CI run 48972218879, pending at time of writing.

## 5.9.8.2 autonomy scope
- OpponentAI scores pass, carry and shot candidates from visible geometry, physical ground-kick range and individual biases. Decision committed before gesture; new decision after successful carry or physical reception, four per situation at most. Grise input remains route drawing; allies may intercept/block by swept contact. No tactical history, no autonomous pass/shot for the human's attacking team. Dribbling is straight/lateral carry selection, not a full skill/feint engine. Rival reception checks only designated receiver; defense still uses separate execution path. No final balance tuning or mobile playtest.
- 36 new assertions plus inherited suites. V5.9.8.1 validated CI 48972218879; V5.9.8.2 verification run 48973161460.

## 5.9.8.3 tactical adaptation
- Match-local sliding window of eight confirmed observed pass/lob lanes. Observation at actual travel >=2 m without prior contact/exit. Dominance requires >=3 observations, >=60% and a lead of two. One off-ball marked rival shifts target toward dominant lane by at most 1.2 m; no physical boosts. Existing challenger/keeper unaffected.
- Confirmed-turn memory survives JSON checkpoint, rewind/discard and replay do not add observations, no cross-match or training memory. No learned shot/dribble preference yet. Thresholds initial and subject to balancing.
- 41 dedicated assertions. V5.9.8.2 validated CI 48973161460; V5.9.8.3 run 48973682905.
