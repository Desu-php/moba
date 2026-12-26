# Переделка анимаций и эффектов способностей: план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** позы техник из Blender и новые эффекты из общего набора для всех неогненных способностей всех героев, кроме Забузы, с карточкой на каждую способность.

**Architecture:** позы задаются в Python, Blender 5.3 пишет кадры в JSON, Node упаковывает их в банки `PoseClipBank` по героям. Один модуль `CastMotion` выбирает клип по идентификатору техники; чего в его таблице нет (огонь, Забуза), идёт по старому пути. Эффекты собираются из клиентского набора `Fx/`.

**Tech Stack:** Blender 5.3, Node.js 24 (`node:test`, `zlib.zstdCompressSync`), Luau, Roblox Studio (MCP).

**Spec:** [дизайн](../specs/2026-12-26-ability-animations-design.md)

## Global Constraints

- **Ничего не коммитить и не пушить.** Изменения остаются в рабочей копии.
- Не трогать: способности Забузы, Катон, Аматэрасу, Энтон, чёрное пламя, гашение, «Аматэрасу-Чидори», Кирин. Не менять `EffectAtlas`, `Katon*`, `SasukeFlameFX`, `SasukeFireCastFX`, `ZabuzaWater`, `ZabuzaEffects`, `ZabuzaMotion`, `ZabuzaClips`.
- Не менять сервер, урон, тайминги, дальность, зоны поражения, перезарядки, камеру, обычные атаки, бег, стойку.
- 15 суставов R15, из переносов только высота Root; 30 кадров/с; переходы smoothstep.
- Эффекты только клиентские: пул объектов, отсев по камере, предел числа частей, один общий `RenderStepped`.
- Превью в Blender — нейтральные цветные блоки без костюмов и лиц.
- Заменённая поза или эффект удаляется, если ею никто больше не пользуется.
- Blender: `"/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"`.

## Review Focus

1. Огненная или забузовская техника после подключения `CastMotion` выглядит иначе: ветка `Tsuki` у Итачи с `ItachiFlame`, глазной жест с Аматэрасу.
2. Каст на бегу: клип не должен останавливать шаг ног и смещать Root.
3. Прерывание (оглушение, смерть, повторный каст в середине): поза и все части эффекта исчезают.
4. Игрок подключился или увидел героя в середине каста: клип и эффект начинаются с текущей доли, а не сначала.
5. Много одновременных кастов с клонами: предел частей соблюдён, граница зоны техники всё равно видна.

Пункты 2 и 4 закрывает задача 3, пункт 1 — задачи 3 и 6–13, пункты 3 и 5 — задача 4.

## Файлы

| Файл | Ответственность |
| --- | --- |
| `docs/animations/abilities.json` | Единый список способностей и статусов |
| `scripts/anim-cards.mjs` | Карточки и `docs/animations/README.md` из списка |
| `assets/anim/build.py`, `assets/anim/poses/<Герой>.py` | Манекен, позы, рендер, выгрузка кадров |
| `assets/anim/pack.mjs` | JSON кадров → банк Luau |
| `src/client/Controllers/CastClips/<Герой>.luau` | Данные клипов (генерируются) |
| `src/client/Controllers/CastMotion.luau` | Идентификатор техники → клип |
| `src/client/Controllers/Fx/Core.luau`, `Fx/<Стихия>.luau` | Пул, бюджет, эффекты по стихиям |
| `scripts/sync-map.mjs` | Перенос исходников в `releases/Naruto-Legend.rbxlx` |
| `tests/anim/*.test.mjs` | Проверки, запускаются `node --test tests/anim/` |

---

### Task 1: Карточки

**Files:** Create `docs/animations/abilities.json`, `scripts/anim-cards.mjs`, `tests/anim/cards.test.mjs`; генерируются `docs/animations/<Герой>/<Ид>.md`.

**Interfaces:** Produces запись `{hero, id, name, slot, poseSource, fxSource, take, element, sharedWith:[], duration, release, motion:{prepare, release, hold, recover}, anim, fx}`; `anim` и `fx` ∈ `не начата | на проверке | готова | не трогаем | нет анимации`.

- [ ] **Step 1:** Тест: `every ability has a unique hero/id card`, `excluded ids stay excluded` (все `Zabuza*`, `SasukeFireball`, `PhoenixFlowers`, `KirinPrepare`, `KirinBoost`, `Kirin`, `Amaterasu`, `AmaterasuWall`, `AmaterasuChidori`, `Enton`, `EntonMagatama`, `EntonPull`, `Extinguish`, `ItachiFire`, `ItachiPhoenix`, `ItachiJump`, `ItachiBlackFire`, `ItachiFlame`, `ItachiExtinguish`, `ObitoFire`, `ObitoBarrier`, `ObitoGuardSelf`, `DragonFlames`, `GreatFireLine`, `GreatFireFront`, `AshConceal` имеют `anim` и `fx` = `не трогаем`), `generated cards match the list`.
- [ ] **Step 2:** `node --test tests/anim/` → FAIL (нет списка).
- [ ] **Step 3:** Заполнить список по `src/shared/Abilities/*Definitions.luau` и каталогам Наруто и Саске; написать генератор.
- [ ] **Step 4:** `node scripts/anim-cards.mjs && node --test tests/anim/` → PASS.

