# CHANGES — журнал изменений

Правило: сюда записывается **каждый** добавленный, изменённый или удалённый файл **вне**
`~/Projects/mc-framegen/` (лаунчер XMCL, экземпляры сборки, системные пакеты) и способ отката.
Файлы внутри проекта перечислены отдельно для прозрачности. Обратные манипуляции с
пользовательскими файлами (удаление/переименование созданного не нами) — только с
подтверждением.

## 2026-12-28 — этапы 1–2 (диагностика и оценка), этап 3 (отчёт)

### Вне папки проекта

| Дата | Путь | Действие | Откат |
|---|---|---|---|
| 2026-12-28 | `/home/user/.minecraftx/**` | **Мной ничего не добавлялось, не изменялось, не удалялось.** Только чтение (`instance.json`, `mods/`, `config/`, `saves/`, `logs/`, `libraries/`, `versions/`, `jre/`). Замечено: в 16:57:59 у `instances/VR_Sborka_Petryck/instance.json` обновился mtime (вероятно, работающий XMCL); содержимое побайтно совпадало со снимком `instance.json`, снятым при диагностике (снимок удалён из репозитория 2026-12-29 по решению пользователя) | Не требуется |
| 2026-12-28 | `~/.config/xmcl`, `~/.steam`, `~/.local/share/Steam` | Только чтение | Не требуется |
| 2026-12-28 | Системные пакеты | Не устанавливались, не изменялись | Не требуется |

Тестовая сборка `VR_Sborka_Petryck_FG_test` **ещё не создавалась** (этап 4, после решения).

### Внутри `~/Projects/mc-framegen/` (создано)

| Путь | Что | Откат |
|---|---|---|
| `docs/REPORT.md` | Отчёт этапов 1–3 и оценка работ | Удалить файл |
| `docs/STRUCTURE.md` | Карта окружения/файлов | Удалить файл |
| `docs/evidence/instance.json`, `sr-config.toml`, `sr-fabric.mod.json`, `vivecraft-fabric.mod.json`, `mods.txt` | Снимки исходного состояния (только чтение оригинала) | Удалены из репозитория 2026-12-29 по решению пользователя |
| `logs/system-info.txt`, `probe-gl.txt`, `probe-vk.txt` | Результаты диагностики/проб | Удалить |
| `src/probes/Probe.java`, `VkProbe.java` | Код проб GL/Vulkan для Windows Java под Wine | Удалить |
| `src/anr/`, `src/optiscaler/`, `src/superresolution/`, `src/wisteria/` | Клоны upstream-репозиториев (не изменялись) | Удалить каталоги |
| `downloads/windows-jre21.zip`, `downloads/windows-jre/` | Официальный Temurin Windows JRE 21.0.13.1+2 | Удалить |
| `downloads/ecj.jar` | Eclipse Compiler 3.40.0 (Maven Central) для компиляции проб | Удалить |
| `downloads/lwjgl/` | LWJGL 3.3.3 + natives (Maven Central) для проб | Удалить |
| `downloads/anr-full/` | Распакованный `anr-fg-V.B20-full.zip` с официального релиза ANR | Удалить |
| `build/probe/` | Скомпилированные классы проб | Удалить |
| `wineprefix/` | Отдельный WINEPREFIX Wine 11.23 для проб | `WINEPREFIX=... wineboot -u` не нужен; удалить каталог |
| `README.md`, `CHANGES.md`, `.gitignore` | Каркас проекта для будущей публикации | Удалить |

Полный откат этапа 1–3: удалить `~/Projects/mc-framegen/` (внешние файлы не затронуты).

## 2026-12-28 — этап 4 (прототип, интеграция, проверка install/uninstall)

### Вне папки проекта

