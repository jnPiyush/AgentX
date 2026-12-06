---
name: "Test Generation"
agent: "Frontier Engineer"
description: Test generation prompt for creating comprehensive test suites
inputs:
 issue_number:
 description: "Issue number for the test generation work"
 required: true
 default: ""
---

# Test Generation

Generate tests for Issue #{{issue_number}}. First read `.github/skills/development/testing/SKILL.md`.

- Test behavior, not implementation; Arrange-Act-Assert; independent tests.
- Names: `MethodName_Scenario_ExpectedResult`.
- Mix: unit 70%, integration 20%, e2e 10% (critical flows only); overall coverage 80%+ required.
- Per method: happy path, edge (empty, null, boundary), error (invalid input, dependency
  failure) and security (injection, unauthorized access) cases.

Output: `## Test Plan for <ClassName>` table (Method | Test Case | Expected | Priority),
then `## Generated Tests` with the code.
