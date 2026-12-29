# Отчёт этапов 1–3: генерация кадров в VR_Sborka_Petryck (GTX 1650, CachyOS)

Дата: 2026-12-28. Автор: исследовательская сессия. Статус: **этап 4 выполнен: прототип
работает, install/uninstall проверены; итоги и замеры — в разделе 10.** Разделы 1–8 ниже
фиксируют состояние на момент этапа 3 (решения пользователя получены в 19:05, см. раздел 10).
Оригинальная сборка, миры и общие файлы XMCL не изменялись; все артефакты — в
`~/Projects/mc-framegen/`.

## 1. Итог в двух абзацах

Сборка — **VR-сборка**: Vivecraft 1.21.11-1.3.19-fabric, VRCamera и VR Swing Sprint. Её VR-часть
нельзя удалять, а генерация кадров должна быть необязательной, по умолчанию выключенной и
недоступной в VR. Нативный Linux-путь к ANR невозможен: ANR — Windows PE DLL, а Minecraft Java
рендерит через OpenGL и DLSS-G не вызывает. Однако **ANR FG через Windows-версию Java под Wine
выглядит технически реализуемым**: уже проверено, что Temurin Windows JRE 21 запускается под
Wine 11.23, получает OpenGL 4.5 NVIDIA 620.85.02 с `GL_EXT_memory_object_win32`/
`GL_EXT_semaphore_win32` и Vulkan 1.4 с `VK_KHR_external_memory_win32`/
`VK_KHR_external_semaphore_win32` и `VK_NV_low_latency2`. Это именно те возможности, на которые
опираются SuperResolution (Win32-интероп OpenGL↔Vulkan) и Reflex. Форк SR для передачи
кадра/глубины/motion vectors **не требуется**: в SR 0.9.3 уже есть каркас FG и Vulkan-презентация
для 1.21.11, а компаньон-мод Wisteria даёт DLSS-G бэкенды (raw NGX и Streamline), которые
отправляют color/depth/motion/HUDless в DLSS-G.

Главная новая проблема: `java.exe`/`javaw.exe` импортируют только `KERNEL32.dll`, `jli.dll`,
`VCRUNTIME140.dll` и CRT — **ни `dxgi.dll`, ни `winmm.dll`, ни `version.dll`**. Поэтому
ANR-прокси (dxgi/winmm) сам в процесс Java не загрузится; нужна инъекция OptiScaler (простейший
кандидат — javaagent, который в `premain` делает `System.load` для DLL OptiScaler; нативный
компилятор для этого не нужен, но способ надо проверить). Пока **не доказано**, что ANR реально
получает кадры — это первый шаг этапа 4, после решения. Если путь A не подтвердится на
минимальном тесте, запасной вариант — `lsfg-vk + Zink` (нужен купленный Lossless Scaling,
только с согласия).

## 2. Диагностика

### 2.1 Железо, ОС, сессия

- CachyOS (rolling), kernel `7.4.0-6-cachyos`, Ryzen 7 5700X, 15 ГБ RAM.
- GPU: NVIDIA GTX 1650 (TU117, 4 ГБ), драйвер **620.85.02** (open kernel modules), 620.85.02-2 в
  `nvidia-utils`, `lib32-nvidia-utils` 620.85.02-1, Mesa 26.3.3-1, `vulkan-icd-loader` 1.4.370.0.
- Сессия: Hyprland, **Wayland** (`XDG_SESSION_TYPE=wayland`, `WAYLAND_DISPLAY=wayland-1`),
  XWayland `DISPLAY=:0`; в окружении стоит `EGL_PLATFORM=wayland`. Проверено: с
  `XDG_RUNTIME_DIR=/run/user/1000 DISPLAY=:0` GLX-проба видит GTX 1650 и OpenGL 4.6.0 NVIDIA
  620.85.02.
- Установлены Wine 11.23-1.1 и Steam; **Proton не установлен** (в `steamapps/common` только
  SteamLinuxRuntime/SteamVR и игры). SteamVR установлен (`~/.steam/steam/steamapps/common/SteamVR`).
- MangoHud, gamescope, grim/scrot, vulkaninfo не установлены.

### 2.2 Лаунчер и сборка

- XMCL запускает `/home/user/.minecraftx/instances/VR_Sborka_Petryck` с Linux-версией
  Temurin JRE 21.0.13+9 и `natives-linux` из общих `libraries`. Общие каталоги XMCL:
  `assets/`, `libraries/`, `versions/`, `jre/` (Temurin 8/17/21, только Linux), `meta/`,
  `modpacks/`, конфиг `~/.config/xmcl`.
- `instance.json`: Minecraft **1.21.11**, Fabric Loader **0.20.1**, версия
  `1.21.11-fabric0.20.1`, mainClass `net.fabricmc.loader.impl.launch.knot.KnotClient`.
  Vanilla 1.21.11: mainClass `net.minecraft.client.main.Main`, LWJGL 3.3.3, 107 libraries.
- В экземпляре 54 jar в `mods/`. **VR**: `vivecraft-1.21.11-1.3.19-fabric.jar` (fabric id vivecraft),
  `vrcamera-2.2.4+1.21.11.jar`, `vss-fabric-1.21.11-1.1.3.jar` (VR Swing Sprint — бег
  размахом рук). **Графика**: `super_resolution-fabric-1.21.11-0.9.3-alpha.2+opengl.jar`,
  Sodium 0.8.12, Iris 1.10.8 (включён BSL 10.1.10), Nvidium 0.4.3-beta13, Voxy 0.2.16-beta,
  NoFigura и др.