### Task 2: Конвейер Blender → банк

**Files:** Create `assets/anim/build.py`, `assets/anim/poses/Kakashi.py`, `assets/anim/pack.mjs`, `tests/anim/pack.test.mjs`. Образец: `assets/katon/motion/build.py`.

**Interfaces:**
- `poses/<Герой>.py`: `TAKES = {name: (seconds, [(t_seconds, {joint:(x,y,z) градусы, "rootY": studs}), …])}`; не названный сустав равен нулю.
- `blender -b --python-exit-code 1 -P assets/anim/build.py -- --hero Kakashi [--repack] [--render]` пишет `build/anim/Kakashi.json` = `{takes:[{name, frames:[[[x3],[y3]]×15], rootY:[studs]}]}`, при `--render` картинки `docs/animations/Kakashi/<take>.png` (спереди, сбоку, сверху).
- `pack(json) -> string` и `unpack(luau) -> json`; `node assets/anim/pack.mjs Kakashi` пишет `CastClips/Kakashi.luau`. Формат читает `PoseClipBank`: `{Name={byteOffset,lastFrame,{rootY в миллистадах}}, data=base64(zstd)}`; порядок суставов как в `PoseClipBank.luau`; на сустав два вектора int16 (масштаб 32767) — столбцы X и Y матрицы `Rx·Ry·Rz`.

- [ ] **Step 1:** Тест: `pack then unpack keeps frames` (ошибка компоненты < 0,001, rootY < 0,001 стада, `lastFrame = frames-1`, 180 байт на кадр) и `shipped banks are neutral at ends` (первый и последний кадр каждого клипа: поворот каждого сустава < 10°).
- [ ] **Step 2:** `node --test tests/anim/` → FAIL.
- [ ] **Step 3:** Реализовать `pack.mjs` и `build.py` (оси и `ZYX` как у Катона, плюс бёдра, колени, стопы и Root).
- [ ] **Step 4:** Собрать пустой каркас Какаши, `node --test tests/anim/` → PASS.

### Task 3: Подключение клипов

**Files:** Create `CastMotion.luau`; Modify `HeroMotionController.luau` (выбор `clipPose`, около строк 405–455).

**Interfaces:** `CastMotion.sample(hero: string, castId: string, progress: number): {[string]: CFrame}?`; таблица `CastMotion.Takes[hero][castId] = takeName`; `nil` — старый путь. `progress = (now - at) / duration` из уже имеющихся в контроллере значений, поэтому поздний наблюдатель видит текущую долю.

- [ ] **Step 1:** Тест `tests/anim/wiring.test.mjs`: `every mapped take exists in its bank`, `no excluded id is mapped` (список из задачи 1).
- [ ] **Step 2:** Запустить → FAIL.
- [ ] **Step 3:** Реализовать. Клип перекрывает процедурную позу; при ходьбе ноги и Root убирает существующий код `walking`; прицельный поворот Какаши (`Waist` yaw×0,4, `Neck` pitch и yaw×0,6) накладывается поверх клипа.
- [ ] **Step 4:** `node --test tests/anim/` → PASS.

### Task 4: Основа эффектов и земля

**Files:** Create `Fx/Core.luau`, `Fx/Earth.luau`, `scripts/check-fx.luau`.

**Interfaces:**
- `Core.play(owner: Instance, at: number, duration: number, update: (age: number, scope: Scope) -> ())`
- `Scope:part(name: string): BasePart` из пула; всё возвращается по окончании, при смерти или исчезновении `owner` и по `Core.cancel(owner)`.
- `Core.visible(position: Vector3, radius: number): boolean` через `CombatCameraRules`; `Core.MaxParts = 600`, при нехватке первыми отбрасываются декоративные части (`scope:part(name, true)`), обязательные (граница зоны) выдаются всегда.
- `Earth.wall(owner, frame: CFrame, width: number, height: number, at: number, duration: number)`, `Earth.burst(owner, position: Vector3, radius: number, at: number)`.

