# Сторонние проекты и лицензии

Собственный код и документация этого репозитория распространяются под лицензией
**GPL-3.0-or-later** (полный текст GPL-3.0 — в файле [`LICENSE`](LICENSE)).

В репозитории **не хранятся** файлы Minecraft, моды, DLL от NVIDIA, бинарники ANR,
Wisteria и Lossless.dll: установщик скачивает их из официальных источников, а Wisteria
собирается из исходников в кэш вне репозитория. Ниже перечислены используемые проекты,
их лицензии и способ получения.

| Проект | Что используется | Лицензия | Где взять / примечание |
|---|---|---|---|
| SuperResolution (IReallyWantToSleep/superresolution; форк 187J3X1-114514) | мод для Minecraft и нативные библиотеки (уже есть в сборке; проект их не распространяет) | GPL-3.0; нативные библиотеки — LGPL-3.0 | https://github.com/IReallyWantToSleep/superresolution |
| Wisteria (IReallyWantToSleep/Wisteria) | addon SuperResolution (DLSS FG backend); jar собирается скриптом из исходников | GPL-3.0-or-later (указано в `fabric.mod.json`; отдельного `LICENSE` в репозитории нет) | https://github.com/IReallyWantToSleep/Wisteria (сборка: `scripts/build_wisteria.sh`, в git не входит) |
| OptiScaler (optiscaler/OptiScaler) | прокси-DLL и кастомный провайдер (входит в официальный пакет ANR; в репозитории нет) | GPL-3.0 | https://github.com/optiscaler/OptiScaler |
| Apex Neural Rendering / ANR (apex-compute/ANR) | `anr-fg-*-full.zip` (dxgi.dll / `nvngx_dlssg.dll`, модели) для Windows/Proton | Лицензия в репозитории не указана; бинарники не распространяются | https://github.com/apex-compute/ANR/releases (скачивание: `install.sh`) |
| Sundial Lite | совместимый с SuperResolution шейдерпак (не входит в репозиторий) | GPL-3.0-or-later (Modrinth API) | https://modrinth.com/shader/2cbOUuF5 (`install.sh` скачивает закреплённую версию) |
| NVIDIA DLSS / NGX / Streamline / nvngx.dll | проприетарные библиотеки драйвера/рантайма (копируются из установленного драйвера/AI SDK в кэш) | Проприетарная лицензия NVIDIA | Драйвер NVIDIA, https://github.com/NVIDIA/DLSS, Streamline SDK; в репозитории нет |
| Adoptium Temurin JRE 21 | Windows JRE для запуска Java под Wine | GPL-2.0-only WITH Classpath-exception-2.0 (Eclipse Temurin) | https://github.com/adoptium/temurin21-binaries; скачивается `install.sh` |
| GE-Proton (GloriousEggroll/proton-ge-custom) | runtime Wine/Proton | Разные лицензии (см. `LICENSE`/`LICENSE.proton` в архиве; Wine — LGPL-2.1-or-later) | https://github.com/GloriousEggroll/proton-ge-custom; скачивается `install.sh` |
| Fabric Loader / Fabric API, Minecraft Java Edition, моды сборки | окружение игры | собственные лицензии соответствующих проектов | Не распространяются этим репозиторием |
| Lossless Scaling / lsfg-vk | запасной вариант (не используется текущей установкой) | Lossless Scaling — проприетарный; lsfg-vk — см. её репозиторий | Требуется купленная Lossless Scaling; бинарники не входят |

Скриншоты в `docs/screenshots/` сделаны из игры с установленной сборкой; личных данных
на них нет.
