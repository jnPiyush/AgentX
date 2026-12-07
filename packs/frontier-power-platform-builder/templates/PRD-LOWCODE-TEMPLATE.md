---
inputs:
  epic_title:
    description: 'Title of the low-code solution'
    required: true
    default: ''
  publisher_prefix:
    description: 'Customization prefix (3-8 lowercase chars, e.g. agx)'
    required: true
    default: 'agx'
  author:
    description: 'PRD author'
    required: false
    default: 'Product Manager Agent'
  date:
    description: 'Creation date'
    required: false
    default: '${current_date}'
---

# PRD-LOWCODE: ${epic_title}

**Status**: Draft | Review | Approved
**Author**: ${author}
**Date**: ${date}
**Publisher Prefix**: ${publisher_prefix}

> Use when the Architect chose Power Platform over pro-code. The Power Platform Builder
> turns this PRD into an unpacked solution tree. Every schema name starts with `<prefix>_`.

## 1. Problem Statement

{business problem, maker, end user}

## 2. Target Users

| Role | Permissions Needed | License |
|------|--------------------|---------|
| (e.g. Triager) | Read all, Update Status/Priority | Power Apps per-user |

## 3. Goals & Success Metrics

- {measurable target, e.g. >=80% of new issues notified within 5 minutes}

## 4. Tables (Dataverse)

### Table: ${publisher_prefix}_<noun>

- **Display Name** / **Plural Display Name**:
- **Ownership**: UserOwned | OrganizationOwned
- **Audit Enabled**: yes | no
- **Primary Name Attribute**: `_name` (text, MaxLength 200)

| Column Schema | Display | Type | Required | Notes |
|---------------|---------|------|----------|-------|
| `_<col>` | | choice / text / int / lookup / datetime / money | yes/no | choice values, lookup target, MaxLength |

### Relationships

| From -> To | Cardinality | Cascade on Delete |
|------------|-------------|-------------------|
| `_issue` -> `systemuser` (AssignedTo) | N:1 | RemoveLink |

## 5. Flows (Power Automate)

### Flow: ${publisher_prefix}_<VerbObject>

- **Trigger**: manual | dataverse-row-added | dataverse-row-modified | recurrence | http
- **Trigger Source**: (e.g. `_issue` row added)
- **Connectors Used**: (e.g. shared_commondataserviceforapps, shared_office365)
- **Steps**: {numbered high-level steps}
- **Error Handling**: scope + runAfter failure handler? yes | no
- **Environment Variables Used**: (e.g. `_NotificationFromAddress`)

## 6. Choices (Global Option Sets)

| Choice Schema | Values |
|---------------|--------|
| `_priority` | Low (10001), Medium (10002), High (10003) |

## 7. Security Roles

| Role | Tables | Privileges |
|------|--------|------------|
| (e.g. Issue Reporter) | `_issue` | Create (user), Read (user), Append (user) |

MVP MAY use out-of-box roles; list custom roles only if needed.

## 8. Environment Variables

| Name | Type | Default Value | Purpose |
|------|------|---------------|---------|
| `_NotificationFromAddress` | string | (none) | Sender for email notifications |

## 9. Connection References

| Logical Name | Connector | Purpose |
|--------------|-----------|---------|
| `_sharedoffice365` | shared_office365 | Outlook email |

## 10. DLP and Licensing

- **Target Environment Type**: production | sandbox | trial
- **DLP Policy**: {connectors and business / non-business classification}
- **License Requirements**: {per-user / per-app / pay-as-you-go; premium connectors}

## 11. Out of Scope

- {e.g. canvas app, Copilot Studio agent, custom plug-ins}

## 12. Open Questions

- {anything blocking the builder}
