# mc-framegen — необязательная генерация кадров (ANR FG) для Minecraft Java на Linux

Проект добавляет **необязательную** генерацию кадров (ANR Frame Generation, Windows-компонент)
в сборку `VR_Sborka_Petryck` (Minecraft 1.21.11, Fabric Loader 0.20.1, XMCL) на Linux/NVIDIA
**без изменения оригинальной сборки, её модов, конфигов и миров**. Обычный запуск из XMCL
остаётся прежним и запускает игру без генерации кадров; FG включается только отдельным
лаунчером `INSTANCE/mc-framegen/run.sh`.

## Итог (кратко)

- **Технически FG работает, но на GTX 1650 в этой сборке пользы не даёт.** ANR получает
  кадры и генерирует их: `nr_fg-*.log` — `2X (N generated evaluations, 0 generation errors)`,
  SuperResolution — `frame generation wisteria:ngx X2`; HUD/интерфейс на скриншотах цел,
  явных артефактов на статичных кадрах не замечено.
- **Цифры** (условия: Windows Temurin JRE 21 + GE-Proton 11-20, Vulkan presentation,
  fullscreen 1920x1080, мир `TestWorld`, world 100–115 с, Sundial Lite 1.3.0, FSR1 1.7,
  `enableVsync:false`, `maxFps:200`, `inactivityFpsLimit:"minimized"`):
  - без FG (Reflex VK): base = out **46.65 FPS**, frame 21.45 мс, latency 35.75 мс, GPU 88%,
    VRAM 2436 МиБ;
  - с FG X2 (+Reflex): base **26.80** / out **53.40 FPS**, frame 37.3 мс, latency 38.7 мс,
    GPU 64%, VRAM 2651 МиБ; ANR GPU ≈6.4 мс; 0 ошибок генерации. Скрытый прогон на
    отдельном мониторе: 21.9 / 43.8 FPS, latency 48.0 мс.
  - Для сравнения, нативный Linux OpenGL в той же сцене: без шейдеров **146–156 FPS**,
    BSL **78.4**, Complementary **79.2**, Sundial **48.8**. Старый «baseline 53.5» — это
    Windows+Proton+Vulkan+Sundial, а не нативный запуск.
  Итог: FG поднимает output относительно того же Reflex-baseline (46.65→53.4), но base
  падает вдвое, а задержка растёт (35.75→38.7 мс по SR-метрике); нативный OpenGL без
  шейдеров/с BSL/Complementary быстрее. Прирост output — только за счёт генерации при
  падении base.
- **Не проверено**: реальный VR-шлем и движения друга в VR, Windows-нативно, другие GPU/ОС/
  драйверы, онлайн-серверы/Realms, стабильность артефактов в движении и длительных сессиях,
  Reflex в других сценах, полная задержка до глаза (SR-метрика `latency` — не она).
- Опция **необязательная и по умолчанию выключена**: обычный запуск из XMCL идёт без FG.
  Оригинальная сборка `VR_Sborka_Petryck` не изменялась.

## Как это устроено

1. Запуск через `run.sh` использует **Windows-версию Temurin JRE 21** под **GE-Proton 11-20**
   (Proton Wine, не системный Wine: у системного Wine ломается GL→Vulkan interop).
2. java-агент (`fg-agent.jar`, собственный код) загружает `OptiScaler.dll` (пакет ANR FG
   `anr-fg-V.B20-full.zip`, переименован из `dxgi.dll`, чтобы не подменять встроенный `dxgi.dll`
   Wine) и загружает **ANR FG** (провайдер `nvngx_dlssg.dll` + веса/ядра ANR).
3. **SuperResolution 0.9.3-alpha.2+opengl** переключается конфигом на Vulkan-презентацию и
   FG-провайдер `superresolution:dlss_fg`, бэкенд `wisteria:ngx`.
4. **Wisteria 0.1.0-alpha.1** (собрана из официальных исходников GPL-3.0-or-later; содержит
   NVIDIA Streamline DLL, поэтому jar не распространяется в репозитории) регистрирует
   DLSS-G Vulkan-бэкенд и передаёт в ANR цвет, глубину, motion vectors и HUDless-кадр.
