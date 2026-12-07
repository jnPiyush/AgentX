# Role Pipelines

Each role runs its phases in order; a phase gate passes before the next starts.
The agent file in `.github/agents/` is authoritative; this is the cross-role
summary the Orchestration FDE uses. The pre-commit hook validates PRD, ADR and UX
structure; `frontier validate <issue> <role>` runs the stage gate for PRD, UX,
ADR/Spec, review and certification (advisory by default; see
`evaluation/rubrics/stage-gates.md`).

Loop applicability follows AGENT-PROTOCOL.md section 1 (create/update/delete/
rename of PRD, TechSpec, code or unit tests, whatever the role). Reviews inspect
scoped work evidence and never start a nested loop or inherit unrelated loop
state. Delegates leave loop lifecycle calls to the parent owner.

| Role | Phases (in order) | Key delivery gate |
|------|-------------------|-------------------|
| Frontier (Hub) | Classify -> Route -> Execute specialist phases -> Validate handoffs | All specialist phase gates pass |
| Product Manager | Research -> Classify intent -> Council (prd-scope) -> PRD -> Backlog -> Self-review | PRD complete; backlog linked; council run or skip rationale; `requirements` gate |
| UX Designer | Read PRD -> Design research -> UX spec -> HTML/CSS prototypes -> Self-review | WCAG 2.1 AA prototypes in `docs/ux/prototypes/`; `ux` gate |
| Architect | Research -> ADR (3+ options) -> Council (adr-options) -> Tech spec -> AI alignment (if `needs:ai`) -> PM fit check -> Self-review | Decision matches council or records override; no code in spec; `architecture` gate |
| Engineer | Research -> Brainstorm -> Plan -> Design -> Design alignment (conditional) -> Implement -> Scrub -> Non-test verification -> Review -> Complete loop -> Ask about tests | Loop complete when applicable; code-quality >= 80; suites only after consent |
| Reviewer | Read context -> Verify scoped evidence -> Functional review -> Code review -> Non-test verification -> Council (code-review) -> Write review -> Decision | No suite execution; decision and deferred test scope explicit; `review` gate |
| Auto-Fix Reviewer | Read context -> Verify scoped evidence -> Review -> Apply safe fixes -> Non-test verification -> Document -> Decision | Covered fixes enter the owning loop first; runtime-dependent fixes stay suggest-only |
| DevOps Engineer | Read context -> Design pipeline -> Implement workflows -> Validate -> Self-review | Pipelines lint and run; deployment docs updated |
| Data Scientist | Research -> Council (ai-design) -> Pipeline design -> Eval plan -> Implementation -> Drift monitoring -> Self-review | Eval baseline and model card exist |
| Tester | Explicit standalone/post-loop request -> Read context -> Write tests -> Execute approved suite -> Report defects -> Certification | In loop/review delegation: readiness only; certification needs the full pyramid, approved execution, sign-off and its gate |
| Fabric Engineer | Read context -> Discover sources -> Design data product -> Implement -> Validate data quality -> Document | Parameterized, idempotent artifacts; quality, lineage and recovery gates |
| Power Platform Builder | Read context -> Select components -> Scaffold -> Generate -> Validate package -> Document | Portable unmanaged source; package validates; no tenant-mutating command |
| Power BI Analyst | Read context -> Semantic model -> DAX -> Power Query -> Report layout -> Optimize -> Docs | Semantic model validated; DAX measures tested |
| Consulting Research | Understand request -> Research -> Council (research) -> Calibrate audience -> Deliverable | Key claims sourced and triangulated |
| Agile Coach | Mode selection -> Create/refine/decompose story -> Confirm -> Output | INVEST met; Given/When/Then criteria |

`frontier workflow <role>` prints the role's handoff chain, not these phases.
