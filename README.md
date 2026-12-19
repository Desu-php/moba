# Anime Battlegrounds — Naruto MOBA для ПК

Актуальная игра находится в ветке `main`. [Открыть полную карту для Studio](releases/Naruto-Legend.rbxlx) · [Играть в плейтест 1×1](https://www.roblox.com/games/104539598284440). Для одиночной проверки на 30-м уровне запустите `Play-Heroes.cmd`, `Play-Kakashi.cmd` или `Play-Nagato.cmd` и нажмите F5 в Studio.

Карта от 5 ноября: [расширенное поле войны шиноби](docs/MAP-SCENERY.md) — 820 × 620, извилистые линии, лесные переходы, лагерь Альянса, кратеры и область корней Древа. Между соседними вышками 75–117 studs; крипы идут по изгибам своей линии.

## Управление на ПК

Камера следует за героем сверху под углом. Для обеих команд путь от своей базы к вражеской по центральной линии идёт по диагонали вправо-вверх. Герой держится чуть выше середины экрана, чтобы нижняя панель оставляла место для боя. Курсор всегда свободен.

| Действие | Клавиши и мышь |
| --- | --- |
| Бег | **WASD** относительно экрана. **W + D** ведёт вдоль центральной линии в сторону соперника. |
| Прицеливание | Наведи курсор на бойца или точку поля. Можно бежать в одну сторону и атаковать в другую. |
| Обычная атака | **ЛКМ** для удара, удержание для повторных ударов. Враг под курсором получает приоритет в пределах досягаемости. |
| Выбор героя в толпе | **Shift + ЛКМ** ограничивает обычную атаку героями. Нажатие колеса мыши закрепляет или снимает цель. |
| Способности | **1–7** в зависимости от героя. Для группы техник нажми цифру и выбери технику кнопкой или клавишей на карточке. Повторная цифра закрывает группу. Бег и применение техники оставляют её открытой. |
| Подтверждение цели | **ЛКМ** по полю применяет выбранную технику или метательный предмет. **ПКМ** отменяет прицеливание. Клик по панели не вызывает удара. |
| Масштаб | Колесо мыши. У Неджи колесо переключает режим обзора, а **Ctrl + колесо** меняет масштаб. |
| Дальний обзор | Удерживай **Alt** и направляй мышь по полю. Отпусти **Alt**, чтобы вернуть камеру к герою. |
| Интерфейс | **B** открывает лавку, **I** показывает характеристики. |

В лобби до 10 участников. Хозяин выбирает полную карту с тремя линиями и лесом или упрощённую с одной линией. В обоих режимах сервер проверяет цель, препятствия, дальность и время следующего удара. Подробнее в [описании боя](docs/COMBAT.md).

Ракурс подобран по [трейлеру Twin Atlas](https://www.youtube.com/watch?v=5myx-liGyqM) для [League of Legends: Wreck the Nexus](https://www.roblox.com/games/70803400418867/League-of-Legends-Wreck-the-Nexus). Параметры для нашей карты задаёт [CameraConfig](src/shared/Config/CameraConfig.luau).

Предыдущие этапы разработки описаны в материалах про [группы техник](docs/ABILITY-FAMILIES.md), [режимы](docs/NARUTO-MODE-PARITY.md), [пробуждение союзника](docs/ALLY-SLEEP-WAKE.md) и [призывы](docs/SUMMON-AI-AND-PAW-SWEEP.md).

## Источник и ограничения

[Контракт карты](docs/source/naruto-progression-and-branches-contract.txt) и [актуальный backlog](docs/NARUTO-KIT-BACKLOG.md) различают source-факты и адаптации. Naruto Legend задаёт техники; Dota — структуру MOBA/HUD, Smite — третье лицо. Это не полное соответствие Naruto Legend.

1WC unit=1/16stud, XP/экономика, M1/AGI cadence, retained-stat формы, inherited HP/mana/armor и native status edges — отмеченные Roblox/MVP policies. Эффекты оригинальные процедурные; Warcraft/Valve ассеты и JASS не импортированы. Wind Palm удалена. HU/HV graph статически известен, runtime закрыт; A057 inherited cost остаётся неизвестной, ANso native edges требуют отдельного решения. Sharing/three-head и прочие закрытые варианты не рекламируются как работающие.

Четыре лесных лагеря: aggro14stud, leash30, возврат с лечением, respawn45с при активном матче, награда35Gold/50nearby allied XP. Это настройки MVP, не Naruto Legend parity. Вертикальный лес отложен. Выбор героев, рейтинги, DataStore, полноценный matchmaking и монетизация пока отсутствуют. Полноценной миникарты и beast-model art нет. R15-позы/ауры — адаптация; короткий Studio-прогон не доказывает длительную стабильность или итоговое художественное качество.

## Запуск и проверки

Rojo7.7.1, Luau0.744, luau-lsp1.70.1. Из корня checkout:

```powershell
rojo serve default.project.json
```

Подключите Rojo к собственной QA-сцене, сохраняя пользовательскую сцену. Альтернатива — открыть собранный build/anime-battlegrounds.rbxlx. Для локального матча используйте Server & Clients,2 клиента. У каждой команды девять башен: по три на линию, с усилением к базе. Разрушьте все девять, затем открывшийся трон; после результата следующий раунд не начинается. Характеристики и проверки: [три уровня башен](docs/TOWER-TIERS.md).

```powershell
./scripts/check.ps1 -Mode Fast -LuauDirectory '<Luau directory>' -LuauLspDirectory '<luau-lsp directory>' -RojoPath '<rojo.exe>'
./scripts/check.ps1 -Mode Targeted -LuauDirectory '<Luau directory>' -LuauLspDirectory '<luau-lsp directory>' -RojoPath '<rojo.exe>'
./scripts/check.ps1 -Mode Full -LuauDirectory '<Luau directory>' -LuauLspDirectory '<luau-lsp directory>' -RojoPath '<rojo.exe>'
```

[TESTING-FAST](docs/TESTING-FAST.md) объясняет focused suites, fingerprints и свежий PASS/REUSED. Итоговый [MCP QA02.11](docs/MCP-QA-2026-11-02.md) содержит реальные runtime/input/visual результаты и ограничения: final code gate40.31с,195Luau файлов/22сборки. Это evidence своей ревизии/области, не автоматический PASS будущих изменений. [TESTING.md](TESTING.md) остаётся историческим отчётом27.10.

## Устройство проекта

Domain хранит правила рангов, ресурсов, статусов и кастов; services связывают их с Roblox. Сервер проверяет участника, цель, ресурсы, жизнь/epoch и текущий Character. Cleanup не переносит каст на respawn; формы сохраняют рост/предметы, оплаченные cooldowns не сбрасываются reconnect. Публикация коммита в Git не означает публикацию Roblox experience.

Подробности: [обучение](docs/LEARNING-STATS.md), [Sage/meditation](docs/SAGE-MEDITATION.md), [KCM](docs/NarutoKcmGameplay.md), [HY/HZ](docs/NARUTO-RANGED-RUNTIME.md), [лес](docs/JUNGLE.md), [single-match](docs/ROUNDS.md), [M1](docs/BASIC-ATTACK.md), [навигация клонов](docs/CLONE-NAVIGATION.md).
