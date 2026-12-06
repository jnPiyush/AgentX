# Frontier Power Platform FDE Pack

Generates **unpacked Microsoft Power Platform solution source** from a PRD-LOWCODE; the
maker packs and imports it with `pac`. Covers Tier-1 (data + flows), Tier-2 (canvas and
model-driven apps, desktop/RPA flows, Power Pages, PCF, Dataverse plugins, security
roles, environment variables) and Tier-3 (Copilot Studio agents).

| Asset | Location | Covers |
|-------|----------|--------|
| Core agent | `.github/agents/power-platform-builder.agent.md` | Emits and validates solution source |
| Compatibility entry | `agents/low-code-builder.agent.md` | Redirects the former Low-Code Builder name |
| Skill (T1) | `.github/skills/low-code/solution-anatomy/SKILL.md` | Solution.xml, publisher, prefix, RootComponents |
| Skill (T1) | `.github/skills/low-code/dataverse-schema/SKILL.md` | Entity.xml, columns, choices, relationships |
| Skill (T1) | `.github/skills/low-code/power-automate-flow-json/SKILL.md` | Workflows/<prefix>_<FlowName>-<GUID>.json + .data.xml |
| Skill (T1) | `.github/skills/low-code/pac-cli/SKILL.md` | pac solution pack/unpack/check, import |
| Skill (T2) | `.github/skills/low-code/canvas-app-yaml/SKILL.md` | Canvas `.fx.yaml`, Power Fx |
| Skill (T2) | `.github/skills/low-code/model-driven-app/SKILL.md` | AppModule, SiteMap, FormXml, SavedQuery |
| Skill (T2) | `.github/skills/low-code/power-pages/SKILL.md` | Site source, Liquid, table permissions |
| Skill (T2) | `.github/skills/low-code/pcf-controls/SKILL.md` | PCF manifest + index.ts |
| Skill (T2) | `.github/skills/low-code/power-automate-desktop/SKILL.md` | Desktop/RPA flows |
| Skill (T2) | `.github/skills/low-code/dataverse-plugins/SKILL.md` | C# plugins + SdkMessageProcessingStep |
| Skill (T2) | `.github/skills/low-code/security-roles/SKILL.md` | Roles, privilege depth, field security |
| Skill (T2) | `.github/skills/low-code/environment-variables/SKILL.md` | Environment variables + connection references |
| Skill (T3) | `.github/skills/low-code/copilot-studio-agents/SKILL.md` | Topics, knowledge, actions, channels |
| Template | `templates/PRD-LOWCODE-TEMPLATE.md` | PRD with Tables/Flows/Roles/DLP sections |
| Template | `templates/SOLUTION-MANIFEST-TEMPLATE.md` | Solution.xml skeleton |
| Example | `examples/lowcode-issue-tracker/` | Pack + import in about 10 minutes |

## How to Use

Decide platform fit first with the `low-code-vs-pro-code` skill
(`.github/agents/architect.agent.md`, Platform Approach section of
`.github/templates/ARCH-REVIEW-TEMPLATE.md`).

1. Draft a PRD-LOWCODE in `docs/artifacts/prd/` from the template.
2. Point the Frontier Power Platform FDE at it; it writes `solutions/<solution-name>/`.
3. Install pac if needed: `dotnet tool install --global Microsoft.PowerApps.CLI.Tool`
4. Pack and import:

   ```
   cd solutions/<solution-name>
   pac auth create --environment https://<your-env>.crm.dynamics.com --name <env-name>
   pac solution pack --zipfile build/solution.zip --folder ./src --packagetype Unmanaged
   pac solution import --path build/solution.zip --async --publish-changes --activate-plugins
   ```

5. On first import, bind each connection reference to a real connection in the maker portal.

Copilot Studio and PCF source schemas and the `pac copilot` / `pac pcf` commands change
quickly; verify against a live export before packing.

Not covered: ALM pipelines, AI Builder models, Power Fx component libraries, managed-solution
release governance.