5. **Sundial Lite 1.3.0** — шейдерпак с интерфейсом SuperResolution. Без шейдерпака с
   интерфейсом SR генерация кадров принудительно выключается (настройка «Shader Compat» в SR).

Оригинальные файлы сборки не меняются: всё дополнительное лежит в
`INSTANCE/mc-framegen/` (отдельный `profile/` — свой `config/`, `options.txt`, `mods/`,
`shaderpacks/`, `logs/`) и в `~/.local/share/mc-framegen/` (JRE, GE-Proton, prefix, кэш ANR).

## Проверенные конфигурации

| Компонент | Проверенная конфигурация | Примечание |
|---|---|---|
| ОС/сессия | CachyOS, kernel 7.4.0-6-cachyos, Hyprland **Wayland** (XWayland `:0`) | только эта; X11/другие WM не проверялись |
| GPU/драйвер | NVIDIA GTX 1650 4 ГБ, драйвер 620.85.02 (open) | NVIDIA-only; AMD/Intel не проверялись |
| Java | Linux Temurin 21.0.13+9 (нативные запуски), Windows Temurin JRE 21.0.13.1+2 (FG) | |
| Minecraft / Fabric | 1.21.11 / Fabric Loader 0.20.1 (`1.21.11-fabric0.20.1`) | |
| Сборка | `VR_Sborka_Petryck` (Vivecraft 1.3.19, VRCamera 2.2.4, VR Swing Sprint 1.1.3, Sodium 0.8.12, Iris 1.10.8, Nvidium 0.4.3, Voxy 0.2.16 и др.); 54 jar в mods | копия; оригинал не изменялся |
| SuperResolution | 0.9.3-alpha.2+opengl (из сборки) | включает FG-каркас и Vulkan-презентацию |
| Wisteria | 0.1.0-alpha.1+1.21.11, собрана из `99567a9` | собственный jar; проверен SHA-256 |
| ANR / OptiScaler | `anr-fg-V.B20-full.zip` (FG-V.B20), OptiScaler upstream `d6b02459` | |
| Wine/Proton | GE-Proton 11-20 (`win32u` патчи Proton); системный Wine 11.23 не подошёл | |
| Шейдерпак | Sundial Lite 1.3.0 | оригинал сборки использует Complementary/BSL; FG-профиль их не использует |
| PC | Ryzen 7 5700X, 16 ГБ RAM, GTX 1650 4 ГБ | |

**Не проверялось:** Windows-нативный запуск, AMD/Intel GPU, другие дистрибутивы/DE/сессии,
SteamVR-шлем и реальный VR-контент, сетевые/публичные серверы, другие версии Minecraft/Fabric,
другие шейдерпаки и ресурспаки, другие видеокарты NVIDIA и драйверы, другие GPU-профили/миры.

## Требования

- Linux x86_64, NVIDIA-драйвер с `/usr/lib/nvidia/wine/nvngx.dll` (в проверенном драйвере он
  есть; на AMD/Intel/без NVIDIA установщик останавливается до изменений).
- Python 3, `curl`, `unzip`, `tar`, `sha256sum`, `sha512sum`; графическая сессия (для
  создания Wine-prefix).
- Wisteria jar (сборка из GPL-исходников) — в репозиторий не входит. Установщик умеет:
  `--wisteria-jar PATH` (готовый jar), `--build-wisteria` (скачает JDK 21 и JDK 25 и соберёт
  из официального репозитория), либо файл в `--cache-dir`.
- Сеть при первой установке: загрузка ANR (GitHub), JRE (Adoptium), GE-Proton
  (proton-ge-custom), Sundial (Modrinth), Minecraft-библиотек для Windows/Linux
  (`libraries.minecraft.net`), при `--build-wisteria` — исходники и JDK.

## Установка

> **Важно:** после анонимизации путей и удаления загруженных файлов (`downloads/`, `build/`,
> `wineprefix*/` и клонов upstream) установка «с нуля» из этого репозитория повторно
> **не проверялась**. До очистки установка, работа и удаление были проверены; после
> анонимизации скрипты прошли только синтаксическую проверку (`bash -n`, разбор Python).

