# Technical Design Document (TDD) — Project Umlaut

> **Статус:** v1.1 (актуализировано под утверждённый технологический стек)  
> **Область покрытия:** прототип v0.1 с заделом под полную версию (PvP, мета-прогрессия, ультимейты)

---

## 1. Технологический стек

| Компонент | Решение | Инженерные следствия |
| :--- | :--- | :--- |
| **Engine** | **Godot 4.x (рекомендуется 4.3+)** | Единая фиксированная версия в команде и CI. Godot 4.3+ обеспечивает **Single-Threaded Web Export**, критичный для стабильной работы на Яндекс Играх (без `SharedArrayBuffer` / `COOP+COEP`). |
| **Language** | **Typed GDScript** | Строгая статическая типизация (`class_name`, `Array[T]`, явные типы параметров и возвратов). Предупреждения нетипизированных объявлений включены как ошибки. |
| **Rendering** | **2D, Compatibility** (`GLES3` / `WebGL 2.0`) | Полный паритет между Android и Web. Ограничения: без compute-шейдеров, текстурные атласы $\le 2048\times2048$, минимум уникальных шейдеров во избежание фризов компиляции в WebGL. |
| **IDE** | **JetBrains Rider + Godot Editor** | В Godot Editor — сцены (`.tscn`), ресурсы (`.tres`), анимации и экспорт; в Rider — код Typed GDScript, рефакторинг и запуск юнит-тестов. |
| **Primary Platform** | **Android** | APK (debug/test) и AAB (Google Play), Sensor Landscape, учёт `DisplayServer.get_display_safe_area()`. |
| **Secondary Platform** | **Web / Yandex Games** | Single-threaded HTML5 + кастомный `index.html` с Yandex Games SDK v2, бюджет веса сборки **$\le 15\text{–}25$ МБ**, поддержка мыши и тача, автопауза/мьют звука при потере фокуса и рекламе. |
| **Asset Creation** | **Blender** (2D пререндер) | Исходники `.blend` хранятся вне папки Godot-проекта; ортографический рендер в прозрачный PNG/WebP + отдельные слои-накладки для брони и щитов. |
| **Version Control** | **GitHub** (+ Git LFS) | Игнорируем `.godot/`, `.idea/`, `builds/`; **коммитим** `project.godot`, `*.import` и `export_presets.cfg` (без секретов/ключей). |
| **CI/CD** | **GitHub Actions** | Автопроверка синтаксиса/линтера + headless юнит-тесты на PR; автоматические сборки Android APK/AAB и Yandex Games ZIP. |

---

## 2. Базовые настройки проекта Godot 4

- **Базовое разрешение:** `1920 × 1080` (Landscape).
- **Stretch Mode / Aspect:** `canvas_items` / `expand` (отсутствие чёрных полос на экранах 20:9 и в iframe Яндекс Игр).
- **Физический тик:** фиксированный `60 Hz` (`_physics_process`) для детерминированной баллистики на экранах 60/90/120 Гц.
- **Однопоточность симуляции:** в игровой логике не используются `Thread` (совместимость с Single-Threaded Web Export).

---

## 3. Структура репозитория

```text
umlaut/
├── .github/
│   └── workflows/
│       ├── ci-validate-and-test.yml    # Линтинг, проверка типов, юнит-тесты GdUnit4
│       ├── cd-build-android.yml        # Сборка debug APK / release AAB
│       └── cd-build-web-yandex.yml     # Сборка Web + ZIP под Yandex Games
├── art_source/                         # Файлы Blender (.blend) и рендер-пресеты (ВНЕ папки game/)
├── docs/
│   ├── GDD.md
│   └── TDD.md
├── game/                               # Корень Godot-проекта (project.godot)
│   ├── autoload/                       # PlatformService, AudioManager, GameConfig
│   ├── data/                           # .tres ресурсы баланса
│   │   ├── units/                      # archer.tres, dwarf.tres, troll.tres, knight.tres, assassin.tres
│   │   ├── equipment/                  # armor.tres, shield.tres, metal_shield.tres, overhead_shield.tres
│   │   ├── projectiles/                # arrow_profile.tres, musket_profile.tres, boulder_profile.tres
│   │   └── ai/                         # ai_easy.tres, ai_medium.tres, ai_smart.tres
│   ├── scripts/
│   │   ├── core/                       # Чистые RefCounted-классы: BallisticsMath, DamageResolver, MatchState, TurnCommand
│   │   ├── fsm/                        # MatchStateMachine и классы состояний
│   │   ├── controllers/                # TurnActorBase, LocalPlayerActor, AIActor (задел под NetworkPvPActor)
│   │   ├── platform/                   # Адаптеры: PlatformAdapterBase, LocalMockAdapter, AndroidAdapter, YandexWebAdapter
│   │   └── resources/                  # UnitData, EquipmentData, ProjectileProfile, AIDifficultyData
│   ├── scenes/
│   │   ├── battle/                     # BattleScene.tscn, BattlefieldWorld.tscn, BattleCamera.tscn
│   │   ├── entities/                   # Formation.tscn, SoldierUnit.tscn, Projectile.tscn, DamagePopup.tscn
│   │   └── ui/                         # BattleHUD.tscn, DraftOverlay.tscn, EquipmentShopOverlay.tscn, RoundEndVSOverlay.tscn
│   ├── assets/                         # Только готовые экспорты (WebP/PNG/OGG/шрифты/шейдеры)
│   ├── export_templates/               # Кастомная HTML-обёртка для Yandex Games SDK v2
│   └── tests/                          # Автотесты GdUnit4 (запускаются в Rider и GitHub Actions)
├── .editorconfig                       # Единый стиль кода для Rider и Godot Editor
├── .gitattributes                      # Git LFS для .blend, .png, .webp, .ogg
└── .gitignore
```

