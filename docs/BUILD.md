# Сборка BR Tun

Команды запускаются из корня исходников клиента. Для версии 0.7.4+15 использовались Flutter 3.50.0, JDK 21, Android SDK Platform 36, Build Tools 36.0.0 и NDK 28.2.13676358. Для вспомогательного скрипта нужен Python 3.11 или новее.

## Android

```sh
flutter pub cache add flutter_v2ray --version 1.0.10
python tool/restore_android_runtime.py
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter build apk --release
```

На Windows при наличии команды `py` можно запустить вспомогательный скрипт через `py -3`. Если Java или Android SDK не распознают пути, используйте папку с коротким путём без кириллицы. Установите компоненты SDK и примите лицензии перед сборкой. Gradle Wrapper проверяет SHA-256 загружаемого дистрибутива.

Результат находится в `build/app/outputs/flutter-apk/app-release.apk`. Эта конфигурация использует тестовую подпись. Сборку со своим сертификатом можно установить отдельно или поверх приложения с тем же сертификатом. Для подключения по собственной подписке сервер BroVPN для сборки и тестов не нужен.

### Устройства со страницами памяти 16 КБ

```sh
python tool/check_android_page_size.py build/app/outputs/flutter-apk/app-release.apk
zipalign -c -P 16 -v 4 build/app/outputs/flutter-apk/app-release.apk
```

Первая команда проверяет сегменты ELF для ARM64 и x86-64, вторая проверяет размещение файлов внутри APK. Для 0.7.4+15 размещение в APK прошло проверку. У `libgojni.so`, `libtun2socks.so`, `libbarhopper_v3.so` и `libimage_processing_util_jni.so` на обеих 64-разрядных архитектурах сегменты выровнены на 4 КБ. После обновления библиотек нужны обе проверки и запуск на устройстве или эмуляторе с 16 КБ.

Для следующей сборки найдена [версия tun2socks от того же поставщика](https://github.com/blueboy-tm/flutter_v2ray/commit/8615759b11aab169c9c19075578ddd25c70843b1) с выравниванием 16 КБ на ARM64 и x86-64. Проверка загруженных файлов также нашла строки параметров, используемых BR Tun. Запуск и передача трафика с этими файлами ещё не проверены. Для QR-сканера исходная точка обновления — [mobile_scanner 6.0.11](https://pub.dev/packages/mobile_scanner/changelog#6011), где обновлён CameraX. В этой линии уже есть bundled ML Kit 17.3.0. Для VPN-ядра остаётся подобрать или собрать AAR с подтверждёнными исходниками и совместимым Java API.

## Windows

```powershell
flutter pub get
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
./desktop/install_core.ps1
./desktop/install_singbox.ps1
python -m unittest discover -s desktop
python desktop/make_windows_portable.py --python-archive python-embed.zip --out release
python tool/build_windows_installer.py release/BR-Tun-0.7.4-Windows-x64.zip release/BR-Tun-0.7.4-Setup.exe
```

Скачайте официальный Python 3.13.17 embeddable x64 в `python-embed.zip` и сравните SHA-256 с указанным в процессе сборки. По умолчанию скрипты загружают Xray v26.11.9 и sing-box v1.14.4 и сверяют контрольные суммы GitHub. Для явного изменения версии используется параметр `-Version`.

## Проверка пакета перед установкой

Сравните SHA-256 скачанного файла с манифестом соответствующего выпуска. В PowerShell используйте `Get-FileHash -Algorithm SHA256 -LiteralPath '<имя файла>'`. В Linux используйте `sha256sum -c SHA256SUMS.txt`.
