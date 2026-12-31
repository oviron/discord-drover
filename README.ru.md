<div align="center">

<a href="https://github.com/oviron/discord-drover"><img src="https://raw.githubusercontent.com/oviron/oviron/main/brand/banner-discord-drover.jpg" alt="Discord Drover: поддерживаемый форк прокси для Discord на Windows, со сборками для 64-битного и 32-битного Discord" width="100%"></a>

# Discord Drover (настройки прокси для Discord)

[English](README.md) · **Русский**

[![Релиз](https://img.shields.io/github/v/release/oviron/discord-drover?style=flat-square&color=9D90FF&labelColor=162B3D)](https://github.com/oviron/discord-drover/releases/latest)
[![Сборка](https://img.shields.io/github/actions/workflow/status/oviron/discord-drover/build-release.yml?branch=master&style=flat-square&label=build&labelColor=162B3D)](https://github.com/oviron/discord-drover/actions/workflows/build-release.yml)
[![Windows](https://img.shields.io/badge/Windows-64--bit-2B6CB0?style=flat-square&labelColor=162B3D)](#установка)
[![Форк hdrover/discord-drover](https://img.shields.io/badge/fork%20of-hdrover%2Fdiscord--drover-2B6CB0?style=flat-square&labelColor=162B3D)](https://github.com/hdrover/discord-drover)

[Скачать](https://github.com/oviron/discord-drover/releases/latest) · [Что добавляет форк](#что-добавляет-этот-форк) · [Какой выбрать](#какой-выбрать) · [Если что-то не так](#если-что-то-не-так)

</div>

Discord Drover заставляет приложение Discord для Windows работать через указанный HTTP- или SOCKS5-прокси. По желанию через прокси идут и голос, видео и демонстрация экрана (UDP). Это бывает нужно, потому что в самом Discord нет настроек прокси, а системный прокси он не использует.

Кроме того, программа немного изменяет исходящий UDP-трафик, который Discord отправляет напрямую. Это помогает обойти некоторые местные блокировки голосового чата.

Программа работает на уровне отдельного процесса, без драйверов, и не влияет на систему в целом. Это альтернатива VPN на всю систему (например, через TUN-интерфейс).

**Статус:** поддерживаемый форк [hdrover/discord-drover](https://github.com/hdrover/discord-drover) на основе его версии 0.11. Каждая сборка проверяется на Windows с имитацией Discord, 64-битной и 32-битной. С настоящим Discord и живым звонком версия 0.11-oviron.1 не проверялась.

<p align="center"><img src="docs/screenshots/window.png" width="360" alt="Окно Discord Drover: выбор HTTP, SOCKS5 или Direct, адрес и порт, логин и пароль, флажок для голоса и видео через прокси, кнопки Install и Uninstall"></p>

## Что добавляет этот форк

- Сборки и для 64-битного, и для 32-битного Discord; установщик сам выбирает нужную для каждой папки.
- Discord ищется ещё и в `%LOCALAPPDATA%`, если реестр к нему не приводит.
- Исходный код собирается также на Free Pascal / Lazarus, а GitHub Actions собирает и проверяет его на Windows.

Всё остальное взято из оригинала. Изменения форка перечислены в [CHANGELOG.md](CHANGELOG.md).

## Какой выбрать

| | [discord-drover](https://github.com/oviron/discord-drover) (этот) | [discord-drover-rs](https://github.com/oviron/discord-drover-rs) |
| --- | --- | --- |
| Что это | Форк исходного кода на Pascal, в который вливаются релизы оригинала | Переписан на Rust |
| Загрузка | Архив: `drover.exe` и нужные ему файлы рядом | Один `drover.exe` |
| Установка | Окно или копирование файлов вручную | Окно или командная строка |
| Режимы прокси | HTTP, SOCKS5, SOCKS5 с голосом (UDP), Direct | Те же |
| Discord | 64-битный и 32-битный, Electron и Phoenix | То же |
| Лицензия | Нет: автор оригинала её не опубликовал | MIT |

Берите этот, если предпочитаете исходный код оригинала или хотите разложить файлы сами. Берите версию на Rust, если нужны один файл, командная строка или открытая лицензия. Не ставьте оба сразу: чтобы перейти, нажмите **Uninstall** в одном, затем **Install** в другом.

## Возможности

- Поддерживает и новый клиент **Discord Phoenix** (`phoenix-*`), и классический на Electron (`app-*`), и новую программу обновления Discord.
- Направляет TCP-соединения Discord через указанный прокси.
- По желанию передаёт голос, видео и демонстрацию экрана (UDP) через SOCKS5-прокси.
- Слегка вмешивается в прямой UDP-трафик, чтобы обойти ограничения голосового чата. В режиме Direct прокси не используется, работает только это вмешательство.
- Поддерживает HTTP-прокси с логином и паролем. SOCKS5-прокси с логином не поддерживаются.
- Не требует драйверов и изменений в системе.
- Работает на уровне процесса, как альтернатива VPN на всю систему.
- Кроме основной версии Discord поддерживает Canary и PTB.

## Установка

Скачайте архив со [страницы последнего релиза](https://github.com/oviron/discord-drover/releases/latest). Установщику нужна 64-битная Windows; сам Discord может быть 64-битным или 32-битным.

### Автоматическая установка

1. Распакуйте весь архив в отдельную папку, не в папку Discord.
2. Полностью закройте Discord, включая значок в области уведомлений.
3. Запустите `drover.exe` и заполните настройки прокси.
4. Нажмите **Install**. Нужные файлы сами попадут в нужные папки.

Там, где Discord работает, а голосовой чат заблокирован (например, в ОАЭ), можно выбрать режим **Direct**: он обходит блокировку голоса без прокси.

### Ручная установка

В архиве каждый файл есть в двух вариантах: `x64` для 64-битного Discord, то есть для нынешнего, и `x86` для старого 32-битного. Подбирайте вариант под ту программу Discord, с которой файл работает: в корневой папке и в подпапках `app-*` разрядность может быть разной.

1. Полностью закройте Discord.
2. Откройте корневую папку Discord: `%LOCALAPPDATA%\Discord\`, `DiscordCanary` или `DiscordPTB`.
3. Скопируйте в неё `drover.ini`, `version.x64.dll` и `drover-launcher.x64.bin` (или варианты `x86`). Два последних переименуйте в `version.dll` и `drover-launcher.bin`.
4. Если в корневой папке есть `Discord.exe` (`DiscordCanary.exe`, `DiscordPTB.exe`), переименуйте его в `Discord_orig.exe`. Затем сделайте копию `drover-launcher.bin` и дайте ей прежнее имя этого файла. Сам `drover-launcher.bin` оставьте: он нужен при обновлениях. Если такого файла нет, пропустите этот шаг.
5. В каждую подпапку `app-*` скопируйте `version.x64.dll` или `version.x86.dll` под разрядность программы Discord в этой подпапке и переименуйте в `version.dll`.

Настройки прокси задаются в файле `drover.ini`.

## Настройка

Пример `drover.ini`:

```ini
[drover]
; Proxy can use http or socks5 protocols
proxy = http://127.0.0.1:1080
; Set to 1 to send voice and video through the proxy too (needs socks5 with UDP support)
proxy-udp = 0
```

- **proxy**: прокси-сервер для Discord (HTTP или SOCKS5). Если оставить пустым, прокси не используется, но вмешательство в UDP для обхода блокировки голоса остаётся (то же, что режим Direct в установщике).
- **proxy-udp**: `1` направляет через прокси ещё голос, видео и демонстрацию экрана (UDP). Нужен прокси `socks5://` без логина с поддержкой `UDP ASSOCIATE`. В этом режиме голос и видео никогда не уходят напрямую, поэтому звонки не соединятся, если прокси недоступен или не поддерживает UDP.

Логин и пароль HTTP-прокси хранятся в `drover.ini` открытым текстом.

### Необязательный `drover-packet.bin`

Если есть файл `drover-packet.bin`, его содержимое отправляется в начале каждого нового исходящего UDP-соединения, перед встроенным вмешательством. Это помогает в сетях, где одного встроенного способа мало.

Файл читается заново перед каждым соединением, поэтому его можно менять, не закрывая Discord: чтобы попробовать другой пакет, достаточно начать новое голосовое соединение.

Файл необязателен. Для прямого UDP-трафика встроенный способ работает всегда, а `drover-packet.bin` только добавляет перед ним ещё один пакет.

## Обновление и удаление

Чтобы **обновить**, распакуйте новый релиз, закройте Discord, запустите новый `drover.exe` и нажмите **Install**. При переходе с v0.10 или v0.11 этого форка это тоже нужно сделать один раз: заодно удалится старый `CoreMessaging.dll` из папок `phoenix-*`.

**Install** записывает одни и те же настройки во все найденные Discord: stable, Canary и PTB. Если у вас они разные, сначала сохраните `drover.ini` из корневой папки каждого Discord, а потом верните на место.

Чтобы **удалить**, закройте Discord, снова запустите `drover.exe` и нажмите **Uninstall**. Исходный `Discord.exe` вернётся на место, а все файлы программы исчезнут из папок Discord. Папка, куда вы распаковали архив, останется, и в ней `drover.ini` с последними настройками; удалите её сами.

## Если что-то не так

- **Голос не соединяется с включённым флажком UDP**: прокси недоступен или не разрешает UDP. В Xray для входящего SOCKS нужно `"udp": true`.
- **На ярлыке Discord значок Drover**: новые ярлыки берут значок из `Discord.exe`. В свойствах ярлыка нажмите **Сменить значок** и выберите `Discord_orig.exe` в той же папке.
- **Ругается антивирус**: Drover загружает DLL в Discord и не имеет подписи, и [эвристические сканеры могут на это реагировать](https://github.com/hdrover/discord-drover/issues/95). Программу можно собрать самостоятельно из этого репозитория.

## Разработка

GitHub Actions собирает всё на Free Pascal 3.2.2 и Lazarus 4.2. Те же команды для 64-битной сборки, если `fpc` и `lazbuild` есть в `PATH`:

```bash
mkdir -p dist/build units
fpc -Mdelphiunicode -Px86_64 -Twin64 -O2 -CX -XX -Xs -Fu. -FUunits -odist/build/version.x64.dll drover.dpr
fpc -Mdelphiunicode -Px86_64 -Twin64 -O2 -CX -XX -Xs -Fu. -FUunits -odist/build/drover-launcher.x64.bin launcher/launcher.dpr
lazbuild --build-mode=Release installer/drover.lpi
```

32-битные DLL и загрузчик собираются 32-битным Lazarus с `-Pi386 -Twin32`, см. [сборку на GitHub](.github/workflows/build-release.yml). Проекты Delphi из оригинала в репозитории остались, но CI форка их не собирает.

Тесты описаны в [tests/README.md](tests/README.md) (на английском).

[Как участвовать](https://github.com/oviron/.github/blob/main/CONTRIBUTING.md) · [Безопасность](https://github.com/oviron/.github/blob/main/SECURITY.md)

## Соседние проекты

- [hdrover/discord-drover](https://github.com/hdrover/discord-drover): оригинал, автор [@hdrover](https://github.com/hdrover).
- [oviron/discord-drover-rs](https://github.com/oviron/discord-drover-rs): вариант, переписанный на Rust, см. [Какой выбрать](#какой-выбрать).

## Благодарности

Discord Drover создал [@hdrover](https://github.com/hdrover). Перехват функций сделан на [DDetours](https://github.com/MahdiSafsafi/DDetours) от Mahdi Safsafi; его файлы распространяются по Mozilla Public License 2.0.

Проект не связан с Discord Inc.
