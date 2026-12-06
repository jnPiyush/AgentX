# Pipeline Design Patterns

Load when designing pipeline architecture. See [SKILL.md](../SKILL.md) for pattern selection.

| Pattern | Azure Pipelines | GitLab CI |
|---------|-----------------|-----------|
| Sequential | stages chained with `dependsOn` | `stages:` order |
| Parallel | multiple jobs in one stage | multiple jobs in one stage |
| Fan-out/fan-in | next stage `dependsOn` the parallel stage (waits for all jobs) | `needs:` lists every parallel job |
| Canary | deployment job `strategy: canary` (`increments: [10, 20]`) | manual canary job, then production job with `needs:` |

## Canary (GitLab)

```yaml
deploy:canary:
  stage: deploy
  script: kubectl apply -f k8s/canary/
  environment:
    name: production/canary
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
      when: manual

deploy:production:
  stage: deploy
  script: kubectl apply -f k8s/production/
  environment:
    name: production
  needs: ["deploy:canary"]
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
      when: manual
```
