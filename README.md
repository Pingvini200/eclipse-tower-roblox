# ECLIPSE TOWER — MVP-каркас на Luau (Roblox Studio / Rojo)

Серверно-авторитетный MVP-каркас коопной пошаговой аниме-JRPG (1–4 игрока), объединяющей структуру забегов **Grimwilds** и боевую систему **Fear & Demons / Persona** (Press Turn, разрушение частей тела босса, QTE-атаки и парирования, Shuffle Time, Pity-рероллы классов и промокоды).

---

## Структура проекта

```text
eclipse-tower-roblox/
├── default.project.json                 # Конфиг Rojo
└── src/
    ├── shared/                          # ReplicatedStorage/Shared
    │   ├── Types.luau                   # Строгие Luau-типы
    │   ├── Elements.luau                # Стихии и цвета
    │   ├── Classes.luau                 # 6 DMCA-safe аниме-классов + Pity-веса
    │   ├── Encounters.luau              # 4 этажа (враги, многочастные боссы, событие Монеты)
    │   ├── ShuffleCards.luau            # Рогалик-модификаторы Shuffle Time
    │   └── Net.luau                     # Реестр RemoteEvents
    ├── server/                          # ServerScriptService/Server
    │   ├── main.server.luau             # Точка входа сервера и роутер событий
    │   ├── ProfileService.luau          # DataStore + рероллы с Pity + коды + слоты
    │   ├── PartyService.luau            # Кооп-пати 1–4 игрока
    │   ├── CombatEngine.luau            # Боёвка Press Turn, Limb Breaking, QTE, AI, Shuffle
    │   └── ArenaBuilder.luau            # Процедурная 3D-арена и 3D-риги боссов с ломаемыми частями
    └── client/                          # StarterPlayerScripts/Client
        ├── main.client.luau             # Точка входа клиента + бинд SPACE для QTE + камера
        ├── SoundController.luau         # Хуки звуков (SFX)
        └── UIController.luau            # Mobile+PC интерфейс (Лобби, Бой, QTE, Shuffle, Cut-In)
```

---

## Как запустить в Roblox Studio

### Вариант 1: Через Rojo (рекомендуется)
1. Установите [Rojo](https://rojo.space/) (CLI + плагин в Roblox Studio).
2. В терминале откройте папку `eclipse-tower-roblox` и выполните:
   ```bash
   rojo serve
   ```
   *(или соберите готовый файл плейса: `rojo build -o EclipseTower.rbxlx`)*
3. В Roblox Studio создайте пустой плейс (Baseplate), нажмите **Plugins → Rojo → Connect**.
4. Включите **Game Settings → Security → Enable Studio Access to API Services** (для работы `DataStoreService`; без этого профили автоматически работают в тестовом in-memory режиме).
5. Нажмите **Play (F5)** или **Test → Local Server (2–4 Players)** для теста коопа!

### Вариант 2: Без Rojo (вручную)
1. В **ReplicatedStorage** создайте папку `Shared` и перенесите файлы из `src/shared/` как `ModuleScript`.
2. В **ServerScriptService** создайте папку `Server`: `main.server.luau` создайте как `Script`, остальные файлы из `src/server/` — как `ModuleScript`.
3. В **StarterPlayer → StarterPlayerScripts** создайте папку `Client`: `main.client.luau` создайте как `LocalScript`, остальные файлы из `src/client/` — как `ModuleScript`.

---

## Что проверить в первом тесте
* **Рероллы и Pity:** в лобби есть 30 стартовых рероллов + промокод `RELEASE` (+15 рероллов). Гарант: на 30-й крутке минимум Legendary, на 75-й — Mythic.
* **Кооп 1–4 игрока:** можно запустить **Соло** или создать **Пати** и пригласить друзей на сервере (или протестировать через *Local Server 2 Players* в Studio). В Соло можно включить «+2 ИИ-напарника», чтобы сразу тестить динамику отряда.
* **Боёвка Press Turn:** попадание в уязвимость (`WEAK`), крит, бафф или пасс тратят `0.5` хода (золотой ромб).
* **3D-ломание частей тела:** бейте по Ногам и Рукам босса — на 3D-модели в центре арены они визуально разрушаются и отключают спецатаку босса!
* **QTE:** на сильных скиллах и в ход врага появляется полоска тайминга (`SPACE` или тап/клик по экрану).