---

## 4. Дата-ориентированная модель (`Resource`)

Все балансные сущности оформлены как типизированные `Resource` (`.tres`) для редактирования в Инспекторе Godot:

1. **`UnitData`:**
   - `id: StringName`, `display_name: String`, `role: UnitRole` (`RANGED`, `MELEE`, `SPECIAL_TELEPORT`).
   - `formation_column_priority: int` (порядок автосортировки от тыла к фронту).
   - `base_hp: float`, `base_damage: float`, `crit_chance: float`, `crit_multiplier: float` (`2.0`).
   - `unit_counts_by_rarity: Vector3i` (`[Uncommon, Rare, Epic]`).
   - `cooldown_turns: int`, `move_distance_px: float`, `accuracy_spread_deg: float`.
   - `projectile_profile: ProjectileProfile`, `passive_id: StringName`, зарезервированное поле `ultimate_data: Resource`.
   - Методы масштабирования по уровню `get_scaled_hp(level)` / `get_scaled_damage(level)` (`+10%`/уровень, в v0.1 `level = 1`).
2. **`ProjectileProfile`:**
   - `gravity_scale: float`, `min_launch_speed: float`, `max_launch_speed: float`, `min_angle_deg: float`, `max_angle_deg: float`.
   - `aoe_radius_px: float`, `is_piercing: bool`, `spawn_stagger_sec: float`.
3. **`EquipmentData`:**
   - `id: StringName`, `display_name: String`, `cost_battle_gold: int`, `slot_type: EquipmentSlot` (`ARMOR`, `SHIELD`).
   - `protected_directions: int` (битовая маска: `FRONT`, `TOP`, `REAR`, `ALL`).
   - `damage_reduction_pct: float`, `shield_durability_hp: float`, `aoe_damage_multiplier: float`.
   - `visual_overlay_texture: Texture2D`.
4. **`AIDifficultyData`:**
   - `angle_error_deg_stddev: float`, `power_error_pct_stddev: float`, `draft_strategy_weight: float`, `shop_counter_accuracy: float`.
5. **`MatchRuntimeState` (RefCounted):**
   - Сериализуемое состояние матча: `round_number`, `global_turn`, `hearts`, `first_player_side`, `battle_gold`, снимки составов и экипировки обеих армий.

---

## 5. Архитектура сцен и конечный автомат матча

### 5.1 Дерево главной боевой сцены (`BattleScene.tscn`)

```text
BattleScene (Node)
├── MatchStateMachine (Node)
├── PlayerActor (LocalPlayerActor)
├── EnemyActor (AIActor)
├── World2D (Node2D)
│   ├── ParallaxBackground (4 слоя: небо 0.1, горы 0.3, холмы 0.55, передняя трава 1.2)
│   ├── GroundPlane (StaticBody2D — Layer 1, Y = GROUND_Y)
│   ├── PlayerArmyRoot (Node2D — дочерние Formation)
│   ├── EnemyArmyRoot (Node2D — дочерние Formation)
│   ├── ProjectilePool (Node2D — пул Projectile)
│   ├── VFXPool (Node2D — пул DamagePopup, искр щитов, дыма)
│   └── AimVisuals (Node2D — 8–10 точек короткой дуги + индикатор направления)
├── BattleCamera (Camera2D)
├── AimInputController (Node — унифицированный Touch + Mouse)
└── UILayer (CanvasLayer)
    └── SafeAreaContainer (MarginContainer)
        ├── BattleHUD
        ├── TurnBanner
        ├── DraftOverlay
        ├── EquipmentShopOverlay
        ├── RoundEndVSOverlay
        └── MatchResultOverlay
```