```bash
cd ~/Projects/mc-framegen
./install.sh --instance ~/.minecraftx/instances/VR_Sborka_Petryck \
  --wisteria-jar /path/to/wisteria-fabric-1.21.11-0.1.0-alpha.1+1.21.11.jar
```

Другие варианты:

```bash
# взять Wisteria из кэша (рядом лежат anr-fg-V.B20-full.zip, windows-jre21.zip,
# GE-Proton11-20-x86_64.tar.gz, Sundial_Lite_v1.3.0.zip)
./install.sh --cache-dir ~/Projects/mc-framegen/downloads \
  --wisteria-jar /path/to/wisteria.jar

# собрать Wisteria из официального исходника (нужна сеть; JDK скачаются в проект)
./install.sh --build-wisteria
```

Скрипт:
- проверит Linux x86_64, instance.json (MC 1.21.11, Fabric), достаёт/проверяет по SHA-256/512
  файлы (URL'ы и хэши зашиты в `install.sh`; Wisteria — с вашим jar, хэш только для
  предупреждения);
- создаст `~/.local/share/mc-framegen/` (можно `--home DIR`): Windows JRE с `nvngx.dll` из
  драйвера, GE-Proton 11-20, отдельный Wine-prefix с `libvkd3d-*.dll`, ANR/OptiScaler,
  Sundial, Wisteria;
- создаст отдельный `profile` в `INSTANCE/mc-framegen/` (свой `config`, `options.txt`,
  `mods` без Figura + Wisteria, `shaderpacks` с Sundial; большие каталоги `saves`,
  `resourcepacks`, `data`, `libraries`, `versions` — симлинки на базу);
- добавит `run.sh`, `config.env`, `fg-agent.jar`, маркер `.mc-framegen-install`.

Оригинальные `mods/`, `config/`, `options.txt`, миры и файлы XMCL (`assets`, `libraries`,
`versions`, JRE, настройки лаунчера) установщик не меняет. Повторный `install.sh` пересоздаёт
профиль и не трогает базу.

## Запуск

```bash
INSTANCE=~/.minecraftx/instances/VR_Sborka_Petryck
"$INSTANCE/mc-framegen/run.sh"                      # FG, мир по умолчанию
"$INSTANCE/mc-framegen/run.sh" --world TestWorld # FG, указанный мир
"$INSTANCE/mc-framegen/run.sh" --no-fg              # нативно Linux, без FG
"$INSTANCE/mc-framegen/run.sh" --vr                 # принудительно VR-режим (нативно, без FG)
```

Параметры: `--width`, `--height`, `--mem` (по умолчанию 8G), `--username` (офлайн-ник, можно
`--username` или env `MC_FG_USERNAME`). Авторизация **только офлайн**; для серверов не
используйте (см. ограничения). При обычном запуске из XMCL генерация кадров не включается.

VR определяется автоматически: флаг `--vr`, env `MC_FRAMEGEN_VR=1`, файл
`mc-framegen-vr.flag` в instance/profile, запущенные `vrserver`/`vrmonitor`/`vrdashboard`/
`steamvr` (включая `SteamVR/bin/linux64/vr*`). При VR запускается **оригинальная игра
нативно на Linux**, без Wine, агента и FG. Для отдельного VR-профиля ничего дополнительно не
нужно.

Fail-safe: если нет NVIDIA-драйвера/`nvngx.dll`, Wine, JRE, `OptiScaler.dll`, agent jar,
classpath/natives или профиля — `run.sh` пишет понятную причину в
`profile/logs/mc-framegen-launch.log` и запускает нативную игру без FG. Агент дополнительно
сам отказывается загружать OptiScaler при не-Windows/VR/отключении (`-Dmc.framegen.disable=true`)
и пишет причины в `profile/logs/mc-framegen-agent.log`; игра не должна падать из-за этого.

Логи:
- `profile/logs/latest.log` — лог Minecraft (FG-запуск);
- `profile/logs/mc-framegen-launch.log` — решения лаунчера (FG/VR/fallback);
- `profile/logs/mc-framegen-agent.log` — агент;
- `mc-framegen/optiscaler/OptiScaler.log`, `.../OptiScaler/custom/Apex Neural Rendering FG/dlssg/nr_fg-*.log`
  — ANR/OptiScaler (в логе nr_fg: `N generated evaluations, 0 generation errors`);
