# Матрица замеров производительности (GTX 1650)

Замеры по запросу пользователя: найти, почему «без FG» было ~53.5 FPS в отчёте при
~100 FPS у пользователя, и разложить по шагам native Linux → Windows Java/Proton OpenGL →
Vulkan presentation → Reflex → FG X2, с шейдерами BSL / Sundial Lite / без шейдеров.

## Условия

- ПК: Ryzen 7 5700X, 16 ГБ RAM, NVIDIA GTX 1650 4 ГБ (драйвер 620.85.02), CachyOS,
  Hyprland Wayland, монитор 1920x1080 200 Гц.
- Копия для замеров: `~/.minecraftx/instances/VR_Sborka_Petryck_FG_meas` (оригинал не
  изменялся; копия удалена 2026-12-29 по решению пользователя), add-on установлен в
  `mc-framegen/`, runtime home — `~/Projects/mc-framegen/build/meas-home` (удалён).
- Мир: копия мира `TestWorld` из снапшота `build/bench/world-snapshot`, восстанавливается
  перед каждым кейсом (reflink).
- Игра: **fullscreen 1920x1080**, окно в фокусе; `enableVsync:false`, `maxFps:200`,
  `inactivityFpsLimit:"minimized"` (в оригинале `"afk"` — это даёт жёсткий потолок 30 FPS
  при простое, проверено), `renderDistance:12`, `simulationDistance:8`, `pauseOnLostFocus:true`.
  SR: `upscale=true`, `upscale_ratio=1.7`, `upscale_algo=fsr1`, `log_frame_rate=true`.
  Шейдеры: BSL 10.1.10 / Sundial Lite 1.3.0 / Complementary Unbound r5.10.1 / выключены
  (`enableShaders=false`).
- Сэмпл: окно `world 100..115 s` (после прогрева; см. ниже про worldgen), медианы строк
  `[SR frame rate]`, GPU% и VRAM — по `nvidia-smi` (опрос 0.5 с). 15 с прогрева/окна —
  `BENCH_WARM=100 BENCH_WINDOW=15`.
- `base` = FPS отрисованных (реальных) кадров, `out` = показанных кадров, `gen` = сгенерированных,
  `frame` = интервал реального кадра на render thread, `fmax` = максимальный интервал в окне,
  `latency` = отчёт low-latency (Reflex) от начала кадра до конца GPU-работы, `FG GPU` =
  регион `frame generation` в `SR GPU per frame`.
- Сырые данные: `logs/bench/<case>/` (`latest.log`, `gpu.log`, `meta.json`, `launch.out`,
  конфиги), итог: `python3 tests/bench/summary.py logs/bench/s* --age-from 100 --age-to 115`.

## Результаты (матрица)

| Кейс | base FPS | out FPS | gen | frame avg, мс | fmax, мс | GPU % | VRAM МиБ | latency, мс | FG GPU, мс |
|---|---|---|---|---|---|---|---|---|---|
| s1 native OpenGL + BSL | 78.40 | 78.40 | 0 | 12.70 | 61.60 | 75 | 2612 | — | — |
| s1 native OpenGL + Complementary | 79.15 | 79.15 | 0 | 12.65 | 58.10 | 81 | 2618 | — | — |
| s1 native OpenGL, без шейдеров | 146.40 | 146.40 | 0 | 6.80 | 42.90 | 64 | 2843 | — | — |
| s1 native OpenGL + Sundial Lite | 48.75 | 48.75 | 0 | 20.50 | 61.15 | 92 | 2946 | — | — |
| s2 Windows Java/GE-Proton OpenGL + BSL | 82.85 | 82.85 | 0 | 12.05 | 55.10 | 82 | 2136 | — | — |
| s2 Windows Java/GE-Proton OpenGL + Sundial | 52.20 | 52.20 | 0 | 19.20 | 52.40 | 96 | 2262 | — | — |
| s3 Windows Vulkan presentation + BSL | 77.30 | 77.30 | 0 | 12.95 | 55.15 | 81 | 2214 | — | — |
| s3 Windows Vulkan presentation + Sundial | 68.60 | 68.60 | 0 | 14.60 | 62.05 | 83 | 2257 | — | — |
| s4 + Reflex (VK), BSL | 70.25 | 70.25 | 0 | 14.25 | 57.95 | 70 | 2039 | 27.45 | — |
| s4 + Reflex (VK), Sundial | 46.65 | 46.65 | 0 | 21.45 | 54.30 | 88 | 2436 | 35.75 | — |
| s5 + Reflex + FG X2, Sundial | 26.80 | 53.50 | 26.80 | 37.30 | 71.45 | 65 | 2651 | 38.90 | 6.44 |