- В логе прошлого запуска: `OpenGL Vendor: NVIDIA Corporation`, `GTX 1650/PCIe/SSE2`,
  `OpenGL 4.6.0 NVIDIA 620.85.02`, Java 21.0.13. Была одна авария 15:57 (mixin-ошибка SR
  `Redirector cancelDepthClear` — несовпадение версии/инжекта); текущий запуск в 16:14 грузит SR
  нормально — SR в конфиге `super_resolution:off` по FG.
- Симлинки экземпляра: `libraries -> ~/.minecraftx/libraries`,
  `versions -> ~/.minecraftx/versions`. Важно для копии: их нельзя оставлять ссылками на оригинал
  (или общие каталоги использовать только на чтение).

### 2.3 SuperResolution (что уже есть)

Установленный jar: `0.9.3-alpha.2+opengl`, GPL-3.0, MC `~1.21.11`, Java ≥21. Внутри есть
Windows- и Linux-нативные библиотеки (SR, FSR, NGX, Streamline/Win64, XeSS/Win64; FSR4 — Win64),
а также классы каркаса генерации кадров, low-latency (Reflex), NGX и Streamline.

Текущий `config/super_resolution/config.toml` (снимок исходного состояния удалён из
репозитория 2026-12-29 по решению пользователя):
апскейл FSR1 (ratio 1.7), презентация **OPENGL**, `skip_init_vulkan = true`,
`[frame_generation] provider = "superresolution:off"`,
`[low_latency] backend = "none"`, `[optiscaler] enabled = false`.

Ключевые факты из исходников (ветка `dev`, commit `99567a9`):

- Презентация Vulkan поддерживается для MC 1.21.11 (`>=1.21.11 && <26.2`), а Streamline
  включается только при `Vulkan presentation + Windows + mayUseStreamline`.
- Каркас FG: `FrameGenerationMode` = OFF/AUTO/X2..X6; конкретные DLSS-G бэкенды регистрируются
  **отдельным модом Wisteria** (`wisteria:ngx`, `wisteria:streamline`), а не SR.
- Windows-нативные `SuperResolutionNGX`, `SuperResolutionStreamline` уже в jar; Linux-вариант
  опционально ищет `libnvidia-ngx-dlssg.so`, но в jar его нет (в логе была строка
  `Failed to extract optional dependency lib/libnvidia-ngx-dlssg.so: resource not found`).
- `Wisteria` в сборке **не установлен**.

### 2.4 Wisteria (собранные из исходников факты)

- Репозиторий `IReallyWantToSleep/Wisteria`, GPL-3.0-or-later, версия `0.1.0-alpha.1`,
  требует SR ≥ `0.9.3-alpha.1`, релизов нет — только сборка из исходников
  (`./gradlew :wisteria-fabric:build` из репозитория SR с submodule `modules/wisteria`).
- Два бэкенда DLSS-G:
  - `wisteria:ngx` — «Cross-platform raw NVNGX DLSS-G, the backend that makes frame generation
    work on Linux», priority 100, требует Reflex (`NV_REFLEX`, режим не OFF);
  - `wisteria:streamline` — Windows-only, priority 200, использует NVIDIA Streamline
    (2.14.16; скрипт `download_streamline.py` качает `streamline-sdk-v2.14.16.zip` с
    официального `NVIDIA-RTX/Streamline`), также требует Reflex.
- NGX-адаптер Wisteria вызывает `NgxVulkan.evaluateDLSSFG/createDLSSFG` и подаёт Vulkan-текстуры
  color, depth, motion vectors, HUDless; Streamline-адаптер использует `slDLSSGSetOptions`/
  `slDLSSGGetState` через `sl.interposer.dll` (разрешение на Windows).
- Оба бэкенда требуют включённого Reflex. Под Wine REFLEX через Vulkan возможен:
  `VK_NV_low_latency2` присутствует.

### 2.5 ANR и OptiScaler

- ANR `apex-compute/ANR`, «Apex Neural Rendering», **лицензия в репозитории не указана**.
  Последний релиз `FG-V.B20` (2026-11-19): `anr-fg-V.B20-full.zip` (11,7 МБ),
  `anr-fg-V.B20-addon.zip`, `nr-record-1.2-{linux,windows}`, SHA256.
  Установка — `install.sh <папка игры>` (Linux/Proton) или `install.cmd`, затем запуск с
  `WINEDLLOVERRIDES="dxgi=n,b"` (для Vulkan-игр — `winmm=n,b`).
  Заявлена поддержка Windows 10/11 и Linux/SteamOS с Proton; GPU: NVIDIA RTX 20/30/40/50 и
  **GTX 16 серии**, AMD RX 5000–9000, Steam Deck, Intel Arc.
- Устройство: `anr-fg-full` содержит **свой OptiScaler** (`dxgi.dll`, `OptiScaler.ini`,
  `OptiScaler/custom/Apex Neural Rendering FG/dlssg/nvngx_dlssg.dll`, `nr_fg.ini`, ядра
  `pack.nrx`). `install.sh` определяет, какой прокси ставить (`winmm.dll` для Vulkan-only,
  иначе `dxgi.dll`), делает бэкап, пишет `nr_fg_install.json`.