| Дата | Путь | Действие | Откат |
|---|---|---|---|
| 2026-12-28 | `/home/user/.minecraftx/instances/VR_Sborka_Petryck_FG_test/` | Создана моя тестовая копия (`cp -a` оригинала, ~880 МБ). Изменения только в копии: добавлен `mods/wisteria-...jar`; `mods/nofigura-0.1.6.9+1.21.11-fabric-mc.jar` перенесён в `mods-disabled/`; добавлен `mc-framegen/{optiscaler,fg-agent.jar}` (ANR/OptiScaler, переименован в `OptiScaler.dll`, `LogLevel=1`); `config/super_resolution/config.toml` = вариант FG (`wisteria:ngx`, X2, VULKAN, `super_resolution.nv_reflex`); в `config/super_resolution/libraries/` извлечены Windows-библиотеки SR (появились при Wine-запусках); `config/voxyworldgenv2.json` (generationRadius 32, maxActiveTasks 6) и `config/vss-client-config.json` (predictionDistanceBlocks 2048, predictionBackgroundWorkers 1) уменьшены для тестов; `config/iris.properties` → `shaderPack=Sundial_Lite_v1.3.0.zip`; добавлен `shaderpacks/Sundial_Lite_v1.3.0.zip`; в `options.txt` `inactivityFpsLimit:"minimized"` (плюс обычные игровые правки); играбельный мир `TestWorld` и логи — от запусков копии | Удалить всю копию `VR_Sborka_Petryck_FG_test` (создана мной; после согласия) |
| 2026-12-28 | `/home/user/.minecraftx/instances/VR_Sborka_Petryck_FG_verify/` | Временная копия для проверки `install.sh`/`uninstall.sh`; смонтированный addon и runtime home (`~/Projects/mc-framegen/build/verify-home`) удалены `uninstall.sh`; сама проверочная копия (создана мной) удалена после тестов. В `~/Projects/mc-framegen/logs/verify-*.log` сохранены результаты | Уже удалено; ничего не осталось |
| 2026-12-28 | `/home/user/.minecraftx/instances/VR_Sborka_Petryck/` (оригинал) | **Мной не изменялся** (только чтение). Миры/моды/конфиги не тронуты. `instance.json` был обновлён самим XMCL/пользователем (не мной): `maxMemory` 6144→8192, `assignMemory`/`env` переставлены, обновлены `lastAccessDate`/`lastPlayedDate`/`playtime` (5884→12146 с); различие со снимком, снятым при диагностике, зафиксировано. `config/super_resolution/config.toml` побайтно совпадает со снимком | Не требуется (это настройки лаунчера/пользователя; не откатывать) |
| 2026-12-28 | `~/.minecraftx/{assets,libraries,versions,jre,meta,...}`, `~/.config/xmcl`, `~/.steam` | Только чтение (общие файлы XMCL и Steam не менялись; установка/билд шли в `~/Projects/mc-framegen/`) | Не требуется |
| 2026-12-28 | `~/.local/share/mc-framegen/` | Не создавался: тесты install использовали `--home ~/Projects/mc-framegen/build/verify-home`; при обычном `install.sh` (без `--home`) будет создан при первом запуске (содержимое описано в README) | `uninstall.sh` (или удалить каталог при наличии `.mc-framegen-home`) |
| 2026-12-28 | Системные пакеты / `sudo` | Не использовались; ставились только файлы в проект и тестовые копии | Не требуется |

Примечание: `VR_Sborka_Petryck_FG_test` была рабочим прототипом (старая схема запуска через
`src/launch/run_mc_win.sh`, не через новый `install.sh`); установщик в неё не запускался.
Копия удалена 2026-12-29 по решению пользователя. Оригинал и оригинальные миры не изменялись.

### Внутри `~/Projects/mc-framegen/` (добавлено на этапе 4)

| Путь | Что | Откат |
|---|---|---|
| `install.sh`, `uninstall.sh` | Установка/удаление addon (см. README) | Удалить файлы |
| `scripts/{common.sh,prepare_game.py,install_profile.py,build_wisteria.sh}` | Вспомогательные скрипты | Удалить |
| `files/run.sh`, `files/configs/super_resolution.fg.toml` | Шаблон лаунчера и FG-конфиг | Удалить |
| `agent/src/mc/framegen/FgAgent.java`, `agent/fg-agent.jar` | Исходник и собранный java-агент (собственный код) | Удалить |
| `src/launch/`, `src/configs/`, `src/agent/`, `src/probes/Smoke.java` | Экспериментальная схема запуска/конфиги/исходник агента/проба | Удалить (кроме нужного) |
| `tests/{fg-harness,optiscaler-smoke,mc-win,winlibs}` | Минимальный тест ANR и его бинарные зависимости (не в git) | Удалить |
| `docs/screenshots/`, `logs/evidence/`, `logs/*stats*.txt`, `logs/verify-*.out/.log` | Доказательства FG/baseline/VR/fail-safe | Удалить |
| `downloads/` | Кэш JRE/GE-Proton/ANR/Sundial/JDK/LWJGL/Minecraft Windows-libs (см. README; не в git) | Удалить |
| `build/` | Сборка агента/проб, `verify-home` (уже удалён), временные prefix | Удалить |
| `wineprefix/`, `wineprefix-proton/` | Отдельные WINEPREFIX для проб/GE-Proton (не в git) | Удалить |
| `docs/REPORT.md`, `README.md`, `.gitignore` | Обновлены под этап 4 | Редактировать/удалить |

Полный откат этапа 4: `./uninstall.sh --instance ...` (для установленного addon), удалить
`~/Projects/mc-framegen/build/install-*`/тестовые копии (созданные мной) и при желании весь
`~/Projects/mc-framegen/`. Оригинальная сборка и общие файлы XMCL при этом не затрагиваются.