- `profile/logs/latest.log` по строкам `[SR frame rate]` — FPS/задержка/кадры (включено
  `log_frame_rate=true` в FG-конфиге).

## Удаление

```bash
./uninstall.sh --instance ~/.minecraftx/instances/VR_Sborka_Petryck
# удаляет INSTANCE/mc-framegen/ (только при наличии маркера .mc-framegen-install) и
# ~/.local/share/mc-framegen/ (если в нём есть маркер .mc-framegen-home; --home DIR),
# --keep-home оставляет runtime home.
```

Проверено на свежей копии: `install.sh` → `uninstall.sh` удаляет addon и runtime home;
оригинальные `mods/`, `config/`, `options.txt` и `instance.json` не изменяются (меняются
только игровые данные: логи, `saves/`, `usercache.json` и т.п. — как при обычной игре).

## Измерения

Полная методика и таблица — в [docs/BENCH.md](docs/BENCH.md). Кратко (GTX 1650, fullscreen
1920x1080, мир TestWorld, окно world 100..115 с, медианы по `[SR frame rate]`, GPU/VRAM
по `nvidia-smi`; `enableVsync:false`, `maxFps:200`, `inactivityFpsLimit:"minimized"`,
`upscale=true`/fsr1 1.7):

| Шаг | Шейдер | base FPS | out FPS | frame avg, мс | GPU % | VRAM МиБ | latency, мс | FG GPU, мс |
|---|---|---|---|---|---|---|---|---|
| 1 native Linux OpenGL | BSL 10.1.10 | 78.4 | 78.4 | 12.7 | 75 | 2612 | — | — |
| 1 native Linux OpenGL | Complementary | 79.2 | 79.2 | 12.65 | 81 | 2618 | — | — |
| 1 native Linux OpenGL | без шейдеров | 146.4 | 146.4 | 6.8 | 64 | 2843 | — | — |
| 1 native Linux OpenGL | Sundial Lite | 48.75 | 48.75 | 20.5 | 92 | 2946 | — | — |
| 2 Windows Java/GE-Proton OpenGL | BSL | 82.85 | 82.85 | 12.05 | 82 | 2136 | — | — |
| 2 Windows Java/GE-Proton OpenGL | Sundial | 52.2 | 52.2 | 19.2 | 96 | 2262 | — | — |
| 3 + Vulkan presentation | BSL | 77.3 | 77.3 | 12.95 | 81 | 2214 | — | — |
| 3 + Vulkan presentation | Sundial | 68.6 | 68.6 | 14.6 | 83 | 2257 | — | — |
| 4 + Reflex (VK) | BSL | 70.25 | 70.25 | 14.25 | 70 | 2039 | 27.45 | — |
| 4 + Reflex (VK) | Sundial | 46.65 | 46.65 | 21.45 | 88 | 2436 | 35.75 | — |
| 5 + Reflex + FG X2 | Sundial | 26.8 | 53.5 | 37.3 | 65 | 2651 | 38.9 | 6.44 |

Контрольный повтор native-кейсов: BSL 75.9, Complementary 80.85, без шейдеров 155.55,
Sundial 52.65 — разброс ±3–8%, т.е. ранние native-числа не были искажены фоном.
`s2/s3/s4`-строки «без шейдеров» получить не удалось: Nvidium под Wine падает
(`PersistentSparseAddressableBuffer`/`BufferArena`), поэтому 3 из 14 кейсов — timeout.

- **Почему старый baseline 53.5 ≠ 100 пользователя**: 53.5 — это Windows Java под
  GE-Proton + Vulkan presentation + Sundial + FSR (1117x602→1900x1025), а не нативный
  OpenGL. Нативный OpenGL без шейдеров — 146–156 (fullscreen 1920x1080), с BSL/Complementary
  — 76–81, с Sundial — 49–53. ~100 у пользователя, вероятно, другое окно/разрешение
  (`fullscreen:false` в оригинале) или сцена; в фиксированной сцене 1920x1080 оно не
  воспроизводится.
