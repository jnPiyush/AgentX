---
name: "yaml-pipelines"
description: 'Build YAML CI/CD pipelines for Azure Pipelines and GitLab CI; use when creating multi-stage pipelines, pipeline templates, caching, approvals, or pipeline secrets and variables.'
metadata:
 author: "Frontier"
 version: "2.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
compatibility:
 platforms: ["azure-devops", "gitlab"]
---

# YAML Pipelines

## When to Use
- Creating or changing `azure-pipelines.yml` or `.gitlab-ci.yml`.
- Designing multi-stage, matrix, canary or environment-promotion pipelines.
- Adding templates, variable groups, caching, approvals or secret handling.

## Why This Is a Skill
Maps equivalent constructs across Azure Pipelines and GitLab CI and links full,
copyable YAML for each pattern in references. GitHub Actions is out of scope.

## Prerequisites
Azure DevOps or GitLab project access with permission to edit pipelines and variables.

## Decision Guide
- Code on GitHub -> GitHub Actions (not this skill).
- Azure DevOps repos/boards or Azure-heavy -> Azure Pipelines.
- GitLab SCM and issues -> GitLab CI.
- Hybrid or multi-platform agents -> Azure Pipelines.

## Core Rules
- Azure vs GitLab: `trigger:`/`pr:` vs `rules:`; `template:` + `parameters:` vs `include:` + `extends:`; `Cache@2` vs `cache:` (`key`, `paths`, `policy`); `condition:` vs `rules: if/changes/exists`.
- Approvals: Azure `deployment` job + `environment:` checks; GitLab `when: manual` with `environment:`.
- Artifacts: Azure `publish` + `download: current`; GitLab `artifacts:` + `needs:`/`dependencies:`.
- Secrets: Azure variable groups linked to Key Vault (`AzureKeyVault@2`); GitLab protected + masked CI/CD variables.
- Cache keys include the lockfile hash; set artifact retention (`expire_in` in GitLab).
- Production deploys only from `main` or release branches; never echo secrets.

## Workflow
1. Pick the platform with the Decision Guide.
2. Separate build, test, scan and deploy stages with explicit dependencies.
3. Extract shared steps into templates or includes.
4. Add caching, matrix and parallel jobs for independent work.
5. Gate production with approvals and branch conditions; wire secrets from the store.
6. Validate in the platform editor/linter before merging.

## Checklist
- [ ] SAST, dependency, secret and (if used) container scans run in CI.
- [ ] Test results and coverage published; failures fail the build.
- [ ] Least-privilege service connections scoped per project.
- [ ] Rollback path tested in a lower environment.

## Pitfalls
- Single monolithic job; copy-pasted YAML across repos.
- Removing test or scan stages to deploy faster.

## Troubleshooting
- YAML validation error -> use the pipeline editor validation; check indentation.
- Secret missing at runtime -> confirm the variable group is linked and scoped to that stage/job, or the GitLab variable is protected on a protected branch.

## References
- [references/azure-pipelines-examples.md](references/azure-pipelines-examples.md)
- [references/gitlab-ci-examples.md](references/gitlab-ci-examples.md)
- [references/pipeline-design-patterns.md](references/pipeline-design-patterns.md)
- [references/multi-stage-pipelines.md](references/multi-stage-pipelines.md)
- [references/templates-variables-caching.md](references/templates-variables-caching.md)