### 5.2 Конечный автомат матча (`MatchStateMachine`)

```text
MATCH_INIT
  └─> ROUND_DRAFT (4 пика 1-му игроку, 5 пиков 2-му)
        └─> INTER_ROUND_SHOP (только Раунд 2 и 3: покупка щитов/брони за боевое золото)
              └─> ARMY_DEPLOY_AND_PASSIVES (возрождение, автосортировка, пассивки старта)
                    └─> TURN_START (Turn++, декремент Resting, баннер хода)
                          └─> MELEE_AUTO_PHASE (авто-марш и удар мили-отрядов)
                                ├─> [Армия == 0] ─> ROUND_END
                                └─> CHECK_RANGED_ACTIONS
                                      ├─> [Все стрелки Resting] ─> RESTING_AUTO_SKIP (~1.0s) ─> TURN_END
                                      └─> [Есть доступные] ─> ACTION_DECISION (таймер 25–30с)
                                            ├─> [Таймер == 0] ─> TURN_END (пропуск хода)
                                            └─> [Получена TurnCommand] ─> ACTION_EXECUTION
                                                  └─> IMPACT_SETTLE (~0.9s: урон, щиты, смерти, золото)
                                                        ├─> [Армия == 0] ─> ROUND_END
                                                        └─> TURN_END
TURN_END
  ├─> [global_turn == 20] ─> TURN_LIMIT_RESOLVE (число юнитов -> % HP -> ничья) ─> ROUND_END
  └─> [global_turn < 20] ─> Смена стороны ─> TURN_START

ROUND_END
  └─> HEART_BREAK_CUTSCENE (минус 1 сердце; при ничьей 1–1 переигровка без потери)
        ├─> [Кто-то на 0 сердцах] ─> MATCH_OVER
        └─> [Оба > 0 сердец] ─> Смена права 1-го хода ─> ROUND_DRAFT (Раунд + 1)
```

- **Абстракция `TurnActorBase`:** и игрок, и ИИ возвращают единый пакет `TurnCommand` (`formation_id`, `launch_angle`, `launch_speed`, `shop_purchases`). Это позволяет позже подключить `NetworkPvPActor` без переделки автомата и физики.

---

## 6. Физика снарядов, коллизии и направленные щиты

### 6.1 Кинематическая симуляция и `BallisticsMath`
- Снаряды реализуются как лёгкие кинематические `Node2D` из пула (НЕ `RigidBody2D`):
  - Общий модуль `BallisticsMath` используется в дуге-подсказке, в полёте снаряда и в баллистическом солвере ИИ → **100% совпадение превью и реального выстрела**.
  - На каждом физическом тике (`60 Hz`) выполняется отрезочный луч `intersect_ray(prev_pos, next_pos)` → **исключает tunneling** быстрых пуль Дварфа.
  - Жёсткие границы арены + максимальное время жизни снаряда (`6.0 с`) защищают от зависания фазы полёта.

### 6.2 Слои коллизий (`collision_layer` / `collision_mask`)

| Layer | Назначение | Маска столкновений |
| :---: | :--- | :--- |
| **1** | `GroundPlane` | Все снаряды |
| **2** | `PlayerHurtboxes` (`Area2D` солдат игрока) | Только вражеские снаряды |
| **3** | `EnemyHurtboxes` (`Area2D` солдат врага) | Только снаряды игрока |
| **4** | `PlayerProjectiles` (запрос по слоям `1 \| 3`) | Иммунитет к дружественному огню |
| **5** | `EnemyProjectiles` (запрос по слоям `1 \| 2`) | Иммунитет к дружественному огню |
| **6** | `GroundHazards` (задел под ловушки/капканы) | Вражеские мили-отряды |

### 6.3 Классификация направления попадания (`DamageResolver`)
По вектору скорости снаряда $\vec{v} = (v_x, v_y)$ и направлению защитника `facing_x` (`+1` вправо, `-1` влево):
1. **`HIT_REAR`:** атака с тыла (телепорт Ассасина или `sign(v_x) == facing_x`) → обходит Фронтальные и Верхние щиты; работает только Броня.
2. **`HIT_TOP`:** снаряд падает вниз (`v_y > 0` в координатах Godot) под крутым углом $\alpha = \text{atan2}(v_y, |v_x|) > \alpha_{\text{top}}$ (ориентир `35°–40°`) → срабатывает **Верхний щит**.
3. **`HIT_FRONT`:** пологий выстрел спереди ($\alpha \le \alpha_{\text{top}}$) или фронтальный ближний бой → срабатывает **Щит / Металлический щит**.
4. **`HIT_AOE_GROUND`:** круговой запрос `intersect_shape` (`CircleShape2D`) в точке падения камня Тролля.

