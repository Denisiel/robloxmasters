# Handoff

FIELD-BAG · Denisiel reviews feature/fieldbag-Denisiel over feature/simpleui-Denisiel. Use Tab → Pack layout. Verify full transitions when expeditions return.

HAVEN-UI · Denisiel reviews feature/simpleui-Denisiel over feature/haven-Denisiel. [Desktop controls](Haven.md). Check first-time understanding with new players.

HAVEN-01 · Denisiel reviews [Highland Haven](Haven.md) on feature/haven-Denisiel. This hub-only build supersedes the older run and portal notes below. Remaining QA covers multi-client trading and isolated cloud saves.

INTRO-01 · Denisiel проверяет [первый вход](Intro.md) поверх #8. Следующий этап ждёт оценки меню.

EXP-P2-P4 · Denisiel проверяет feature/runrules-Denisiel поверх inventory, затем feature/expedition-Denisiel. [Сценарии и ограничения](Expedition.md). Следующая проверка требует нескольких клиентов Studio. Данные тестовые, в пределах одного сервера.

HUD-HUB · Ревью Denisiel в #6. Только в хабе доступны H для перехода к хранилищу и V для запуска. Tab открывает упрощённый рюкзак.

INV-3D · Denisiel проверяет #5 и #6. Уточнение IN-06 по запросу владельца — обмен заполненного быстрого слота с предметом в руке. См. docs/Inventory.md.

INV-P2 · Denisiel проверяет правила и реализацию поверх P1. [Управление и проверки](Inventory.md). Сборка тестовая, сессия хранится в памяти. Следующая интеграция — маршрут вылазки, портал и успешный возврат.

HUD-STYLE-P1 · Denisiel проверяет оформление в #4. Ориентир для следующих экранов описан в docs/P1.md.

## HUD-P1 · 14.12.2026

В P1 убраны тестовые предметы, аптечки и карточка состояния. Внизу слева остаются только активные перезарядки. Ревью у Denisiel в #3 и #4.

## PROTO-P1 · 14.12.2026

Ревью у Denisiel. Порядок зависимостей — P0, затем настройки из #3 и реализация P1 вместе.
См. [управление, замеры, ограничения](P1.md). До согласования общих изменений ветки не сливать.
Следующий этап по GDD-19 — цикл вылазки P2.

## CLIMB-P0 · 14.12.2026

Denisiel ведёт ревью. [Замеры и стенд](P0.md). QA-01/02 проверены через обработчики в Studio.
Остались ручной ввод, проверка границы 15 студов в игре и отдельное согласование серверной модели.
Далее по GDD-19 идёт P1. Настройки и контракты в P0 не менялись.

## История импорта
Imported game files unchanged. Infrastructure bootstrap is incomplete: install verified tool releases, run format/lint/type/unit checks, test concurrent rejected pushes, configure CI, validate Rojo on a Place copy, connect Miro and second developer.
No actual Miro requirements snapshot or Studio playtest available. Do not claim production readiness. Do not start gameplay work.

Проверено: 114 unit-тестов проходят, хеши импорта совпадают. Форматирование исходников не проходит; сохранено без косметической переработки.
