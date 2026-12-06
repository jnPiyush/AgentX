---
name: "dataverse-schema"
description: 'Author Dataverse table schema (Entity.xml, Relationships.xml, option sets) for unpacked solutions; use when adding or reviewing tables, columns, choices or relationships before pac solution pack.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["dataverse", "power-platform"]
---

# Dataverse Schema (Entity.xml)

## When to Use
- A PRD or spec lists business entities that map to Dataverse tables.
- Adding a table, column, choice or relationship, or reviewing Entity.xml before packing.

## Why This Is a Skill
Pins the required Entity.xml blocks, XML column types, primary-name, option-value and cascade rules, and the RootComponent entries without which columns vanish on import.

## Prerequisites
- `pac` CLI for local `pac solution pack` validation. No tenant access.

## Decision Guide
- Choices used by one table: local picklist inline. Shared: global option set in `src/OptionSets/<prefix>_<name>.xml`.
- 1:N (or N:1): lookup column on the N side plus a Relationships.xml entry. N:N: `ManyToMany` entry in Relationships.xml (intersect table).
- Solution.xml structure and prefixes: [solution-anatomy](../solution-anatomy/SKILL.md).

## Core Rules
- Layout: `src/Entities/<prefix>_<tablename>/` with `Entity.xml`, `FormXml/`, `SavedQueries/`, `Views/`; folder name equals the table `Name` (lowercase, prefixed).
- Entity.xml requires `<Entity Name="agx_issue">`, `<EntityInfo>` (display name, plural display name, description), `<attributes>` (one `<attribute>` per column), `<EntitySetName>` (OData plural), `<IsActivity>` (`0` normal, `1` activity), `<OwnershipTypeMask>` (`1` UserOwned, `8` OrganizationOwned). Recommended: `<IsAuditEnabled>` `1`.
- Exactly one `<attribute PrimaryName="1">`: `nvarchar`, MaxLength 100-300, named `<prefix>_name`; cannot be removed later.
- Column `Type`: `nvarchar` (MaxLength default 100), `ntext` (MaxLength up to 1,048,576), `int` (MinValue/MaxValue), `decimal` (Precision), `money` (never float), `datetime` (DateTimeBehavior UserLocal/DateOnly/TimeZoneIndependent), `bit` (True/False labels), `picklist`, `multiselectpicklist` (global option set only), `lookup` (implies 1:N), `owner` (auto-added on UserOwned), `file` (up to 128 MB), `image`. Pick the narrowest; types are painful to migrate.
- Option `Value`: 5-digit integer starting with the publisher `CustomizationOptionValuePrefix`, plus a `LocalizedLabel`.
- Relationships.xml entry: `Name`, `ReferencingEntityName`, `ReferencedEntityName`, `Cascade` block. Default `Delete=RemoveLink`, others `NoCascade`; `Delete=Cascade` only for true ownership.
- `src/Other/Solution.xml`: `<RootComponent type="1" schemaName="agx_issue" behavior="0" />` per table plus a `type="2"` RootComponent per column.

## Workflow
1. Map each entity to a table; choose ownership, primary name and audit.
2. Write columns with the narrowest type and prefixed schema names.
3. Add Relationships.xml entries and any global OptionSets file.
4. Append type 1 and type 2 RootComponents; run `pac solution pack` locally.

## Checklist
- `EntitySetName`, ownership and exactly one primary name present.
- Every schema name prefixed; RootComponents for every table and column.
- No `Delete=Cascade` on reference relationships.

## Pitfalls
- Text instead of `picklist` for fixed lists: no validation, analytics break.
- Local picklist that should be global: cannot be reused, values drift.

## Troubleshooting
- Table imports but columns are missing: add the `type="2"` RootComponents.
- OData or Power Automate cannot query the table: `EntitySetName` is missing.
- Deleting a lookup target wipes unrelated rows: change `Delete=Cascade` to `RemoveLink`.
- Column cannot be exported back into the solution: its schema name lacks the prefix.