---

## 7. Ввод «рогатки», камера и производительность

### 7.1 Унифицированный ввод в экранных координатах
- `AimInputController` принимает и Touch (Android / Mobile Web), и Mouse (Desktop Yandex Games), вычисляя вектор натяжения **в нормализованных экранных координатах**:
  - `pull_vector = pointer_start_screen - pointer_current_screen` (обратное оттягивание «рогатки»).
  - Это полностью устраняет «дрожание прицела» при плавном отъезде `BattleCamera` во время натяжения.
  - Если `pull_vector.length() < cancel_deadzone`, выстрел отменяется при отпускании.

### 7.2 Контроллер камеры (`BattleCamera`)
5 состояний со сглаживанием `1.0 - exp(-speed * delta)`:
1. `DRAFT_SPLIT` (`zoom ≈ 0.85`)
2. `FOCUS_ACTIVE_ARMY` (`zoom = 1.0`)
3. `AIM_OVERVIEW` (динамический отъезд `zoom ≈ 0.65–0.70`, чтобы помещались стрелок и враг)
4. `FOLLOW_VOLLEY` (центр масс активных снарядов по `X` и `Y` с нижним ограничителем земли)
5. `HOLD_IMPACT` (удержание зоны удара `0.8–1.0 с`)

### 7.3 Производительность (60 FPS на 60–80 юнитах в Android и Web)
- Пулы объектов для `Projectile`, `DamagePopup` и VFX.
- У дочерних `SoldierUnit` отключён индивидуальный `_process`; дыхание строя — через общий контроллер или лёгкий 2D-шейдер.
- Полоски HP раненых бойцов рисуются пакетно (через `_draw()` в `Formation`), без 80 отдельных узлов `ProgressBar`.

---

## 8. Слой абстракции платформ (`PlatformService`)

Autoload-фасад с тремя адаптерами (`LocalMockAdapter`, `AndroidAdapter`, `YandexWebAdapter` через `JavaScriptBridge` к `window.ysdk`):
- **Яндекс Игры:** `LoadingAPI.ready()`, `GameplayAPI.start()/stop()`, обязательная пауза и отключение звука при потере фокуса вкладки (`NOTIFICATION_APPLICATION_FOCUS_OUT`) и на время показа рекламы, разблокировка Web Audio по первому клику/тапу.
- **Сохранения:** `user://save.json` на Android / Desktop; `player.setData()` / `localStorage` в Yandex Games.
- **Локализация:** `.csv` / `.po` таблицы с автоопределением языка (`ysdk.environment.i18n.lang` vs `OS.get_locale()`).

---

## 9. Арт-пайплайн (Blender → Godot 2D)

- Все `.blend` хранятся в `art_source/blender/` (вне `game/`).
- Единый шаблон сцены Blender: ортографическая камера с фиксированным `Orthographic Scale`, единый ракурс и свет, точка опоры (`pivot`) в центре ступней (`Y = 0`).
- **Модульность для щитов:** базовые юниты и 4 вида экипировки (Броня, Щит, Металлический щит, Верхний щит) рендерятся отдельными слоями и крепятся к якорям (`Marker2D` / `Bone2D`) в `SoldierUnit.tscn`, исключая комбинаторный взрыв размера текстур для Web.

---

## 10. CI/CD (GitHub Actions) и тестирование (GdUnit4 + Rider)

1. **`ci-validate-and-test.yml` (на PR и push в `main`):**
   - `gdlint` + headless-проверка типизации Godot (`godot --headless --quit --check-only`).
   - Headless-прогон юнит-тестов **GdUnit4** (`BallisticsMath`, `DamageResolver`, направленные углы щитов, формула `Resting`, разрешение `Turn 20/20`).
2. **`cd-build-web-yandex.yml` (по тегу или вручную):**
   - Headless-экспорт `Web (Yandex Games)` (Single-Threaded, Compatibility) с кастомной HTML-обёрткой SDK v2 → упаковка в `umlaut_yandex_vX.Y.Z.zip` → загрузка в Artifacts / Releases (+ опциональный деплой стенда на GitHub Pages).
3. **`cd-build-android.yml` (по тегу или вручную):**
   - Кеширование Android SDK и export templates → сборка `debug.apk` и подписанного `release.aab` (через GitHub Encrypted Secrets) → загрузка в Artifacts / Releases.