- `OptiScaler.ini`: `[FrameGen] FGInput=nvngxfg`, `FGOutput=auto`, `Enabled=auto`,
  `FGNvngxReplacement=Apex Neural Rendering FG`; ANR подменяет `nvngx_dlssg.dll` в
  `custom/Apex Neural Rendering FG/dlssg/`. В игре надо включить DLSS Frame Generation — тогда
  ANR встаёт на его место. Логи: `nr_fg-*.log` и `OptiScaler.log` (в папке OptiScaler/custom).
- Подтверждено кодом OptiScaler (GPL-3.0, v0.9.5): хуки `LoadLibrary`/`GetModuleHandleA` для
  `nvngx_dlssg.dll` возвращают модуль OptiScaler; `custom/<name>/dlssg/nvngx_dlssg.dll`
  должен экспортировать `NVSDK_NGX_D3D12_Init` / `NVSDK_NGX_VULKAN_Init`. ANR-овская
  `nvngx_dlssg.dll` экспортирует `NRFG_PresentationControl` и
  `NVSDK_NGX_{D3D12,VULKAN}_{Init,CreateFeature,EvaluateFeature,GetFeatureRequirements,...}`.
  Комментарий в `Nvngx_Custom.cpp`: у ANR свой Vulkan-лоадер `anr-vkloader.dll` (рядом с DLL
  или в `%TEMP%`), без vkd3d-proton он генерирует на собственном Vulkan-устройстве.
- ANR issue #82: «FG only works through the game's DLSS-G input» — открыт. Значит путь Wisteria
  (которая и вызывает DLSS-G) — правильный; иных входов нет.
- ANR #89 (GTX 1660 Ti, CachyOS, Proton/D3D12) — 0 ошибок; #78 (GTX 1660 Ti, Windows) —
  ANR в 2,85–3,27 раза быстрее FSR 3.1.6 FG. Это подтверждает поддержку GTX 16-й серии и работу
  под Proton, но **не** наш Java+OpenGL случай.
- OptiScaler `master`, GPL-3.0, релиз v0.9.5 (2026-11-16); nightly-тег существует, но в API
  релиза ассетов нет (сборка nightly — отдельный вопрос, full-пакет ANR уже содержит
  OptiScaler).

### 2.6 Проверка Windows-Java под Wine (эксперимент, не изменяющий систему)

Отдельный `WINEPREFIX=~/Projects/mc-framegen/wineprefix`, официальный Temurin Windows JRE
21.0.13.1+2 (`downloads/windows-jre21.zip`), Wine 11.23:

- `wine javaw.exe -version` → OpenJDK 21.0.13.1 LTS (Temurin). В stderr безвредные сообщения
  MESA-EGL (`pci id ... driver (null)`, `egl: failed to create dri2 screen`) — GL-контекст при
  этом создаётся через NVIDIA (см. ниже).
- Проба LWJGL 3.3.3 (Windows natives, `src/probes/Probe.java`, `VkProbe.java`):
  - `os.name=Windows 10`, GLFW-окно создаётся;
  - `GL_VENDOR=NVIDIA Corporation`, `GL_RENDERER=NVIDIA GeForce GTX 1650`,
    `GL_VERSION=4.5.0 NVIDIA 620.85.02` (Wine даёт 4.5, не 4.6 — для SR это надо проверить, но
    требуется 4.3+ с расширениями);
  - `GL_EXT_memory_object=true`, `GL_EXT_memory_object_win32=true`, `GL_EXT_semaphore=true`,
    `GL_EXT_semaphore_win32=true` (fd-вариантов нет);
  - Vulkan: `vkCreateInstance=0`, 1 устройство `NVIDIA GeForce GTX 1650`, API 1.4;
    есть `VK_KHR_external_memory_win32`, `VK_KHR_external_semaphore_win32`,
    `VK_EXT_external_memory_host`, `VK_NV_low_latency`, `VK_NV_low_latency2`, `VK_KHR_swapchain`.
  - Вывод: Win32-интероп SR и Reflex под Wine технически доступны; **форк SR для интеропа,
    скорее всего, не нужен**.
- **Импорты PE**: `javaw.exe`/`java.exe` импортируют только `KERNEL32.dll`, `jli.dll`,
  `VCRUNTIME140.dll`, `api-ms-win-crt-*.dll`. Стандартные прокси-имена ANR (`dxgi`, `winmm`,
  `version`) в JVM не загрузятся. Нужна инъекция OptiScaler в процесс Java.
- Логи проб: `logs/probe-gl.txt`, `logs/probe-vk.txt`; системный снимок: `logs/system-info.txt`.

### 2.7 Запасной путь: lsfg-vk + Zink (не проверялся)

- `PancakeTAS/lsfg-vk` — Vulkan-слой, использующий купленный Lossless Scaling (`Lossless.dll`),
  требует Vulkan 1.2+ и работает с Vulkan-игрой; Minecraft OpenGL требует Mesa **Zink**
  (`MESA_LOADER_DRIVER_OVERRIDE=zink`). Релизы: v2.0.0-dev (2026-08-27), v1.0.0, v0.9.0;
  AUR `lsfg-vk 2.1.0-1` (не установлен). README в API не отдался (404), деталей установки нет —
  нужен отдельный разбор.
- Ограничения: покупка Lossless Scaling (Steam), Zink на NVIDIA обычно медленнее прямого GL,
  Nvidium (NVIDIA-специфичные GL-расширения) под Zink, вероятно, придётся отключить; Voxy/Iris
  требуют проверки; ANR в этом пути не используется.