- `s4` и `s5`: `low-latency sleep` медиана 0.90 / 8.80 / 23.70 мс соответственно (s4 BSL,
  s4 Sundial, s5); `present real` 0.39/0.42/0.60 мс; `present gen` в s5 — 5.96 мс;
  `low-latency cap` в s5 — 37.2 мс (stabilize_frame_rate=true).
- `s5` `nr_fg`: `2X (6600 generated evaluations, 0 generation errors)` за ~265 с; в 10-с
  окнах `pacing: 333–335 real frames/10 s, interval median 37.0–37.1 ms, p99 41–48 ms, 0 spikes`;
  ANR GPU medians: frame in 0.061 мс, pair 4.563 мс, per-generated 3.258 мс, out 0.246 мс;
  evaluate CPU p99 0.5–0.83 мс.
- **Не измерены (timeout, краш Nvidium под Wine):** `s2-win-opengl-none`, `s3-win-vk-none`,
  `s4-win-vk-reflex-none`. Nvidium активен только без шейдеров; под Wine он падает в
  `PersistentSparseAddressableBuffer`/`BufferArena` (исключено из FG-профиля только Figura).
  Поэтому «без шейдеров» на Windows в этой связке измерить не удалось; native-строка
  (146.40) — валидная.

## Где «потерялись» 100 FPS (53.5 в старом отчёте)

Старое число 53.5 — это **не нативный OpenGL сборки**, а Windows Java под GE-Proton +
Vulkan presentation + Sundial Lite + FSR-апскейл (1117x602→1900x1025), окно 1900x1025,
в мире с активной генерацией VSS/Voxy (см. `logs/baseline-stats-sundial.txt`). В нём
смешаны: тяжёлый шейдер Sundial (в native OpenGL он даёт 48.75 FPS), Vulkan-презентация
через Proton (в контролируемой матрице Windows VK даже немного быстрее native OpenGL на
BSL: 77.3 против 78.4 — разница в пределах шума), FSR и фоновая нагрузка.

- У пользователя ~100 FPS «без FG» соответствует, судя по всему, **нативному Linux
  OpenGL без шейдеров** (он сам выключил шейдеры в оригинале 29.12 в 00:59; до этого стоял
  Complementary). В матрице native OpenGL без шейдеров даёт **146.4 FPS**, а в контроле
  **155.55 FPS** при fullscreen 1920x1080. В раннем windowed-прогоне до перехода на
  fullscreen было ~100 FPS (945x1025, окно делило рабочее пространство с kitty); его
  каталоги перезаписаны вторым прогоном, поэтому это только журнальная запись. Точное
  совпадение с «~100» зависит от разрешения/окна, сцены/погоды и фоновых приложений;
  для воспроизведения нужно знать окно/разрешение и шейдер пользователя. В оригинале
  `fullscreen:false`, а `enableShaders` пользователь сам выключил 2026-12-29 в 00:59
  (до этого был Complementary).
- С шейдерами native OpenGL: BSL 78.4, Complementary 79.15, Sundial 48.75 FPS. Если
  пользовательские ~100 были с шейдерами, это другая сцена/разрешение/задний фон — в
  фиксированной сцене 1920x1080 такого нет.
