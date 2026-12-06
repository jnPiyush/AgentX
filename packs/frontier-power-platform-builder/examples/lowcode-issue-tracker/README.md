# Example: Frontier Issue Tracker (Low-Code)

Minimal Power Platform solution source from the Power Platform Builder. The table and flow are
complete; the flow's connection references are not yet declared in the solution (see below).

| Component | Schema Name | Notes |
|-----------|-------------|-------|
| Table | `agx_issue` | Issue tracking table |
| Column (primary) | `agx_name` | Title |
| Column | `agx_description` | Multiline text |
| Column | `agx_status` | Choice: Open / In Progress / Closed |
| Column | `agx_priority` | Choice: Low / Medium / High |
| Column | `agx_assignedto` | Lookup -> systemuser |
| Column | `agx_duedate` | DateOnly |
| Flow | `agx_NotifyOnIssueCreated` | Outlook email when an `agx_issue` row is created |
| Connection references | `agx_sharedoffice365`, `agx_sharedcommondataserviceforapps` | Used by the flow; not yet declared in `Customizations.xml` |

## Prerequisites

- A Power Platform environment with Dataverse (trial works) that your Microsoft 365 account can access.
- `pac` CLI:

  ```
  dotnet tool install --global Microsoft.PowerApps.CLI.Tool
  pac --version
  ```

## Import

From `examples/lowcode-issue-tracker/`:

```
pac auth create --environment https://<your-env>.crm.dynamics.com --name agx-dev
pac solution pack --zipfile build/solution.zip --folder ./src --packagetype Unmanaged
pac solution import --path build/solution.zip --async --publish-changes --activate-plugins
```

Before the first import, declare both connection references: create them in a dev environment,
export and unpack the solution, and copy their `Customizations.xml` entries and RootComponent
lines (their type code is environment-specific; it is never 80). After import, open **Solutions**
-> **Frontier Issue Tracker** -> **Connection references**, bind them to Outlook and Dataverse
connections, then **Publish all customizations**.

Verify: add an `agx_issue` row; within a minute the flow run history shows a send and
the inbox receives the notification.

Round-trip check without importing (exit code 0 = structurally valid):

```
pac solution pack --zipfile build/solution.zip --folder ./src --packagetype Unmanaged --allowDelete true
```

## File Map

```
examples/lowcode-issue-tracker/
  README.md
  src/
    Other/
      Solution.xml
      Customizations.xml
      Relationships.xml
    Entities/
      agx_issue/
        Entity.xml
    Workflows/
      agx_NotifyOnIssueCreated-9c7c2f1a-2e58-4c2c-8a2f-3f6c1a2b3c4d.json
    connectionreferences.json
```

Skills: `.github/skills/low-code/solution-anatomy/SKILL.md`,
`.github/skills/low-code/dataverse-schema/SKILL.md`,
`.github/skills/low-code/power-automate-flow-json/SKILL.md`,
`.github/skills/low-code/pac-cli/SKILL.md`.