## 3. Что реально, а что нет

| Утверждение | Вердикт |
|---|---|
| ANR FG нативно на Linux в OpenGL-Minecraft | **Нет.** ANR — Windows PE DLL; Minecraft не вызывает DLSS-G. |
| ANR FG под Wine/Proton, если поток идёт через DLSS-G | **Работает в чужих играх** (issue #89, GTX 1660 Ti, CachyOS). Для Minecraft — не проверено. |
| Windows Java 21 под Wine | **Да**, проверено (запуск, GL, Vulkan). |
| GL↔VK Win32-интероп для SR под Wine | **Да**, расширения присутствуют; в моде не проверялось. |
| SR умеет FG сама | **Нет** — только каркас и апскейл; бэкенды DLSS-G даёт Wisteria. |
| Wisteria-бэкенды | Есть исходники, релизов нет; надо собирать. |
| Wisteria NGX нативно на Linux на GTX 1650 | **Нет**: DLSS-G от NVIDIA требует RTX 40/50 (GTX 1650 не поддерживается), ANR нативно на Linux не запустить. |
| Lsfg-vk + Zink на GTX 1650 | **Вероятно, да**, но нужен Lossless Scaling и проверка производительности/сломанных модов; не проверялось. |
| «DLSS-G input» можно вызвать в обход Streamline | Wisteria NGX вызывает NVNGX напрямую; OptiScaler подменяет `nvngx_dlssg.dll` через хуки загрузки. Это и есть точка входа для ANR. |

## 4. Пути, трудозатраты и риски

### A. ANR FG через Windows Java под Wine (рекомендуемый первый путь)

Составляющие:

1. **Запуск Minecraft Windows-Java под Wine.** Нужны Windows-native LWJGL (3.3.3; в XMCL
   закэшированы только Linux-natives → скачать официальные `natives-windows` с Maven Central),
   Windows-JRE 21 (уже есть), Windows-классPath. Запуск — своим скриптом (например,
   `launch-fg.sh`), без изменения XMCL; аргументы воспроизводятся из `version json`/лога XMCL.
   Для теста — копия сборки `VR_Sborka_Petryck_FG_test` в `~/.minecraftx/instances`, без
   симлинков на оригинал. Для одиночной игры можно офлайн-токен; XMCL-аккаунт не трогаем.
2. **SR 0.9.3** — включить Vulkan-презентацию, Reflex, FG-режим (по умолчанию OFF; включение —
   отдельным конфигом/профилем), установить Wisteria.
3. **Wisteria** — собрать из исходников (Gradle из SR + submodule), установить в
   `mods/`. Сначала пробовать бэкенд **`wisteria:ngx`** (меньше слоёв: NVNGX напрямую, ANR
   экспортирует Vulkan-API), при неудаче — Streamline (тогда нужен разбор с NVIDIA Streamline
   DLL под Wine).
4. **OptiScaler + ANR** — распаковать `anr-fg-full` в папку запуска (или addon поверх своего
   OptiScaler nightly, если понадобится более новый); `javaagent` (маленький jar, без нативного
   кода: `Premain-Class` + `System.load("<...>/dxgi.dll")` в `premain`) загружает OptiScaler
   до старта Minecraft. Если OptiScaler не инициализируется как DLL не из прокси-цепочки —
   вариант B: собрать крошечный прокси `jli.dll`/JVMTI-агент (нужен Windows-тулчейн
   mingw-w64; это уже установка пакета — спрошу отдельно).
5. **VR**: Windows-SteamVR/OpenVR в системе нет, под Wine VR не работает (и не нужно). Поэтому
   делаем **два профиля**: «Обычный/VR» (нативный Linux, как сейчас, FG отсутствует/выключена) и
   «FG (Wine, только монитор)». В FG-профиле — страховка: если Vivecraft сообщает VR
   (`VRState.VR_RUNNING`/`VR_ENABLED`), FG принудительно выключается с записью в лог. Отдельный
   VR-профиль без FG — это ровно то, что вы разрешили, если авто-отключение не удаётся надёжно.
6. **Неподдерживаемая GPU/ОС**: проверка до инициализации (Windows-Wine-профиль, наличие
   Vulkan-устройства и внешней памяти Win32, Reflex, поддержка ANR) → при неудаче FG OFF,
   сообщение в лог, без вылета; обычный нативный запуск не зависит от FG.

Что уже доказано / что неизвестно:

- Доказано: Windows JRE под Wine, GL 4.5 NVIDIA, Vulkan 1.4, Win32 external memory/semaphore,
  `VK_NV_low_latency2`; GLFW-окно; javaw.exe не грузит ANR-прокси автоматически.
- Неизвестно/надо проверить: (а) загрузится ли OptiScaler из javaagent и перехватит ли
  `nvngx_dlssg.dll` в JVM; (б) подхватит ли Wisteria `nvngx_dlssg.dll` от ANR (порядок загрузки,
  экспорты, `OptiScaler.ini`); (в) заработает ли ANR-овский Vulkan-лоадер `anr-vkloader.dll` под
  Wine без vkd3d-proton; (г) совместимость Wine GL 4.5 с SR/Wisteria и модами (Nvidium/Voxy/Iris);
  (д) производительность Wine-слоя и 4 ГБ VRAM; (е) поведение OptiScaler при имени процесса
  javaw.exe (может не считать его игрой — лечится конфигом/плагином).

Оценка: минимальное доказательство ANR (лог `nr_fg-*.log` с реальными кадрами) — **4–8 ч**;
интеграция в Minecraft (запуск, Wisteria, ANR, Reflex/FG, VR-safety, измерения) — **10–20 ч**;
итого **2–4 рабочих дня** при удачном ходе. Риск тупика до минимального теста — умеренный
(оцениваю ~20–30%); после минимального теста станет ясно.

### B. Нативный Linux (без Wine)

- ANR исключён (Windows-only).
- Wisteria NGX/Streamline: DLSS-G NVIDIA на GTX 1650 не поддерживается; даже при наличии
  `libnvidia-ngx-dlssg.so.310.9.16` в официальном `NVIDIA/DLSS` это аппаратное ограничение
  (RTX 40/50). На Linux с RTX 40 путь мог бы быть интересен, но не на этой машине.
- Свой форк SR с FSR3-FG (GFX-пайплайн) — недели работы, вне текущей задачи; не рекомендую.

### C. Запасной: lsfg-vk + Zink (только с согласия и покупкой Lossless Scaling)

- План: установить lsfg-vk (AUR/release — системный пакет, спрошу), запускать нативный Minecraft
  через Mesa Zink, включить Vulkan-слой lsfg-vk, отключить Nvidium (проверить Voxy/Iris),
  сравнить base FPS/задержку/артефакты. Оценка: **3–6 ч** настройки и проверок + стоимость
  Lossless Scaling. ANR не используется.
- Требует моего запроса перед установкой (sudo) и покупки с вашей стороны.

## 5. План этапа 4 (после вашего решения)

1. Создать копию `VR_Sborka_Petryck_FG_test` (без симлинков на оригинал; `mods`/`config`/
   `saves` — реальные каталоги; логи — в проект), завести `CHANGES.md`.
2. **Минимальный тест ANR**: отдельная маленькая Windows-Java-программа (LWJGL GLFW+OpenGL и
   Vulkan, синтетические кадр/глубина/MV) с загруженным javaagent'ом OptiScaler/ANR и вызовом
   DLSS-G API (через Wisteria-подобный NVNGX-вызов или напрямую `nvngx_dlssg.dll` ANR).
   Критерий: в `nr_fg-*.log` есть инициализация фичи и обработка кадров (EvaluateFeature), а
   также подтверждение, что кадры идут (не просто счётчик FPS). Если минимальный тест
   нецелесообразен по времени — сразу Minecraft-прогон, но с тем же критерием по логам.
3. Интеграция в Minecraft: скрипт запуска под Wine, Windows-natives, Wisteria, ANR; конфиг SR
   (Vulkan presentation, Reflex, FG); профиль по умолчанию FG=OFF; VR-проверка и авто-отключение;
   понятные сообщения при отсутствии поддержки.
4. Измерения: base FPS (FG OFF) и output FPS (FG ON), 1% низкие/время кадра, задержка
   (Reflex + внешние метрики, не только счётчик FPS), артефакты (UI/прицел/хотбар/меню/частицы,
   BSL, Voxy), видимость движений друга в VR в обоих профилях. **На публичных серверах не
   тестирую**; для проверки движений друга нужен локальный LAN-мир (не сервер) или ваша
   самостоятельная проверка — уточню.
5. Скрипты `install`/`uninstall`, проверка возврата в исходное состояние, README с
   установкой/удалением/ограничениями/проверенными конфигурациями, git и лицензии. Публикация —
   только после отдельного подтверждения.

## 6. Оценка трудозатрат (сводно)

| Работа | Часы |
|---|---|
| Диагностика и оценка (сделано) | — |
| Минимальный тест ANR (лог `nr_fg-*.log` с кадрами) | 4–8 |
| Запуск Minecraft Windows-Java под Wine (скрипт, libs, natives) | 3–5 |
| Сборка/установка Wisteria | 2–4 |
| OptiScaler/ANR: javaagent или прокси jli, конфиг, отладка | 2–5 |
| Интеграция SR+Wisteria+ANR, логи, VR-safety, профили | 4–8 |
| Измерения FPS/задержки/артефактов/VR-наблюдение | 2–4 |
| install/uninstall, README, git, лицензии | 3–5 |
| **Итого** | **~20–39 ч (3–5 рабочих дней)** |

Запасной lsfg-vk + Zink: 3–6 ч + покупка Lossless Scaling.

## 7. Риски и как их закрываем

- **OptiScaler не загрузится/не перехватит в JVM** → минимальный тест с javaagent; запасной
  вариант — прокси `jli.dll`/JVMTI-агент (нужен Windows-тулчейн; спрошу разрешение).
- **ANR-лоадер под Wine** (нет vkd3d-proton) → проверить `nr_fg-*.log`; при провале —
  попробовать Proton вместо голого Wine (Proton не установлен; установка через Steam — спрошу),
  либо Streamline-бэкенд Wisteria.
- **Wisteria не собирается** → починить сборку (Gradle/Loom), при необходимости собрать
  подмножество классов вручную; мод GPL — форк допустим.
- **Wine/GL-слой медленный или ломает Nvidium/Voxy** → отключать конфликтующие моды в
  FG-профиле (не в оригинале!), сравнивать base FPS; если base FPS падает слишком сильно,
  честно сообщить.
- **4 ГБ VRAM** → BSL+Voxy могут не оставить памяти под FG; проверить настройки.
- **VR** → по умолчанию FG только в отдельном Wine-профиле, VR-профиль нативный без FG;
  проверка VRState как страховка.

## 8. Что нужно от вас (решения до этапа 4)

1. **Выбор пути**: начинаем с **A (ANR через Windows Java под Wine)**, с запасным **C
   (lsfg-vk + Zink)** при провале минимального теста? Или сразу C (нужна покупка Lossless
   Scaling)?
2. **Профили**: согласны, что в VR играем в нативном Linux-профиле без FG, а FG — отдельный
   Wine-профиль только для монитора (плюс авто-отключение при VR)? Это следует из того, что
   Windows-SteamVR нет и VR в Wine не поднимается.
3. **Разрешения на действия (без sudo, только в проект)**: скачать Windows-native LWJGL/JNA
   (Maven Central), официальный Linux JDK 21 (Adoptium) для сборки Wisteria, релизы ANR/
   OptiScaler с GitHub. Если понадобится mingw-w64/LLVM-mingw или системные пакеты
   (lsfg-vk/MangoHud/grim) — спрошу отдельно перед установкой.
4. **Тесты в сетевой игре**: можно ли для проверки «друг видит мои движения в VR» поднять
   локальный LAN-мир (не публичный сервер) в тестовой копии? Публичные серверы — по вашему
   правилу — не трогаю.
5. **Лицензии**: проект публикуем как GPL-3.0 (совместимо с SR/Wisteria/OptiScaler), ANR
   бинарники не распространяем (лицензия в репо не указана; скрипт качает с официального
   релиза), NVIDIA/Lossless — только инструкции/скрипты загрузки. Подтвердите.
6. **Нужен ли отдельный форк SuperResolution** или достаточно Wisteria? План: без форка; форк —
   только если всплывёт блокер (GPL-3.0 соблюдаем).

## 9. Приложение: артефакты и ссылки

- Проект: `~/Projects/mc-framegen/` (`docs/`, `logs/`, `src/`, `tests/`, `scripts/`, `files/`,
  `agent/`); тяжёлые `downloads/`, `build/`, `wineprefix*/` и клоны upstream удалены
  2026-12-29 по решению пользователя.
- Отчёт: `docs/REPORT.md`; карта: `docs/STRUCTURE.md`; журнал: `CHANGES.md`.
- Снимки исходного состояния: удалены из репозитория 2026-12-29 по решению пользователя.
- Логи: `logs/system-info.txt`, `logs/probe-gl.txt`, `logs/probe-vk.txt`.
- Upstream (коммиты): ANR `57a139a` (FG-V.B20), OptiScaler master+v0.9.5, SR `dev` `99567a9`
  (в сборке 0.9.3-alpha.2+opengl), Wisteria `2bfcec6` (0.1.0-alpha.1).
- Ссылки: ANR https://github.com/apex-compute/ANR ; OptiScaler
  https://github.com/optiscaler/OptiScaler ; SuperResolution
  https://modrinth.com/mod/superresolution и
  https://github.com/IReallyWantToSleep/superresolution ; Wisteria
  https://github.com/IReallyWantToSleep/Wisteria ; lsfg-vk
  https://github.com/PancakeTAS/lsfg-vk ; NVIDIA Streamline
  https://github.com/NVIDIA-RTX/Streamline ; NVIDIA DLSS
  https://github.com/NVIDIA/DLSS .

## 10. Итоги этапа 4 (прототип)

Пользователь подтвердил путь A (ANR через Windows Java под Wine/Proton), отдельный
VR-профиль (нативный Linux без FG), загрузки из официальных источников, локальный LAN-тест
и лицензионную схему (GPL-3.0, бинарники не публикуются).

### 10.1 Что доказано

1. **Минимальный тест ANR**: headless-харнесс `tests/fg-harness/FgHarness.java` под
   GE-Proton 11-20 + Windows JRE 21 загрузил SR NGX (`libSuperResolutionNGX+win64+release.dll`)
   и OptiScaler (`OptiScaler.dll` с провайдером ANR) в один процесс. `nr_fg-*.log`:
   `Vulkan game: device ...`, `frame generation feature: 640x360, backbuffer format 87, ...`,
   `2X (10 generated evaluations, 0 generation errors)`. Ошибки `0xc0000005` в логе ANR —
   это не падение ANR, а штатные implicit null-check исключения HotSpot (адреса в RWX
   code-cache JVM), перехватываемые VEH; на реальном запуске ANR штатно генерировал кадры.
2. **Интеграция в Minecraft 1.21.11**: Windows JRE 21 под GE-Proton 11-20 + java-агент
   (`System.load(OptiScaler.dll)`) + SR 0.9.3-alpha.2 (VULKAN presentation, FG провайдер
   `superresolution:dlss_fg`, бэкенд `wisteria:ngx`, low latency `superresolution:nv_reflex`)
   + Wisteria 0.1.0-alpha.1 + Sundial Lite 1.3.0 (шейдерпак с интерфейсом SR).
   Лог SR: `Registered frame generation backends wisteria:streamline and wisteria:ngx`,
   `NGX DLSS-G is available, maximum generated frames per rendered frame: 5`,
   `Frame generation backend negotiation: fg=wisteria:ngx, lowLatency=superresolution:reflex_vk`,
   `[SR frame rate] setup: fsr1 ... | frame generation wisteria:ngx X2 | ...`,
   `Created NGX DLSS-G feature on FG queue: color 1900x1025 (VkFormat 37), render 1117x602`.
   `nr_fg-*.log`: `2X (2530 generated evaluations, 0 generation errors)` и `2X (6600 generated
   evaluations, 0 generation errors)` (без stabilize) — кадры реально генерируются.
3. **Замеры** (GTX 1650, 1900x1025, Sundial, GE-Proton; медианы steady-state):
   - baseline без FG: 53.5 fps, frame 18.7 мс, present 0.24 мс (`logs/baseline-stats-sundial.txt`);
   - FG X2 stabilize=true: base 26.8 / shown 53.6 (26.8 gen) / frame 37.3 мс / latency 37.3 мс
     (last60 38.3) / ANR GPU 7.42 мс (`logs/fg-stats-sundial.txt`);
   - FG X2 stabilize=false: base 29.9 / shown 59.5 (29.9 gen) / frame 33.5 мс / latency 33.8 мс /
     ANR GPU 7.33 мс (`logs/fg-nostabilize-stats.txt`).
   Вывод: на GTX 1650 output FPS не выше нативного baseline; цена — падение базового FPS
   вдвое и рост задержки. Как «бесплатный» буст не рекомендуется; функционально работает.
4. **Ограничение по шейдерпаку**: SR включает FG только в режиме SHADER_COMPAT, когда активен
   шейдерпак с интерфейсом SR (`shaderpack/superresolution*.json`) и профилем upscale.
   Инсталляция Sundial Lite решает это для FG-профиля; оригинальные шейдеры не трогаются.
5. **Wine/Proton**: системный Wine 11.23 не подходит (GL→Vulkan semaphore invalid →
   зависание в `vkQueueWaitIdle` при пересоздании swapchain); GE-Proton 11-20 (Proton wine
   11.0 Staging) работает. В отдельном prefix понадобились `libvkd3d-*.dll` из GE-Proton.
6. **Загрузка OptiScaler**: `java.exe` не импортирует dxgi/winmm/version, поэтому был выбран
   java-агент (`System.load`). Под GE-Proton загружать файл как `dxgi.dll` нельзя — Wine
   подставит встроенный dxgi; переименовано в `OptiScaler.dll`, агент/лаунчер передают этот
   путь. В `OptiScaler.log` подтверждено: `LoadDll Loaded custom Apex Neural Rendering FG ...`,
   `Custom DLSSG Apex Neural Rendering FG initialized, max fake frames: 5`.
7. **Установка/удаление**: `install.sh` → `uninstall.sh` проверены на свежей копии
   (`VR_Sborka_Petryck_FG_verify`, затем удалена): addon и runtime home удаляются, оригинальные
   `mods/`, `config/`, `options.txt`, `instance.json` не изменяются, возвращаются к исходному
   состоянию (кроме обычных игровых данных). Тестовый запуск FG из установленного addon
   дошёл до `Created NGX DLSS-G feature` и генерировал кадры (~17.7/37.4 fps из-за тяжёлого
   worldgen).
8. **VR-безопасность**: `--vr` и автоматическое определение (тестовый процесс `vrserver`)
   запускают оригинальную игру нативно на Linux, без Wine/OptiScaler/FG; в логах
   `VR detected: frame generation is disabled automatically`.
9. **Fail-safe**: при отсутствии `OptiScaler.dll` лаунчер пишет `FG unavailable: ...` и
   запускает нативную игру; агент ловит ошибки загрузки и отключает функцию. Проверено.

### 10.2 Чего не проверено

- реальный VR-шлем и наблюдение движений друга в VR (режим запускает ту же оригинальную
  сборку, но шлемом не проверялось);
- Windows-нативный запуск, другие GPU/ОС/драйверы/сессии;
- сетевые/публичные серверы (и не нужно: только локальный LAN);
- артефакты FG в динамике (проверены только скриншоты);
- другие шейдерпаки и версии модов/Java/Proton.

### 10.3 Артефакты

- `README.md` — установка/запуск/удаление/лимиты/замеры;
- `install.sh`, `uninstall.sh`, `scripts/`, `files/`, `agent/`;
- `logs/evidence/{fg-sundial,fg-nostabilize,vkbase-sundial}`, `logs/*stats*.txt`,
  `logs/verify-*.out`;
- `docs/screenshots/fg-sundial.png`, `fg-sundial-2.png`;
- `CHANGES.md` — полный журнал внешних изменений.

## 11. Матрица замеров по запросу «почему ~100 FPS без FG» (2026-12-29)

Подробности, методика и ограничения — в `docs/BENCH.md`; сырые данные —
`logs/bench/<case>/` и `logs/bench-recheck.out`.

Fixed conditions: fullscreen 1920x1080, world snapshot `TestWorld`, окно world
100..115 с, `enableVsync:false`, `maxFps:200`, `inactivityFpsLimit:"minimized"`,
`upscale=true` (fsr1 1.7), окно в фокусе; VRAM/GPU — `nvidia-smi`.

| Шаг | Шейдер | base FPS | out FPS | frame avg, мс | GPU % | VRAM МиБ | latency, мс |
|---|---|---|---|---|---|---|---|
| native OpenGL | BSL | 78.4 | 78.4 | 12.7 | 75 | 2612 | — |
| native OpenGL | Complementary | 79.2 | 79.2 | 12.65 | 81 | 2618 | — |
| native OpenGL | без шейдеров | 146.4 | 146.4 | 6.8 | 64 | 2843 | — |
| native OpenGL | Sundial Lite | 48.75 | 48.75 | 20.5 | 92 | 2946 | — |
| Windows Java/GE-Proton OpenGL | BSL | 82.85 | 82.85 | 12.05 | 82 | 2136 | — |
| Windows Java/GE-Proton OpenGL | Sundial | 52.2 | 52.2 | 19.2 | 96 | 2262 | — |
| + Vulkan presentation | BSL | 77.3 | 77.3 | 12.95 | 81 | 2214 | — |
| + Vulkan presentation | Sundial | 68.6 | 68.6 | 14.6 | 83 | 2257 | — |
| + Reflex (VK) | BSL | 70.25 | 70.25 | 14.25 | 70 | 2039 | 27.45 |
| + Reflex (VK) | Sundial | 46.65 | 46.65 | 21.45 | 88 | 2436 | 35.75 |
| + Reflex + FG X2 | Sundial | 26.8 | 53.5 | 37.3 | 65 | 2651 | 38.9 |

Выводы:

1. Старый «baseline 53.5» — это Windows+GE-Proton+Vulkan presentation+Sundial+FSR, а не
   нативный запуск. В native OpenGL без шейдеров получается 146–156 FPS, с BSL/Complementary
   — 76–81, с Sundial — 49–53. ~100 FPS пользователя в фиксированной сцене не
   воспроизводится; вероятно, другое окно/разрешение (`fullscreen:false` в оригинале),
   сцена/погода или версия настроек.
2. «+18.6 мс» — это разница `frame avg` между 18.7 мс baseline и 37.3 мс при X2, т.е.
   половина реальных кадров (структурная цена X2 при том же output FPS), а не стоимость
   ANR. ANR GPU 6.44 мс (SR-регион FG), `nr_fg`: per-generated 3.26, pair 4.56, out 0.25 мс,
   CPU evaluate <1 мс. Остальное — `low-latency sleep` 23.7 мс, cap 37.2 мс (stabilize),
   `present gen` 5.96 мс. Против Reflex-baseline `latency` +3.15 мс (35.75→38.9), но
   полная задержка до глаза шире SR-метрики (`real shown` ~66 мс в старом логе).
3. VSync/лимиты: `enableVsync:false`, `maxFps:200`, `inactivityFpsLimit:"afk"` в оригинале
   (AFK-потолок ровно 30 FPS — ловился в ранних замерах; в матрице `"minimized"`),
   Vulkan `presentMode=IMMEDIATE` (5 images при FG), все FPS ниже 200, внешних лимитеров нет.
4. Nvidium падает под Wine в режиме без шейдеров (`PersistentSparseAddressableBuffer`/
   `BufferArena`), поэтому 3 кейса «без шейдеров» на Windows — timeout; native-строка
   без шейдеров валидна.
5. Контрольный повтор native-кейсов под текущим фоном дал BSL 75.9, Complementary 80.85,
   none 155.55, Sundial 52.65 — разброс ±3–8%; ранние native-числа не были искажены фоном.

## 12. Скрытый HEADLESS-1, Reflex и нативная ветка ANR (2026-12-29)

Полностью — в `docs/BENCH.md` (разделы «Скрытый запуск…» и «Нативная игра + ANR…»).

- Скрытый запуск работает: временное Lua-правило Hyprland (`hyprctl eval`, не `keyword` —
  в 0.57.2 его нет) кладёт окно Minecraft на workspace 99/monitor HEADLESS-1
  (1920x1080@200), не забирает фокус; проверено на FpsProbe и на игре (`h1`–`h3`).
  В h2/h3 окно игры ws99/mon1, активное окно пользователя не менялось.
- Reflex: Sundial 68.6 → 46.65 FPS (ON), 45.8 (BOOST): сон 8.8–9.65 мс на кадр;
  BSL 77.3 → 70.5 (сон 1.0 мс). Лимиты FPS ни при чём (`maxFps:200` → cap 5 мс; с
  `maxFps:0` MC даёт 120 → cap 8.3 мс, сон 14.55 мс, FPS 37.55). При FG off
  `stabilize_frame_rate` не действует. Причина — `vkLatencySleepNV` сериализует CPU/GPU
  в GPU-bound сцене; BOOST ≈ ON. FG X2 требует Reflex, поэтому «FG без Reflex» нельзя.
- Нативный Linux + ANR: ANR-провайдер — только Windows PE (x86-64 DLL), Linux-библиотеки
  нет; `libnvidia-ngx-dlssg.so` ANR не подменяет, GTX 1650 DLSS-G аппаратно не умеет.
  Оценка RAM-обмена: ~25 МиБ/реальный кадр (≈1.57 ГБ/с при 60 FPS), наивная копия 4.5 мс,
  но нужен GPU-readback/синхронизация/Windows-мост и Vulkan/D3D12-контекст — многодневный
  проект, не минимальный этап. Ветка B остановлена с объяснением.
- Скрытые замеры `h1`: FG X2 base 21.9 / out 43.8, frame 45.7 мс, latency 48.0 мс,
  GPU 82%, VRAM 3037 МиБ; `h2` (BOOST, FG off) 45.8 FPS, frame 21.85 мс, latency 36.25 мс,
  GPU 89%; `h3` (ON, `maxFps:0`→120) 37.55 FPS, frame 26.65 мс, latency 43.25 мс, GPU 93%.
