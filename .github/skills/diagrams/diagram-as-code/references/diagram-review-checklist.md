# Diagram Review Checklist

Parent skill: [diagrams/diagram-as-code](../SKILL.md). Use for any diagram-bearing
artifact and for Diagram Specialist self-review.

## All diagrams
- [ ] Text source (`.mmd`, `.puml`, `.dsl`, `.dot`, `.drawio`), format per the SKILL.md Decision Guide, fallback reason in header
- [ ] Title, legend for non-default color/shape/line, header cites the parent PRD/ADR/SPEC issue
- [ ] Rendered in the target surface (tested); ASCII only; labels use the parent artifact's terms

## By type
- Swimlane/CFF: native-lane format; each activity in exactly one lane; ordered, named
  phase bands; explicit start/end; labeled handoffs; <= 7 lanes, <= 6 phases.
- C4: one level; responsibility per element; verb + protocol per relationship;
  externals distinct.
- Sequence: `autonumber`; every arrow has action and payload/error; alt/opt/loop for
  conditions; participants left-to-right in call order.
- State: `[*] -->` initial and `--> [*]` terminal; every transition labeled with its
  event; no orphan states.
- ER: cardinalities match the spec; PK/FK marked; domain nouns.
- Network: boundaries (VNet, subnet, region) as clusters; traffic direction; entry
  points top or left; firewalls/WAF/IAM visible.
- Visio (`needs:visio`): `.vsdx` beside the source; conversion path documented;
  round-trip opened in Visio.

## Verdict
- APPROVED: all applicable checks pass.
- REJECTED: a MUST rule from the parent skill is violated.
- CHANGES REQUESTED: a type-specific check fails.
