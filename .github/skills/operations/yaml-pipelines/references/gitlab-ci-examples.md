# GitLab CI/CD Examples

Load when implementing GitLab CI/CD pipelines. See [SKILL.md](../SKILL.md) for platform comparison.

## Build, test and deploy (canonical)

```yaml
# .gitlab-ci.yml
image: node:24

stages: [build, test, deploy]

cache:
  key:
    files: [package-lock.json]
  paths: [node_modules/]

default:
  before_script:
    - npm ci

build:
  stage: build
  script: npm run build
  artifacts:
    paths: [dist/]
    expire_in: 1 week

test:unit:
  stage: test
  script: npm run test:unit
  coverage: '/Coverage: \d+\.\d+%/'
  artifacts:
    reports:
      coverage_report:
        coverage_format: cobertura
        path: coverage/cobertura-coverage.xml

deploy:production:
  stage: deploy
  script: npm run deploy:production
  environment:
    name: production
    url: https://example.com
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
      when: manual
```

Jobs in the same stage run in parallel (e.g. `test:unit`, `test:integration`, `test:e2e`).

## Docker build with the project registry

```yaml
build:image:
  image: docker:latest
  services: [docker:dind]
  variables:
    DOCKER_TLS_CERTDIR: "/certs"
    IMAGE_TAG: $CI_REGISTRY_IMAGE:$CI_COMMIT_SHORT_SHA
  script:
    - echo "$CI_REGISTRY_PASSWORD" | docker login -u "$CI_REGISTRY_USER" --password-stdin "$CI_REGISTRY"
    - docker build -t "$IMAGE_TAG" .
    - docker push "$IMAGE_TAG"
```

Includes, `extends:`, rules and cache policy: see [templates-variables-caching.md](templates-variables-caching.md).