## 2026-12-29 — матрица замеров, объяснение 53.5 vs ~100 FPS и +18.6 vs 7.4 мс

### Вне папки проекта

| Дата | Путь | Действие | Откат |
|---|---|---|---|
| 2026-12-29 | `/home/user/.minecraftx/instances/VR_Sborka_Petryck_FG_meas/` | Создана моя копия для замеров (`cp -a --reflink=auto` оригинала, ~663 МБ; symlink только `libraries`/`versions` на общие XMCL). Установлен addon `install.sh --home ~/Projects/mc-framegen/build/meas-home --cache-dir ~/Projects/mc-framegen/downloads --wisteria-jar ... --linux-java ~/.minecraftx/jre/eclipse_temurin_jre21.0.13+9/bin/java`. В base-копии изменены только `options.txt` (`inactivityFpsLimit:"minimized"`, `fullscreen:true`, 1920x1080) и обычные игровые данные; в `mc-framegen/profile/` — отдельные конфиги (Sundial/BSL/Complementary/без шейдеров, FG/Reflex/Vulkan), файлы игры/логи. Оригинал `VR_Sborka_Petryck` не изменялся (только чтение). | Удалить всю копию `VR_Sborka_Petryck_FG_meas` (создана мной; после согласия) |
| 2026-12-29 | `/home/user/.minecraftx/instances/VR_Sborka_Petryck/` (оригинал) | Мною не изменялся. Пользователь сам изменил `config/iris.properties` (2026-12-29 00:59:12: `enableShaders=false`; до этого `true`, Complementary) и `options.txt` (00:59:16); эти изменения не мои и не откатывались. `instance.json` — как после XMCL. | Не требуется (изменения пользователя) |
| 2026-12-29 | `~/Projects/mc-framegen/build/bench/world-snapshot`, `build/meas-home/` | Снапшот мира (305 МБ) для восстановления перед каждым кейсом и runtime home замеров; лежат внутри проекта | Удалить (внутри проекта) |
| 2026-12-29 | `~/Projects/mc-framegen/logs/bench*/`, `logs/bench-matrix.out`, `logs/bench-remaining.out`, `logs/bench-recheck.out` | Сырые логи/метаданные матрицы и контроля | Удалить (внутри проекта) |

### Внутри `~/Projects/mc-framegen/` (добавлено/изменено 2026-12-29)

| Путь | Что | Откат |
|---|---|---|
| `tests/bench/{configure.py,run_case.sh,run_matrix.sh,run_remaining.sh,analyze.py,summary.py}` | Контролируемая матрица: fullscreen 1920x1080, снапшот мира, nvidia-smi, парсинг SR-логов | Удалить |
| `docs/BENCH.md` | Методика, таблица, объяснения (53.5 vs ~100; +18.6 vs 7.4 мс; VSync/лимиты; повторы) | Удалить |
| `docs/REPORT.md` | Добавлен раздел 11 с матрицей и выводами | Редактировать/удалить раздел |
| `README.md` | Обновлены статус и раздел «Измерения» (таблица, объяснения, ограничения) | Редактировать |
| `files/run.sh` | Preflight: при `--no-fg`/VR или OpenGL без FG вынужденно нативный запуск; при FG проверяются VULKAN, `skip_init_vulkan=false`, FG mode != OFF (иначе понятная ошибка → нативный) | Редактировать |
| `tests/bench/analyze.py`, `summary.py` | Исправлены regex `present real/gen/max`, `frame generation`; добавлено `low-latency sleep` | Редактировать |

## 2026-12-29 (позже) — скрытые замеры HEADLESS-1, Reflex, оценка нативной ветки ANR

### Вне папки проекта
- Ничего не изменено в оригинале `VR_Sborka_Petryck/` и в общих файлах XMCL.
- Hyprland: создан лишний headless-вывод `HEADLESS-1` (1920x1080@200, scale 1); конфиг
  `~/.config/hypr` не менялся, временные Lua-правила (`mc-framegen-game` и др.)
  выключались после тестов. Вывод можно удалить командой
  `hyprctl output remove HEADLESS-1` (не удалён, т.к. нужен для повторных скрытых тестов;
  удаление — по согласованию).
- `~/.minecraftx/instances/VR_Sborka_Petryck_FG_meas/` использовалась для всех замеров
  (add-on, profile); оригинал не тронут. Временные окна kitty/glxgears/FpsProbe на
  рабочем пространстве пользователя (ошибка тестового правила) закрыты; текущее окно
  kitty «~: dsh web - dsh» оказалось на ws99/mon1 — перенесено Hyprland в ходе тестов,
  не конфигом.
- System packages не устанавливались, sudo не запускался.