- Контрольный повтор native-кейсов под текущим фоном (см. раздел ниже) показывает,
  насколько ранние native-числа зависели от фона.

## Про «+18.6 мс» и «ANR ~7.4 мс»

- `frame avg` — это **интервал между реальными кадрами на render thread**. При X2 и
  включённой стабилизации SR выпускает один реальный кадр на два выходных, поэтому
  `frame` ≈ 2 × (1/out FPS) = 2 × 18.7 = 37.3 мс. Разница с baseline 18.7 мс ≈ 18.6 мс —
  это **структурная цена X2 при том же выходном FPS** (половина реальных кадров), а не
  время счёта ANR.
- ANR при этом считает один кадр за ~6.4–7.4 мс GPU (регион `frame generation` в SR
  `SR GPU per frame: frame generation 6.44`; собственные метрики `nr_fg`: pair 4.56 мс,
  per-generated 3.26 мс, out 0.25 мс; evaluate CPU < 1 мс). Это лишь часть 37-мс интервала
  и она не «добавляется» к 18.6 мс: ANR успевает внутри окна реального кадра.
- Основную часть 37.3 мс занимают ожидания и пейсинг: `low-latency sleep` 23.7–28.1 мс,
  `low-latency cap` 37.2 мс (stabilize), `present gen` 5.96–23.7 мс (ожидание презентации
  сгенерированных кадров), сам рендер и т.п.
- Сравнение с честным baseline с тем же Reflex (s4 Sundial): `latency` 35.75 мс без FG
  против 38.90 мс с FG (+3.15 мс); `frame` 21.45 → 37.30 мс — это снова не «+18.6 мс
  задержки», а удвоение интервала реального кадра. Замеренный SR `latency` — это время
  от начала кадра до конца GPU-работы по отчёту драйвера, а не полная задержка до глаз;
  «real shown after render» в старом логе был ~66 мс, поэтому реальная задержка вывода
  может быть больше; разные метрики нельзя смешивать.
- Без стабилизации (старый `fg-nostabilize`, не в матрице): base 29.9 / out 59.5, frame
  33.5 мс, latency 33.8 мс, `present gen` 8.68 мс, `low-latency sleep` 24.3 мс, cap 10 мс —
  выходной FPS чуть выше, задержка остаётся ~34 мс.

## VSync и лимиты FPS

- В оригинальной сборке: `enableVsync:false`, `maxFps:200`, `inactivityFpsLimit:"afk"`
  (ограничение 30 FPS в AFK!), `fullscreen:false`, `pauseOnLostFocus:true`.
- В матрице: `enableVsync:false`, `maxFps:200`, `inactivityFpsLimit:"minimized"`,
  `fullscreen:true` 1920x1080; окно в фокусе (в кейсах, где это проверялось, `hyprctl` —
  Minecraft, fullscreen 2). Это убирает 30-FPS AFK-потолок, который иначе даёт ровно
  30.0 FPS (33.3 мс) и ранее уже ловился в замерах.
- В логах Vulkan-кейсов: `presentMode=IMMEDIATE` (vsync выключен), для FG — 5 images.
- Все измеренные FPS (кроме native none 146.4) < 200, т.е. `maxFps` не достигается; внешних
  лимитеров (mangohud/gamescope) не запускалось. Для OpenGL vsync = GLFW swap interval по
  `options.txt` (`enableVsync:false`); прямых признаков VSync-квантования (60/200) в frame
  time нет.

## Ограничения матрицы

- Один мир/сцена и один временной срез; погода/время суток и фоновая GPU-нагрузка влияли
  на числа (ранние s1 — при открытых браузере/записи экрана). Поэтому сравнивать строки
  между группами следует с оговоркой; для строгого A/B нужен закрытый фон.
