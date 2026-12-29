# Карта окружения и расположение файлов

Дата снимка: 2026-12-28; обновлено 2026-12-29 после очистки по решению пользователя.
Оригинальная сборка и общие файлы XMCL только читались и не изменялись. Тестовые копии
`VR_Sborka_Petryck_FG_test` и `VR_Sborka_Petryck_FG_meas` удалены 2026-12-29 (см. `CHANGES.md`).

Пути ниже записаны с обезличенным домашним каталогом `/home/user`.

## Оригинал сборки (не изменять)

`/home/user/.minecraftx/instances/VR_Sborka_Petryck/`

- `instance.json` — профиль XMCL: name `VR_Sborka_Petryck`, author `Author`,
  version `1.21.11-fabric0.20.1`, minecraft `1.21.11`, fabricLoader `0.20.1`.
- `mods/` — 54 jar; ключевые: `vivecraft-1.21.11-1.3.19-fabric.jar`,
  `vrcamera-2.2.4+1.21.11.jar`, `vss-fabric-1.21.11-1.1.3.jar`,
  `super_resolution-fabric-1.21.11-0.9.3-alpha.2+opengl.jar`,
  `sodium 0.8.12`, `iris 1.10.8`, `nvidium 0.4.3-beta13`, `voxy 0.2.16-beta`,
  `nofigura 0.1.6.9`, `fabric-api 0.141.7` и др.
- `config/` — конфиги модов; `config/super_resolution/config.toml` — текущая конфигурация SR.
- `saves/`, `resourcepacks/`, `shaderpacks/`, `options.txt`.
- `logs/`, `crash-reports/` — исторические логи.
- **Симлинки на общие файлы XMCL**: `libraries -> /home/user/.minecraftx/libraries`,
  `versions -> /home/user/.minecraftx/versions`. При копировании сборки их нужно заменить
  реальными каталогами/своими ссылками, чтобы копия не зависела от оригинала.

Другие экземпляры XMCL (`Clear_VR_Sborka_Petryck`, `RLCraft-2.9.3`) не изменялись и не
удалялись.

## XMCL (общие файлы, не изменять без разрешения)

`/home/user/.minecraftx/`: `assets/`, `libraries/`, `versions/`, `jre/`
(Temurin 8.0.514+1, 17.0.21+9, 21.0.13+9 — только Linux), `meta/`, `modpacks/`,
`launcher_profiles.json`, `authlib-injection.json`, `temp/`.
Конфиг XMCL: `~/.config/xmcl`.

Версии:
- `/home/user/.minecraftx/versions/1.21.11-fabric0.20.1/1.21.11-fabric0.20.1.json`
  — mainClass `net.fabricmc.loader.impl.launch.knot.KnotClient`, inheritsFrom `1.21.11`.
- `/home/user/.minecraftx/versions/1.21.11/1.21.11.json`
  — mainClass `net.minecraft.client.main.Main`, LWJGL 3.3.3, 107 libraries.
- Кэшированные natives в `libraries` — только `natives-linux`; Windows-natives
  для запуска под Wine нужно докачать из Maven Central (официальный репозиторий библиотек).

## Проект

`/home/user/Projects/mc-framegen/`

- `install.sh`, `uninstall.sh`, `scripts/`, `files/`, `agent/` — установка addon, шаблон
  лаунчера, конфиг SR и собственный java-агент (`agent/src/.../FgAgent.java`,
  `agent/fg-agent.jar`).
- `src/agent/`, `src/configs/`, `src/launch/`, `src/probes/` — собственный
  экспериментальный код, конфиги и GL/Vulkan-пробы (в git входят).
- `docs/` — `REPORT.md`, `BENCH.md`, `STRUCTURE.md`, `screenshots/`.
- `tests/` — собственный код (`bench/`, `fg-harness/FgHarness.java`,
  `fpsprobe/FpsProbe.java`). Игнорируемые локальные артефакты тестов
  (`tests/optiscaler-smoke/`, `tests/mc-win/`, `tests/winlibs/`, `*.class`) в git не входят.
- `logs/` — локальные логи (не в git); `backups/` — пусто.
- `LICENSE` (GPL-3.0-or-later), `THIRD-PARTY-NOTICES.md` — лицензия и атрибуция.
- `README.md`, `CHANGES.md`, `.gitignore`.

Удалено 2026-12-29 по решению пользователя: тестовые копии `VR_Sborka_Petryck_FG_test`
(~880 МБ) и `VR_Sborka_Petryck_FG_meas` (~980 МБ), `docs/evidence/`, `build/` (~5,8 ГБ),
`downloads/` (~3,8 ГБ), `wineprefix/` (~731 МБ), `wineprefix-proton/` (~718 МБ), клоны
upstream `src/anr/`, `src/optiscaler/`, `src/superresolution/`, `src/wisteria/`.
При установке нужные файлы снова скачиваются официальными скриптами в кэш (см. `README.md`).

История git: старые 6 коммитов сохранены вне репозитория в
`/home/user/Projects/mc-framegen-git-history-20261229.tar.gz` (содержит старые личные
данные — не публиковать). Текущий репозиторий создан заново с одним коммитом; remote не
настроен, публикация не выполнялась.

Оригинал `/home/user/.minecraftx/instances/VR_Sborka_Petryck/` и его миры не изменялись.
Все изменения вне проекта фиксируются в `CHANGES.md`.
