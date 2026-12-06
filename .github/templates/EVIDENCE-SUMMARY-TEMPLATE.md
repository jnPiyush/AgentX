<!-- Inputs: {slice_name}, {author}, {date} -->

# Evidence Summary: ${slice_name}

**Checkpoint**: Work | Review
**Status**: Draft | Current | Superseded
**Author**: ${author}
**Date**: ${date}

---

## Implementation Evidence

- Changed files and generated artifacts: {paths}
- Scope confirmation: {what changed vs what stayed untouched}

## Verification Evidence

- Tests and static checks run: {commands}

```mermaid
flowchart LR
  C1["Claim: {behavior}"] --> E1["{command or artifact}"] --> V1{"pass"}
  C2["Claim: {behavior}"] --> E2["{command or artifact}"] --> V2{"fail / partial / blocker"}
  C3["Claim: {behavior}"] -.->|no evidence| V3{"unverified"}
```

## Runtime Evidence

- Real-surface observation: {UI path, API response, log trace or command output}
- Durable proof: {stored output or linked artifact}
- Remaining runtime gap: {empty if complete}

## Evaluator Findings

- Active findings and requested next action: {link or summary}

## Review References

- Work contract, review artifact, durable findings: {paths}

## Notes

- {Anything needed for resumption, rollback or follow-up review}

## Appendix A: Evidence Diagrams (v8.4.43+)

Optional. Freshness: captured at {ISO 8601}, captured by {role}, valid until {expiry}, reproducer: {one command}.

## Appendix B: Rich Visual Diagrams (v8.4.43+)

```mermaid
pie title Evidence mix (replace counts)
  "Automated tests" : 1
  "Static checks" : 1
  "Runtime observation" : 1
```