### Внутри `~/Projects/mc-framegen/` (добавлено/изменено)
- `tests/bench/run_hidden.sh` — скрытый прогон на HEADLESS-1 (временное Lua-правило,
  опрос clients/activewindow, nvidia-smi, выключение правила в cleanup).
- `tests/bench/configure.py` — добавлено значение `BOOST` для `--reflex`.
- `tests/bench/run_case.sh` — `BENCH_MAXFPS` для смены `maxFps` обоих options.txt.
- `tests/fpsprobe/FpsProbe.java` (и `build/fpsprobe`) — GLFW-проверка правил/рендера на
  HEADLESS-1 (не для игры).
- `logs/bench/h1-hidden-fg-sundial/`, `h2-hidden-reflex-boost-sundial/`,
  `h3-hidden-reflex-on-unlimited-sundial/` — сырые логи/конфиги/метаданные.
- `logs/hidden-h1-fg.out`, `logs/hidden-h2-boost.out`,
  `logs/hidden-h3-reflex-on-unlimited.out` — вывод обёртки.
- `docs/BENCH.md` — разделы «Скрытый запуск (HEADLESS-1) и Reflex» и «Нативная игра +
  ANR: минимальная проверка (ветка B)».
- `docs/REPORT.md` — раздел 12.
- `README.md` — дополнения в «Измерения»/«Ограничения» (скрытый запуск, Reflex, ANR native).
- Откат: удалить перечисленные новые файлы/разделы; оригинал и конфиг Hyprland не менялись.

## 2026-12-29 (очистка по решению пользователя)

### Вне папки проекта (удалено)

| Дата | Путь | Действие | Откат |
|---|---|---|---|
| 2026-12-29 | `/home/user/.minecraftx/instances/VR_Sborka_Petryck_FG_test/` | Удалена моя тестовая копия (~880 МБ) по решению пользователя. Проверено: симлинков внутри нет; общие файлы XMCL не затронуты | Не требуется (удалено по решению пользователя) |
| 2026-12-29 | `/home/user/.minecraftx/instances/VR_Sborka_Petryck_FG_meas/` | Удалена моя копия для замеров (~980 МБ) по решению пользователя. Внешние симлинки `libraries`/`versions` вели на `/home/user/.minecraftx/{libraries,versions}`; `rm -rf` удалил только сами ссылки, общие файлы XMCL не затронуты | Не требуется (удалено по решению пользователя) |
| 2026-12-29 | `~/Projects/mc-framegen-git-history-20261229.tar.gz` | Вне репозитория сохранён архив старой истории git (`.git` целиком, 6 коммитов, ~5,8 МБ). Архив содержит старые личные данные — не публиковать | Файл можно удалить вручную после проверки |
| 2026-12-29 | Оригинал `/home/user/.minecraftx/instances/VR_Sborka_Petryck/`, `Clear_VR_Sborka_Petryck/`, `RLCraft-2.9.3/` и общие каталоги XMCL (`assets/`, `libraries/`, `versions/`, `jre/`, `meta/`, `modpacks/`) | Не изменялись и не удалялись | Не требуется |

В проекте удалены (по решению пользователя): `build/` (~5,8 ГБ), `downloads/` (~3,8 ГБ),
`wineprefix/` (~731 МБ), `wineprefix-proton/` (~718 МБ) и клоны upstream `src/anr/`,
`src/optiscaler/`, `src/superresolution/`, `src/wisteria/`. Симлинки внутри удалённых каталогов
(Wine `dosdevices/z: -> /`, JDK `legal/*`) не разыменовывались; общие файлы XMCL не
затронуты. Собственный код в `src/{agent,configs,launch,probes}/` и `tests/` сохранён.

### Внутри `~/Projects/mc-framegen/` (изменено)

- `docs/evidence/` удалён из репозитория по решению пользователя.
- Заменены личные данные в текстах и истории: домашний путь пользователя → `/home/user`,
  ник автора → `Author`, имя мира → `TestWorld`. Скрипты берут имя мира из параметров:
  `src/launch/run_mc_win.sh` — env `MC_FRAMEGEN_WORLD` (по умолчанию `TestWorld`);
  `tests/bench/run_case.sh` — env `BENCH_WORLD` (по умолчанию `TestWorld`);
  `files/run.sh` — аргумент `--world`.
- `docs/STRUCTURE.md` обновлён с учётом удаления тестовых копий, тяжёлых каталогов и клонов.
- Добавлены `LICENSE` (GPL-3.0-or-later, полный текст GPL-3.0) и `THIRD-PARTY-NOTICES.md`
  (атрибуция сторонних проектов и их лицензии); раздел «Лицензии» в `README.md` обновлён.
- Старая история git (6 коммитов) заархивирована вне репозитория (см. выше); создан новый
  репозиторий с одним коммитом, автор — GitHub-идентичность пользователя (локальный
  git config, в тексты репозитория не вносилась).