- 3 из 14 кейсов недоступны из-за краша Nvidium под Wine (см. выше).
- Замеры FPS — по SR-логу, а не по счётчику F3; счётчик показывает реальные кадры, а SR
  `shown` — показанные (с генерацией).
- VR/шлем, Windows-нативно, другие GPU/ОС не проверялись.

## Контрольный повтор native OpenGL (под текущим фоном)

Актуально на 2026-12-29 01:21–01:31; фон: Discord, gpu-screen-recorder, rustmusic
(27% GPU, 654 МиБ на момент старта). Команда: `logs/bench-recheck.out`, кейсы
`logs/bench/s1r-native-*`.

| Кейс | base FPS | frame avg, мс | GPU % | VRAM МиБ |
|---|---|---|---|---|
| s1r-native-bsl | 75.90 | 13.20 | 77 | 2458 |
| s1r-native-complementary | 80.85 | 12.35 | 80 | 2411 |
| s1r-native-none | 155.55 | 6.45 | 52 | 3666 |
| s1r-native-sundial | 52.65 | 19.00 | 96 | 2707 |

Повтор отличается от первого прогона на ±3–8% (BSL 78.4→75.9, Complementary 79.15→80.85,
Sundial 48.75→52.65, none 146.4→155.55): заметного систематического «фонового» эффекта нет,
кроме разброса сцены/прогрева. Значит, разрыв с «~100 FPS» пользователя не объясняется
моим фоном; вероятнее другое окно/разрешение, другая сцена/позиция или версия настроек.
Число 53.5 из старого отчёта воспроизводится как «Windows+Proton+Vulkan+Sundial», а не как
нативный baseline; native OpenGL с Sundial даёт 48.75–52.65, с BSL/Complementary — 76–81,
без шейдеров — 146–156.

## Скрытый запуск (HEADLESS-1) и Reflex (2026-12-29 02:00–02:08)

Цель: проверить, что замеры можно делать на отдельном Hyprland-мониторе HEADLESS-1
(1920x1080@200, scale 1) без показа окна пользователю и без перехвата фокуса, а также
разобраться, почему Reflex снижает FPS.

Как устроено: `tests/bench/run_hidden.sh` через `hyprctl eval` (в Hyprland 0.57.2
`hyprctl keyword` не поддерживается) добавляет временное Lua-правило
`hl.window_rule({ name = "mc-framegen-game", match = { title = "^Minecraft.*" },
workspace = "99 silent", monitor = "HEADLESS-1 silent", no_initial_focus = true,
tile = true })`, запускает игру и опрашивает `hyprctl clients`/`activewindow` и `nvidia-smi`,
после прогона правило выключается. Конфиг Hyprland не менялся. Правило предварительно
проверено на GLFW-окне `tests/fpsprobe/FpsProbe.java`: окно ушло на workspace 99/monitor 1
(HEADLESS-1), рендер шёл на NVIDIA GTX 1650 с 10–13 тыс. FPS, пользовательский фокус не
менялся. В h2/h3 окно Minecraft также оказалось на ws99/monitor 1, активное окно
пользователя (firefox) не менялось.

Оговорка: `hyprctl clients` в h1–h3 показывает размер окна игры `[945,1025]` (не
полноэкранное на HEADLESS-1), хотя SR пишет рендер `fsr1 1129x635 -> 1920x1080`. Т.е.
рендер действительно 1920x1080, но скрытые запуски не полностью идентичны видимым
fullscreen-кейсам; они использованы для проверки механизма и Reflex-гипотез.

| Кейс (Sundial, Win, Vulkan) | base | out | gen | frame avg | sleep | latency | GPU % | VRAM МиБ |
|---|---|---|---|---|---|---|---|---|
| h1 hidden: Reflex ON + FG X2 | 21.90 | 43.80 | 21.90 | 45.70 | 26.10 | 48.00 | 82 | 3037 |
| h2 hidden: Reflex BOOST, FG off, maxFps 200 | 45.80 | 45.80 | 0 | 21.85 | 9.65 | 36.25 | 89 | 2675 |
| h3 hidden: Reflex ON, FG off, `maxFps:0` (MC клампит в 120) | 37.55 | 37.55 | 0 | 26.65 | 14.55 | 43.25 | 93 | 2644 |

