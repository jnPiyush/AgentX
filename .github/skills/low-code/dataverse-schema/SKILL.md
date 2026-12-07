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
- Layout: `src/Entities/<prefix>_<tablename>/` with `Entity.xml`, `FormXml/`, `SavedQueries/`; folder name equals the table `Name`.
- Entity.xml shape: `<Entity>` > `<Name LocalizedName="Issue" OriginalName="Issue">agx_issue</Name>` + `<EntityInfo><entity Name="agx_issue">` with `LocalizedNames`, `LocalizedCollectionNames`, `Descriptions`, `<attributes>` (one `<attribute PhysicalName=...>` per column), then child elements `EntitySetName` (OData plural), `IsActivity` `0`, `OwnershipTypeMask` (`UserOwned` or `OrganizationOwned`), `IsAuditEnabled` `1`, `IsCustomizable` `1`. Table metadata are child elements, never XML attributes on `<entity>`.
- Exactly one `<attribute PrimaryName="1">`: `nvarchar`, MaxLength 100-300, named `<prefix>_name`; cannot be removed later.
- Column `Type`: `nvarchar` (MaxLength default 100), `ntext` (MaxLength up to 1,048,576), `int` (MinValue/MaxValue), `decimal` (Precision), `money` (never float), `datetime` (DateTimeBehavior UserLocal/DateOnly/TimeZoneIndependent), `bit` (True/False labels), `picklist`, `multiselectpicklist` (global option set only), `lookup` (implies 1:N), `owner` (auto-added on UserOwned), `file` (up to 128 MB), `image`. Pick the narrowest; types are painful to migrate.
- Option `Value`: 5-digit integer starting with the publisher `CustomizationOptionValuePrefix`, plus a `LocalizedLabel`.
- Relationships: `src/Other/Relationships.xml` lists `<EntityRelationship Name="..." />`; the definition lives in `src/Other/Relationships/<ReferencedEntity>.xml` (`EntityRelationshipType` OneToMany, `ReferencingEntityName`, `ReferencedEntityName`, `ReferencingAttributeName`, `CascadeAssign|Delete|Archive|Reparent|Share|Unshare`). Default `CascadeDelete` `RemoveLink`, others `NoCascade`; `Cascade` only for true ownership. Every `lookup` column needs one.
- `src/Other/Solution.xml`: `<RootComponent type="1" schemaName="agx_issue" behavior="0" />` per table; `behavior="0"` includes every column, so add no `type="2"` entries (pac reports them as not defined).

## Workflow
1. Map each entity to a table; choose ownership, primary name and audit.
2. Write columns with the narrowest type and prefixed schema names.
3. Add relationship index and definition files for every lookup, and any global OptionSets file.
4. Append the type 1 RootComponent; run `pac solution pack` locally and fix every error and "not defined" warning.

## Checklist
- `EntitySetName`, ownership and exactly one primary name present.
- Every schema name prefixed; one type 1 RootComponent per table; a relationship per lookup.
- No `Delete=Cascade` on reference relationships.

## Pitfalls
- Text instead of `picklist` for fixed lists: no validation, analytics break.
- Local picklist that should be global: cannot be reused, values drift.

## Troubleshooting
- `pac solution pack` fails with "Cannot find child element Name of element Entity": use the `<Name>` element shape above.
- OData or Power Automate cannot query the table: `EntitySetName` is missing.
- Deleting a lookup target wipes unrelated rows: change `Delete=Cascade` to `RemoveLink`.
- Column cannot be exported back into the solution: its schema name lacks the prefix.
