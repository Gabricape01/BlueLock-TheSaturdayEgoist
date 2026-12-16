# V9.1 sprite library — initial verified assets

Six sets of ten transparent sprite poses: Grise, Isagi, Rin, Ego, Barou, Bachira. Kaiser and Noel Noa are explicitly pending; no promotional thumbnail substitutes. Each pose has a common 400×480 cell, bottom-center anchor, and its own named AtlasTexture region. The sprites have no scenery or dialog boxes. Original artwork was cropped to a comparable dialogue framing; some figures have different apparent head sizes and may need stage-scale tuning on mobile.

Open Extra / Capitoli → Libreria sprite / Anteprima. The gallery switches characters, poses, fixed background and single/group composition. Only the gallery uses this first implementation; campaign chapters, text, football engine and touch controls are unchanged. The gallery never edits campaign state. Noa and Kaiser require additional high-quality transparent sheets before their dialogue scenes are implemented.

To add a character: place a transparent 5×2 WebP atlas in art/sprites/atlases, add ten pose keys and regions to story/sprite_manifest.json, and update the count and pending list in the tests/gallery. Use story/sprites.gd to compose background + independent actors. Keep dialogue text in story/chapter.json.
