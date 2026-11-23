# Сторонние компоненты BR Tun

| Компонент | Лицензия и происхождение |
| --- | --- |
| Flutter и Dart | Лицензии SDK и зависимостей предоставляются их поставщиками. Зафиксированные версии Dart-пакетов находятся в `pubspec.lock` |
| flutter_v2ray 1.0.10 | MIT, © 2022 Arshia Eihami. Лицензия и описание изменений сохранены в `vendor/flutter_v2ray/` |
| Android libv2ray и tun2socks | Пять файлов сверены по идентификаторам Git с [релизным коммитом flutter_v2ray 1.0.10](https://github.com/blueboy-tm/flutter_v2ray/tree/de12776c29701776a180413d90913b4d7c58063f). Скрипт восстановления проверяет SHA-256 каждого файла |
| Xray-core для Windows и Linux | MPL 2.0. [Исходники v26.11.9](https://github.com/XTLS/Xray-core/tree/v26.11.9) |
| sing-box для Windows и Linux | GPL 3.0. [Исходники v1.14.4](https://github.com/SagerNet/sing-box/tree/v1.14.4) |
| Gradle Wrapper | Apache 2.0. [Gradle 9.5.0 и контрольные суммы](https://gradle.org/release-checksums/#9.5.0) |
| Флаги | MIT, © Panayiotis Lipiridis. Текст в `assets/flags/LICENSE.txt` |
| Three.js и GLTFLoader | MIT. Текст в `assets/brand3d/THREE-LICENSE.txt` |
| Резервное фото | Алматы с Кок-Тобе, Dauren Nabijan, CC0. [Оригинал](https://commons.wikimedia.org/wiki/File:Almaty_K%C3%B6k_T%C3%B6be.jpg) |

Оригинальный код клиента BR Tun распространяется на условиях [GPL‑3.0-only](../LICENSE). Сторонние компоненты сохраняют свои лицензии. Название, логотип и фирменные материалы используются с соблюдением прав их владельца.

В метаданных libv2ray найдены AndroidLibXrayLite и [Android-версия Xray-core 25.3.6](https://github.com/XTLS/Xray-core/commit/2cba2c4d59e48a04aa5d09b8e4c2b2d26f8608a4). У AndroidLibXrayLite найден [коммит с этой версией Xray](https://github.com/2dust/AndroidLibXrayLite/commit/08c4a038f0948d9ba65f26d8ad407ba79ebfa056). Метаданные бинарника не подтверждают точную ревизию обёртки или наличие изменений поставщика.

Документация поставщика и строки tun2socks указывают на [BadVPN Амброза Бизьяка](https://github.com/ambrop72/badvpn). Точный форк, правки Android и ревизия не установлены. Совпадение бинарных файлов с поставщиком подтверждает происхождение пакета. Для выпуска APK остаётся подтвердить соответствующие исходники и условия распространения нативных компонентов.
