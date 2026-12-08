# Окружение ivansava0910-lang (Antigravity/Claude), 2026-12-08

## Инструменты
git (MinGit 2.56.1), gh 2.106.1 (push-права подтверждены), Python 3.12.10, StyLua 2.6.0, Selene 0.32.0, Lune 0.11.1, luau-lsp 1.70.1, Rojo 7.7.1 (глобально, не закреплён в rokit.toml) и плагин Rojo для Studio.

## Проверки (tools/checks.py на импортированном коде, без правок)
- Lune: 114 passed, 0 failed.
- StyLua --check: FAIL, 46 файлов/блоков (исходное форматирование).
- Selene: 0 ошибок, 35 предупреждений.
- luau-lsp без sourcemap: 24 диагностики, в том числе «Unknown require» из-за отсутствия карты.
- luau-lsp с sourcemap от Rojo: «Unknown require» исчезли; остались реальные замечания: InputBindings.luau (динамический доступ к Enum.KeyCode/UserInputType, ключ Unknown), Main.client.luau (require), 3 неиспользуемые переменные в ClimbController.luau.

## Rojo (без Studio)
- `rojo build default.project.json` на копии: успешно; `rojo sourcemap`: успешно.
- Исходный place/bezdushnye.rbxl не изменялся; SHA-256 копии совпал с оригиналом (64E0B62F…C6965).
- Артефакты лежат вне репозитория и в Git не входят.

## Не проверено
- Синхронизация Rojo в Studio, playtest по docs/tests/PLAYTEST.md, 2 клиента и сервер.
- Miro: MCP-сервер добавлен в конфиг, OAuth не завершён.
- Версию Rojo нужно добавить в rokit.toml отдельным согласованным изменением.