- [ ] **Step 1:** `scripts/check-fx.luau` (Studio Play, клиент): после конца эффекта и после `cancel` живых частей 0; при 40 одновременных стенах частей не больше `MaxParts` плюс обязательные; старт с `at` в прошлом даёт текущую фазу.
- [ ] **Step 2:** Запустить в Studio → FAIL.
- [ ] **Step 3:** Реализовать: стена из наклонных плит разной высоты, камни у основания, пыль, трещины вдоль всей ширины.
- [ ] **Step 4:** Проверка в Studio → PASS.

### Task 5: Образец `KakashiEarthWall` и карта

**Files:** Modify `assets/anim/poses/Kakashi.py`, `CastMotion.luau`, `KakashiVisuals.luau` (земляная ветка около строки 104), `KakashiCastPoses.luau` (убрать ветку земли, `duration` остаётся), `tests/Kakashi.spec.luau`; Create `scripts/sync-map.mjs`, `tests/anim/map.test.mjs`.

Клип, 0,75 с (градусы; начальные значения, правятся по рендеру):

| t, с | Поза |
| --- | --- |
| 0 | нейтраль |
| 0,09 | печать: плечи X 55, Z ∓27; локти 86; корпус −6 |
| 0,13 | замах: плечи X 95; локти 40; корпус +8; rootY +0,1 |
| 0,18 | выпуск, ладони в землю: корпус −54; шея +19; бёдра 64 / 53; колени −93 / −80; плечи X 48; локти 4; rootY −0,73 |
| 0,50 | удержание с лёгким дыханием |
| 0,75 | нейтраль |

- [ ] **Step 1:** `map.test.mjs`: `map sources equal src` — для каждого файла `src/` есть экземпляр того же класса с тем же текстом (`.client` → LocalScript, `.server` → Script, остальное → ModuleScript, папки → Folder). Остальное содержимое карты не меняется.
- [ ] **Step 2:** `node --test tests/anim/` → FAIL; если расходятся файлы, не связанные с задачей, остановиться и сообщить.
- [ ] **Step 3:** Клип, рендер, эффект `Earth.wall` 24×7 по `msg.position`, синхронизация карты.
- [ ] **Step 4:** `node --test tests/anim/` → PASS. В Studio: каст на месте и на бегу, с игровой камеры, оглушение в середине; кадр сохранить в карточку. Статусы — `на проверке`.
- [ ] **Step 5: СТОП.** Показать пользователю рендер и кадр. Без одобрения дальше не идти.

### Tasks 6–13: остальные, по одной способности

Для каждой способности по порядку:

- [ ] Клип в `poses/<Герой>.py` (длительность и момент выпуска из текущего кода, записаны в `abilities.json`), `--render`, `pack.mjs`, строка в `CastMotion.Takes`. Без своей позы — этот пункт пропускается.
- [ ] Эффект из `Fx/`; новая стихия — новый модуль с функциями вида `Element.shape(owner, …, at, duration)`. Зона берётся из тех же чисел, что и сейчас.
- [ ] Удалить заменённые позу и эффект, если нет других пользователей.
- [ ] `node scripts/sync-map.mjs && node scripts/anim-cards.mjs && node --test tests/anim/` → PASS; проверка в Studio; кадр и статусы в карточке.

| Task | Герой | Стихии | Особое |
| --- | --- | --- | --- |
| 6 | Какаши | вода, молния, чакра, глаза, искажение | Чидори общий с Саске (зеркально) |
| 7 | Наруто | ветер, чакра | Расенганы: герой и клоны; жест клонов общий с Мадарой |
| 8 | Нагато и общий жест призыва | удары, чакра, глаза | Контакт 0,62 с, возврат 1,08 с |
| 9 | Саске | молния, глаза, земля | Огонь остаётся на старом пути |
| 10 | Итачи | глаза, вороны, бумага, вода | Позы из `ItachiClips`; `ItachiFlame` не задет |
| 11 | Неджи | удары, чакра | Новые клипы, A/B/C не меняются; вращение в коде |
| 12 | Обито | искажение, дерево | Позы из `ObitoClips` |
| 13 | Гай, затем Мадара | удары; дерево | Парные удары: только углы суставов, траектории в коде |

В задачах 10–12 узнаваемые позы переносятся из банков по ключевым кадрам, ритм приводится к образцу.

### Task 14: Общая проверка

- [ ] `node --test tests/anim/` → PASS; `rojo build default.project.json -o build/anim-check.rbxlx` → без ошибок.
- [ ] В Studio: по одной огненной технике и все техники Забузы выглядят как раньше.
- [ ] Нагрузка по [PERFORMANCE.md](../../PERFORMANCE.md): повторные касты с клонами, числа частей и время кадра до и после записаны в отчёт.
- [ ] Отчёт: что не проверено (в том числе `tests/*.spec.luau`, пока нет `luau`), список незакоммиченных файлов.
