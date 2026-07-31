# Language Profile, Python

> Keep this file if the project is written in Python, delete it if it is not.
> It extends the no-shortcuts-guardian and test-coverage-guardian expectations
> for a Python codebase, replacing the TypeScript rules in CLAUDE.md's Code
> Standards section.

## no-shortcuts-guardian — Python escape hatches (Group 2 equivalent)

- `# type: ignore` without `(PROJ-123) <reason> expires=YYYY-MM-DD` → FAIL.
- `# noqa` without a specific rule code + justification → FAIL.
- `# pylint: disable=...` / `# pyright: ignore` without justification → FAIL.
- `typing.Any` used as an escape hatch where a concrete type is feasible → FAIL.
- `eval(...)`, `exec(...)`, `__import__(<dynamic>)`, `pickle.loads(<untrusted>)` → CRITICAL (dynamic code / unsafe deserialization).
- Bare `except:` or `except Exception: pass` (swallowed error) → FAIL.

## test-coverage-guardian — Python tooling (Group 1/3 equivalent)

- Test files: `tests/**/test_*.py` or `**/*_test.py` (pytest).
- A new module/class/function requires a matching test that imports, invokes, and asserts.
- Coverage measured by `pytest-cov` (`--cov --cov-report=term-missing`), threshold ≥80% per module.
- Anti-patterns: tests with no assertions, `@pytest.mark.skip` without a tracked issue, tests that mock the system under test.

## Conventions

- Type hints on all public functions; checked with mypy/pyright at a strict setting.
- Formatting with ruff/black; lint with ruff at a strict ruleset.
