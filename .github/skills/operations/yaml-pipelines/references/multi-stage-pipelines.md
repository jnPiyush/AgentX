# Multi-Stage Pipeline Examples

Load when implementing multi-stage deployment pipelines. See [SKILL.md](../SKILL.md) for concepts.

## Azure: promotion with approvals

Approvals are set on each environment (Pipelines -> Environments -> Approvals and checks), not in
YAML. Chain one deployment stage per environment with `dependsOn` (Build -> dev -> qa -> prod).

```yaml
- stage: DeployProd
  dependsOn: DeployQA
  jobs:
  - deployment: DeployProd
    environment: production     # approval check runs before this job starts
    strategy:
      runOnce:
        deploy:
          steps:
          - script: echo "deploy prod"
```

## GitLab: one stage per environment

```yaml
stages: [build, test, deploy:dev, deploy:staging, deploy:prod]

deploy:dev:
  stage: deploy:dev
  script: npm run deploy:dev
  environment: { name: development }
  rules:
    - if: '$CI_COMMIT_BRANCH == "develop"'

deploy:production:
  stage: deploy:prod
  script: npm run deploy:production
  environment: { name: production }
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
      when: manual
```

Staging follows the same shape on `main` without `when: manual`.
