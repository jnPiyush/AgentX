# No AI Slop Evaluation

<!--
Source: https://github.com/petergyang/no-ai-slop
Source commit: d30eddb9e04562234f2070b5ee63ca4649d9a05e (MIT).
Copyright (c) 2026 Peter Yang. See LICENSE.txt.
-->

After an edit, mark each item pass or fail, revise every failure, then return the
result. Detect mode uses only the last section.

## Meaning And Voice
1. No new claim, example, statistic, quotation, source, opinion or certainty.
2. The writer's vocabulary, cadence, bluntness, humor, uncertainty and polish level survive.
3. Strong sentences that needed no fix are unchanged; cuts match actual repetition,
   confusion or named slop.
4. Personal setup and spoken edge stay when they add context or character.

## Clarity And Specificity
1. The point arrives without throat clearing; facts, mechanisms, dates, numbers and
   consequences are kept.
2. No sentence passes the portability test (could move unchanged to an unrelated
   person, company, product or topic).
3. Direct verbs, active voice and human subjects where they help; tangled sentences
   fixed without forcing one shape.

## Pattern Check
1. None left: accidental binary contrast, negative listing, faux-insight or rhetorical
   setup, throat-clearing opener, formulaic colon reveal, superficial `-ing` analysis,
   importance puffery, interpretive metadiscourse, fake-strong verbs.
2. Unsupported attribution names a source or is flagged.
3. No synonym cycling, stacked dramatic fragments or robotic rhythm.
4. Fake-profound kicker deleted, not rewritten as another metaphor; the ending is a
   concrete point, takeaway or next action, not a recap.
5. Formatting follows content: no emoji headings, decorative bold, needless lists or
   headings over tiny sections; dashes sparse.
6. Flagged inflated words and delaying phrases stay only for a context-specific reason.

## Final Read
1. The writer would recognize the draft as their own and it reads naturally aloud.
2. Output: the complete edited draft plus a short `What changed` list.

## Detect Mode
1. Each finding names a pattern, quotes exact evidence and gives a short corrective direction.
2. The report does not rewrite or score the draft.
3. The report does not claim or estimate whether AI wrote the text.