- **+18.6 мс vs 7.4 мс**: `frame avg` — интервал реальных кадров на render thread; при X2
  он ≈ 2×(1/out FPS) = 37.3 мс против 18.7 мс baseline, т.е. +18.6 мс — структурная цена
  X2 (половина кадров реальные), а не работа ANR. Сам ANR — 6.44 мс GPU в SR-регионе FG
  (`nr_fg`: per-generated 3.26, pair 4.56, out 0.25 мс; CPU evaluate <1 мс). Остальное —
  ожидания/пейсинг: `low-latency sleep` 23.7 мс, `cap` 37.2 мс (stabilize), `present gen`
  5.96 мс. Против того же Reflex-baseline `latency` 35.75→38.9 (+3.15 мс), но полная
  задержка до показа шире SR-метрики (`real shown` в старом логе ~66 мс).
- **VSync/лимиты**: в оригинале `enableVsync:false`, `maxFps:200`,
  `inactivityFpsLimit:"afk"` — последнее даёт потолок ровно 30 FPS при AFK (в замерах
  обходится `"minimized"`); `fullscreen:false` → в матрице `fullscreen:true` 1920x1080,
  окно в фокусе. Vulkan-логи: `presentMode=IMMEDIATE`. Все FPS ниже 200, `maxFps` не
  достигается, внешних лимитеров нет.
- Output FPS с FG выше Reflex-baseline (53.5 vs 46.65) только за счёт генерации при
  падении base вдвое; на GTX 1650 в этой сцене практического выигрыша нет.
- Артефакты: просмотрены скриншоты `docs/screenshots/fg-sundial*.png` — HUD/интерфейс
  отрисованы, синий индикатор присутствия FG в правом верхнем углу, явных артефактов на
  статичных кадрах не замечено; артефакты в движении систематически не проверялись.
- VR: авто-отключение проверено флагами `--vr` и тестовым процессом `vrserver` (см.
  `logs/verify-vr.out`, `logs/verify-install*.log`); запуск в реальном шлеме и наблюдение
  движений друга в VR **не проверялись**. Поскольку VR-режим запускает ту же оригинальную
  сборку (Vivecraft/VRCamera/Swing Sprint), движения друга должны работать как раньше, но
  это не подтверждено шлемом.

- **Скрытый запуск (HEADLESS-1)**: `tests/bench/run_hidden.sh` временным Lua-правилом
  Hyprland (`hyprctl eval`, в 0.57.2 `keyword` нет) ставит окно Minecraft на workspace 99 /
  HEADLESS-1 (1920x1080), не забирая фокус (проверено на FpsProbe и игре: активное окно
  пользователя не менялось). Скрытые кейсы: `h1` Reflex ON + FG X2 — 21.9/43.8 FPS,
  frame 45.7 мс, latency 48.0 мс, GPU 82%, VRAM 3037 МиБ; `h2` Reflex BOOST (FG off) —
  45.8 FPS, frame 21.85 мс, latency 36.25 мс, GPU 89%; `h3` Reflex ON, `maxFps:0`
  (MC клампит в 120) — 37.55 FPS, frame 26.65 мс, latency 43.25 мс, GPU 93%.
- **Reflex снижает FPS**: Sundial 68.6 → 46.65 (ON) → 45.8 (BOOST) FPS; сон 8.8–9.65 мс на
  кадр против 1.0 мс у BSL (77.3 → 70.5). Лимит FPS не виноват (`maxFps:200` → cap 5 мс;
  `maxFps:0` → 120/cap 8.3 мс, сон 14.55 мс, FPS ещё ниже); при FG off
  `stabilize_frame_rate` не действует. Причина — `vkLatencySleepNV` сериализует CPU/GPU.
  FG X2 требует Reflex (`NVIDIAReflexMode != OFF`), поэтому «FG без Reflex» недоступно.