Выводы по Reflex:

- s3 (без Reflex) 68.6 → s4 (Reflex ON) 46.65 FPS на Sundial (−32%); BOOST (h2) 45.8 —
  практически то же. Сон на кадр: 8.8 мс (ON) / 9.65 мс (BOOST) / 1.0 мс у BSL, где
  падение всего 77.3 → 70.5 (−9%). Чем сильнее GPU-bound сцена (Sundial 88–96%), тем
  больше цена Reflex.
- Лимит FPS не при чём: `maxFps:200` даёт кап 5.0 мс при сне 8.8–9.65 мс; при `maxFps:0`
  (Minecraft 1.21.11 превращает 0 в 120 → cap 8.3 мс) сон 14.55 мс, FPS ещё ниже.
  В коде при FG off `stabilizesFrameRate()` = false (нужен FG+Reflex), поэтому
  `stabilize_frame_rate=true` на s4/h2/h3 не влияет.
- Механизм: `NVIDIAReflexVulkanProvider.refresh()` включает `VulkanLowLatency.setSleepMode`
  → на каждом кадре `vkLatencySleepNV`, который ждёт готовности GPU/очереди до старта
  симуляции; CPU и GPU перестают конвейеризоваться. На GPU-bound сцене это +9 мс простоя
  на кадр и −22 FPS. BOOST ≈ ON. Это плата за низкую задержку (latency 35.75 мс с Reflex
  против отсутствия отчёта без него); для FG X2 Reflex обязателен (Wisteria требует
  NVIDIAReflexMode != OFF и группу NV_REFLEX), поэтому «FG без Reflex» недоступен.
- h1 (FG hidden) 21.9/43.8 против s5 26.8/53.4 — разброс сцены/фона (GPU 82% против 64%),
  а не деградация механизма.

## Нативная игра + ANR: минимальная проверка (ветка B)

- ANR-провайдер `.../dlssg/nvngx_dlssg.dll` — `PE32+ executable (DLL), x86-64, 8 sections`;
  ELF/Linux-библиотеки в пакете ANR нет. README ANR: Windows 10/11 и Linux (Steam Deck)
  через Proton, игра должна быть D3D12 или Vulkan с DLSS-G. Нативный Linux JVM не может
  загрузить PE-DLL; SR на Linux использует `libnvidia-ngx-dlssg.so` (NVIDIA DLSS-G), но
  ANR его не подменяет, а на GTX 1650 аппаратный DLSS-G не поддерживается.
- Оценка обмена (эксперимент с копированием не делался дальше бенча памяти): 1080p
  RGBA8 8.29 МиБ + depth D32 8.29 МиБ + motion RG16F 8.29 МиБ ≈ 25 МиБ на реальный кадр;
  при 60 FPS это ≈1.57 ГБ/с. Наивный `bytearray[:]` 25 МиБ в одном потоке на этом ПК —
  4.5 мс (5.8 ГБ/с, с аллокацией; без аллокации быстрее). Т.е. сама RAM-копия не
  приговор, но для реального обмена нужны: GPU→CPU readback (если не zero-copy shared
  memory), синхронизация Linux↔Wine-процессов, Windows-DLL-мост к ANR и обратная
  презентация сгенерированных кадров, плюс Vulkan/D3D12-контекст DLSS-G для ANR. Это
  отдельный многодневный проект (порт/процесс-мост), а не «≤1 этап». Ветка остановлена:
  без Linux-сборки ANR и без исходников FG-провайдера нативный путь нереализуем разумными
  усилиями; рабочий путь — Windows Java + Proton + Vulkan presentation + OptiScaler/ANR.
