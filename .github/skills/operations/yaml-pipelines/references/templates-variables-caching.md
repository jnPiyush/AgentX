# Templates, Variables, Caching and Security Reference

Load when configuring templates, variables, caching, or security. See [SKILL.md](../SKILL.md) for concepts.

## Azure Pipelines

```yaml
parameters:
- name: environment
  type: string
  default: 'dev'
  values: [dev, staging, prod]
- name: environments            # object parameter, iterated at compile time
  type: object
  default:
  - { name: development, url: 'https://dev.example.com' }
  - { name: production, url: 'https://example.com' }

variables:
- group: 'production-secrets'   # variable group, may be linked to Key Vault
- name: buildConfiguration
  value: 'Release'
- name: timestamp               # runtime expression
  value: $[format('{0:yyyyMMddHHmmss}', pipeline.startTime)]
- name: npm_config_cache
  value: $(Pipeline.Workspace)/.npm

stages:
- stage: Build
  jobs:
  - job: Build
    steps:
    - task: Cache@2
      inputs:
        key: 'npm | "$(Agent.OS)" | package-lock.json'
        restoreKeys: |
          npm | "$(Agent.OS)"
        path: $(npm_config_cache)
    - script: npm ci
    - task: AzureKeyVault@2
      inputs:
        azureSubscription: 'Azure-Prod'
        KeyVaultName: 'my-keyvault'
        SecretsFilter: '*'
        RunAsPreJob: true
    - script: ./deploy.sh ${{ parameters.environment }}
      env:
        API_KEY: $(apiKey)       # secrets must be mapped into env explicitly; they are masked in logs

- stage: Deploy
  condition: and(succeeded(), eq(variables['Build.SourceBranch'], 'refs/heads/main'))
  jobs:
  - ${{ each env in parameters.environments }}:
    - deployment: Deploy_${{ env.name }}
      environment: ${{ env.name }}
      strategy:
        runOnce:
          deploy:
            steps:
            - script: echo "Deploying to ${{ env.url }}"
```

- Conditional insertion: `- ${{ if eq(parameters.runTests, true) }}:` followed by indented steps. Reference a template with `- template: templates/build.yml` plus `parameters:`.
- Syntax: `$(var)` macro (runtime), `${{ }}` template expression (compile time), `$[ ]` runtime expression.
- Other conditions: `or(failed(), canceled())` for notify stages; `startsWith(variables['Build.SourceBranch'], 'refs/tags/')` for releases.
- NuGet cache: `key: 'nuget | "$(Agent.OS)" | **/packages.lock.json'`, `path: $(UserProfile)/.nuget/packages`.
- SonarCloud: `SonarCloudPrepare@1` (`SonarCloud`, `organization`, `scannerMode: 'CLI'`) -> build -> `SonarCloudAnalyze@1` -> `SonarCloudPublish@1` (`pollingTimeoutSec: '300'`).

## GitLab CI

```yaml
include:
  - template: Security/SAST.gitlab-ci.yml
  - template: Security/Dependency-Scanning.gitlab-ci.yml
  - template: Security/Secret-Detection.gitlab-ci.yml

variables:
  BUILD_PATH: "$CI_PROJECT_DIR/build"
  SAST_EXCLUDED_PATHS: "spec, test, tests, tmp"

cache:
  key: ${CI_COMMIT_REF_SLUG}
  paths: [node_modules/, .npm/]

test:
  script: npm test
  cache:
    key: ${CI_COMMIT_REF_SLUG}
    paths: [node_modules/]
    policy: pull                 # download only
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
    - changes: [src/**/*, tests/**/*]

.deploy:
  script: ./deploy.sh $ENVIRONMENT

deploy:prod:
  extends: .deploy
  variables:
    ENVIRONMENT: "production"
    DATABASE_URL: $PROD_DATABASE_URL   # protected + masked variable (Settings -> CI/CD -> Variables)
  environment:
    name: production
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
      when: manual
    - if: '$CI_COMMIT_TAG =~ /^v\d+\.\d+\.\d+$/'
      when: on_success
    - when: never
```

Cross-project include: `- project: 'my-group/my-project'` with `file: '/templates/deploy.yml'`.
Protected variables are only exposed to jobs on protected branches or tags.
