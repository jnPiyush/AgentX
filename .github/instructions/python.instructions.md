---
description: 'Python specific coding instructions for production code.'
applyTo: '**/*.py, **/*.pyx'
---

# Python

- Type hints on every signature; `ruff` for lint and format; 88-column lines;
  Google-style docstrings; never bare `except:`.
- SQL through the ORM or `cursor.execute(sql, params)`, never f-strings or
  `.format()`. Secrets from `os.environ` or Key Vault. Compare secrets with
  `secrets.compare_digest()`.
- Log with context: `logger.error("msg", extra={"agent": ..., "issue": ...})`.
  Retry transient failures with `tenacity`.
- Tests: pytest (pytest-asyncio for async), AAA, names
  `test_function_name_scenario_expected`, no `assert True`. Coverage 80%+
  (`pytest --cov`); pyramid 70% unit, 20% integration, 10% e2e.
