---
name: "DevOps Pipeline"
agent: "Frontier DevOps"
description: Generate CI/CD pipeline and deployment automation
inputs:
 issue_number:
 description: "Issue number for the deployment or pipeline work"
 required: true
 default: ""
---

# DevOps Pipeline

Build CI/CD for Issue #{{issue_number}}. First read `.github/skills/operations/yaml-pipelines/SKILL.md`.

1. Establish what is built and deployed, environments, approvals and secrets needed.
2. Stages Build -> Test -> Package -> Deploy. Default environments: Development (auto on
   push), Staging (auto on main), Production (manual, approval required).
3. GitHub Actions workflow: triggers (push, PR, manual, schedule), env vars, build, test,
   deploy, notifications.
4. Secrets only in GitHub Secrets, per environment (e.g. `secrets.STAGING_DEPLOY_TOKEN`,
   `secrets.PROD_DEPLOY_TOKEN`); document names, never values. Least privilege,
   vulnerability scanning, automated dependency updates.
5. Pick a deployment strategy (rolling, blue-green, canary, feature flags) and a rollback plan.
6. Runbook at `docs/deployment/DEPLOY-{{issue_number}}.md`: manual deploy, rollback,
   troubleshooting, contacts.

Done when the workflow, documented secrets, environments, runbook, tested rollback and
monitoring all exist.
