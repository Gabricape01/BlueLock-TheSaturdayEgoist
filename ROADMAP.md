# Development roadmap

The game is a private offline Android gift for Grise. Finish the football vertical slice before integrating the campaign.

| Version | Scope | Acceptance criteria |
|---|---|---|
| 5.1 | Godot training prototype | Existing local Android export; baseline preserved |
| 5.1.1 | Development infrastructure | Asset checks, all football regressions, scene smoke test, Android and Windows debug artifacts |
| 5.2 | Camera and aiming | Readable elevated third-person Hero view, free orbit/zoom, responsive touch and mouse controls |
| 5.3 | Stabilization and regression coverage | 350 new parameterized checks; validate CI before further gesture and match work |
| 5.3 follow-up | Gesture trajectories | Clear pass/shot previews, consistent power and curve, cancel/retry |
| 5.4 | Off-ball AI | Intelligent runs and positioning; defenders contest plausible interceptions |
| 5.4.1 | Tactical polish | Stable pursuit roles, unique cover, separation and bounded playability search across 48 configurations; device review still required |
| 5.5 | Gesture-first physics | Single visible arc, physically consistent endpoint aiming, power and spin; recheck all scenario configurations |
| 5.5.1 | Reception polish | Continuous contact, visual first touch, smooth turning, regression and playability checks |
| 5.5.2 | Unified gesture | Raw drawn line; automatic distance-based kick and fitted curvature; no kick selectors |
| 5.5.3 | Advanced gameplay | Direct reception strikes, goalkeeper catches and live parries, compact aiming guide, endpoint-aware curve fit; CI and visual review pending |
| 5.5.4 | Control and spin | Fast friendly receptions, stronger fitted arcs, regression and device review |
| 5.6 | Character overhaul | Seven weighted procedural character rigs, distinct silhouettes and toon shading; CI and visual review pending |
| 5.6.1 | Character art | Character-specific eyes, facial silhouettes, hairstyles and keeper visor; close-up inspection |
| 5.7 | Arena base (parallel art track) | Indoor stadium, turf, nets, modular architecture and actual gameplay renders |
| 5.7.1 | Arena polish | Metallic panels, turf lighting, dynamic signs, cosmetic net ripple and 2x MSAA; device review pending |
| 5.8 | Cinematic camera | Optional contextual pass/shot/curve/goal framing, locked gesture projection |
| 5.8.1 | Replay | Recorded last kick, independent slow-motion playback, three angles, auto goal sequence and restore; CI pending |
| 5.9 | Scenario editor | Tactical drag editor, local library, custom objectives and live playtest; automated checks and visual review pending |
| 5.8 | Presentation | Arena, lighting, HUD, audio and effects tuned for mobile |
| 5.9 | Defensive play | Goalkeeper and defensive decision scenarios |
| 6.0 | Football vertical slice | Complete enjoyable match tested on an actual Android phone |
| 6.1 | Scenario editor | Repeatable scenario creation and validation |
| 6.2–7.0 | Campaign | Selection arcs, clubs, Flow, story and personalized gift ending |

The order is a working plan, not a promise of feature completion. Reassess after device testing.
