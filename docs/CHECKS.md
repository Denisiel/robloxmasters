# Checks
Run python tools/checks.py: format, lint, type analysis, unit tests. Missing tools cause failure, never success.
Versions are pinned in rokit.toml. Install from official repositories listed there. Current machine lacks these tools in PATH. Existing custom test runner uses Lune; do not introduce TestEZ just for duplication.
Studio checks: tests/PLAYTEST.md. CI and Studio playtest remain to be completed; do not merge until required checks actually pass.

2026-12-08: Lune 0.11.1 из официального GitHub-релиза: 114 passed, 0 failed. StyLua 2.6.0 --check: FAIL (исходное форматирование). Проверка 105 хешей импорта и пересечений путей: PASS. Lint/type/Studio/гонка push: не проверены. Инструменты загружены в рабочий каталог первоначальной сессии, не входят в Git.