- **Нативный Linux + ANR**: ANR-провайдер — только Windows PE (x86-64 DLL), Linux-сборки
  нет; `libnvidia-ngx-dlssg.so` ANR не подменяет, GTX 1650 DLSS-G аппаратно не умеет.
  Оценка обмена ~25 МиБ/реальный кадр (≈1.57 ГБ/с при 60 FPS; наивная копия 4.5 мс), но
  нужен GPU-readback, синхронизация Linux↔Wine и Windows-мост/Vulkan-контекст — это
  многодневный проект, не минимальный этап. Ветка остановлена; рабочий путь — текущий
  (Windows Java + Proton + Vulkan presentation + OptiScaler/ANR).

## Ограничения и известные проблемы

- **Figura** исключена из FG-профиля (переносится только в `profile/`, в базе остаётся):
  под GE-Proton 11-20 (Wine 11.0) JDK 21 падает в `HttpClient`/AF_UNIX
  (`NullPointerException` в `sun.nio.ch.UnixDomainSockets.localAddress`) при инициализации
  Figura; в нативном VR/обычном запуске Figura остаётся и работает. Это ограничение
  Wine/Java, не FG.
- Нужен шейдерпак с интерфейсом SuperResolution (иначе SR выключает FG). Sundial Lite
  ставится в FG-профиль; заменить его можно, положив другой совместимый пак в
  `profile/shaderpacks` и прописав `shaderPack=` в `profile/config/iris.properties`.
- Только офлайн-аутентификация; онлайн-серверы, Realms и т.п. не поддерживаются (и тесты на
  серверах не проводились). Не используйте это на публичных серверах.
- Только Linux x86_64 + NVIDIA (проверено на GTX 1650, драйвер 620.85.02). Другие GPU/ОС/
  драйверы не тестировались; установщик откажется работать без NVIDIA.
- Windows-версия Java под GE-Proton; другие версии Java/Proton/ANR/SR/Wisteria могут не
  подойти. Пины версий/хэшей — в `install.sh`.
- FG-профиль использует отдельный Wine-prefix; libvkd3d-*.dll скопированы из GE-Proton
  (нужны из-за встроенного wined3d). При смене GE-Proton/Python/скриптов переустановите.
- Update-проверки/форматы metadata модов, ошибки Iris-шейдеров в оригинале (BIOME_*_CAVES)
  остаются как были и к FG не относятся.
- Нет публикации в GitHub; репозиторий подготовлен локально (см. `docs/`).

## Лицензии

- Собственный код проекта (скрипты, java-агент, документация) — **GPL-3.0-or-later**,
  полный текст в `LICENSE`.
- Сторонние проекты и их лицензии — в `THIRD-PARTY-NOTICES.md`: SuperResolution — GPL-3.0
  (нативные библиотеки — LGPL-3.0); Wisteria — GPL-3.0-or-later; OptiScaler — GPL-3.0;
  ANR — лицензия в репозитории не указана (бинарники не распространяются, только загрузка
  скриптом с официального релиза); NVIDIA Streamline/NGX/DLSS — проприетарные (скачиваются
  официально); lsfg-vk — требует купленный Lossless Scaling (Lossless.dll не
  распространяется).

## Структура

- `install.sh`, `uninstall.sh` — установка/удаление.
- `scripts/` — `common.sh`, `prepare_game.py`, `install_profile.py`, `build_wisteria.sh`.
- `files/run.sh`, `files/configs/` — шаблон лаунчера и FG-конфиг SR.
- `agent/` — исходники и `fg-agent.jar` (собственный java-агент).
- `src/` — экспериментальные скрипты/пробы (`src/launch/`, `src/configs/`, `src/agent/`,
  `src/probes/`); клоны upstream в репозиторий не входят и после экспериментов удалены.
- `docs/` — `REPORT.md`, `STRUCTURE.md`, `screenshots/`.
- `tests/` — минимальный тест ANR (`fg-harness/`, smoke-тесты; бинарники/ANR-копии не в git).
- `LICENSE`, `THIRD-PARTY-NOTICES.md` — лицензия и атрибуция.
- `downloads/`, `build/`, `logs/`, `wineprefix*/` — не в git (см. `.gitignore`); тяжёлые
  `downloads/`, `build/`, `wineprefix*/` после экспериментов удалены.

Публикация не выполнялась; перед публикацией проверьте, что в коммит не попали бинарники
Minecraft/NVIDIA/ANR/Wisteria/Lossless.
