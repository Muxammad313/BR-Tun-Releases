import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'settings.dart';
import '../vpn/sub_parser.dart' show SubException;
import 'product_l10n.dart';

const Map<String, Map<String, String>> _s = {
  'ru': {
    // навигация и главный экран
    'nav_home': 'Главная', 'nav_subs': 'Подписки', 'nav_configs': 'Конфиги',
    'tools': 'Инструменты',
    'nav_shop': 'BroVPN',
    'nav_logs': 'Логи',
    'nav_settings': 'Настройки',
    'ready': 'Готово к подключению', 'connecting': 'Подключение…',
    'connected': 'ПОДКЛЮЧЁН', 'disconnecting': 'Отключение…',
    'reconnecting': 'Переподключение…',
    'no_server': 'Выберите сервер', 'download': 'Загрузка', 'upload': 'Отдача',
    'expires': 'Истекает', 'auto_update_short': 'Автообновление', 'h': 'ч.',
    'ms': 'мс', 'na': 'н/д', 's': 'с',
    'auto_pick': 'Автовыбор по пингу',
    'auto_pick_d': 'Самый быстрый сервер из всех',
    'check_conn': 'Проверить текущее подключение',
    'your_ip': 'Ваш IP',
    'ip_fail':
        'Сервисы проверки IP недоступны. Это не обязательно означает отсутствие интернета.',
    'close': 'Закрыть',
    'hide_all': 'Скрыть все', 'show_all': 'Показать все',
    'empty_title': 'Добавьте ссылку на подписку или конфиг',
    'empty_sub':
        'Вставьте ссылку от вашего VPN-сервиса, отсканируйте QR или выберите файл.',
    'all': 'Все', 'no_configs': 'Пока нет конфигов. Добавьте',
    'no_subs': 'Подписок пока нет', 'configs_word': 'конфигов',
    'servers_count': 'Серверов',
    // действия
    'add': 'Добавить', 'save': 'Сохранить', 'cancel': 'Отмена',
    'refresh': 'Обновить', 'ping_all': 'Проверить пинг', 'clear': 'Очистить',
    'copied': 'Скопировано', 'updated': 'Подписка обновлена',
    'update_failed': 'Не удалось обновить подписку',
    'menu_update': 'Обновить',
    'menu_ping': 'Пинг',
    'menu_edit': 'Редактировать',
    'menu_copy': 'Копировать ссылку',
    'menu_copy_url': 'Копировать ссылку подписки',
    'menu_delete': 'Удалить', 'menu_pin': 'Закрепить',
    'menu_unpin': 'Открепить', 'delete_sub_q': 'Удалить подписку?',
    // окно добавления
    'add_title': 'Добавить конфиг или подписку',
    'add_sub':
        'Вставьте, отсканируйте или выберите файл. Всё определится само.',
    'add_hint': 'Ссылка на подписку или конфиг (vless://, vmess:// …)',
    'add_also': 'Работает с подписками и всеми протоколами ниже',
    'kind_sub': 'Ссылка на подписку',
    'kind_config': 'Конфиг',
    'kind_configs': 'Несколько конфигов',
    'kind_unknown': 'Не похоже на ссылку или конфиг',
    'from_clipboard': 'Вставлено из буфера обмена', 'name': 'Имя',
    'file': 'Файл', 'manual': 'Вручную', 'scan_qr': 'Сканирование QR',
    'added_n': 'Добавлено серверов: {n}', 'sub_link': 'Ссылка на подписку',
    'server': 'Сервер', 'address': 'Адрес', 'port': 'Порт',
    'password': 'Пароль', 'security': 'Безопасность', 'transport': 'Транспорт',
    'manual_required': 'Заполните адрес, порт и UUID/пароль',
    'err_empty': 'Вставьте ссылку или конфиг', 'err_dup': 'Это уже добавлено',
    'err_unrecognized': 'Не удалось распознать ссылку или конфиг',
    'err_http': 'Сервер подписки вернул ошибку. Проверьте ссылку',
    'err_net': 'Нет связи с сервером. Проверьте интернет и ссылку',
    'err_device_limit':
        'Достигнут лимит устройств подписки. Удалите старое устройство в кабинете провайдера или обратитесь в поддержку.',
    'err_hwid_required':
        'Провайдер не принял ID установки BR Tun. Обратитесь в поддержку подписки.',
    'err_unsupported_client':
        'Провайдер вернул заглушку «приложение не поддерживается». Попробованы совместимые форматы; запросите у провайдера универсальную подписку.',
    'err_html_subscription':
        'По ссылке открывается веб-страница. Нужна ссылка подписки или файл конфигурации.',
    'err_no_servers': 'В подписке нет подходящих серверов',
    'err_other': 'Ошибка',
    // онбординг
    'skip': 'Пропустить', 'start': 'Старт', 'next': 'Далее', 'back': 'Назад',
    'allow': 'Разрешить', 'not_now': 'Не сейчас',
    'ob_welcome': 'Добро пожаловать в',
    'ob_welcome_d': 'Пара быстрых вопросов — и можно подключаться.',
    'ob_lang': 'Выберите язык',
    'ob_lang_d': 'Это можно изменить позже в настройках.',
    'ob_theme': 'Выберите оформление',
    'ob_notif': 'Уведомление о статусе',
    'ob_notif_d':
        'Приложение показывает статус подключения в уведомлении с кнопкой отключения. Сначала Android попросит разрешение.',
    'ob_ready': 'Всё готово',
    'ob_ready_d': 'Добавьте ссылку на подписку или конфиг, чтобы подключиться.',
    // логи
    'logs_empty': 'Журнал пуст', 'verbose': 'Подробный лог',
    'verbose_d': 'Записывает каждую проверку; действует сразу',
    'src_app': 'Приложение', 'src_core': 'Ядро', 'lv_error': 'Ошибка',
    'lv_warn': 'Предупреждения', 'lv_info': 'Информация',
    // настройки
    'appearance': 'Отображение', 'theme': 'Тема', 'accent': 'Акцентный цвет',
    'language': 'Язык', 'lang_auto': 'Автоматически (система)',
    't_system': 'Системная', 't_light': 'Светлая', 't_dark': 'Тёмная',
    't_darkBlue': 'Тёмно-синяя',
    'flat_theme': 'Простая тема',
    'flat_theme_d': 'Простой тёмный фон, без градиента',
    'sec_configs': 'Конфиги', 'auto_update': 'Автообновление подписок',
    'auto_update_d': 'Обновлять подписки по расписанию при запуске',
    'auto_ping': 'Автопинг конфигов',
    'auto_ping_d': 'Проверять пинг при запуске приложения',
    'ping_timeout': 'Тайм-аут пинга',
    'ping_timeout_d':
        'Сколько ждать ответа сервера, прежде чем считать его недоступным.',
    'connection': 'Подключение',
    'routing': 'Режим маршрутизации',
    'route_smart': 'Умный (российские сайты напрямую)',
    'route_global': 'Всё через VPN',
    'dns': 'DNS туннеля',
    'dns_default': 'По умолчанию',
    'dns_cloudflare': 'Cloudflare',
    'dns_google': 'Google',
    'dns_adguard': 'AdGuard',
    'sec_network': 'Сеть и антицензура', 'mux': 'Mux',
    'mux_d': 'Мультиплексирование соединений для сокращения рукопожатий',
    'fragment': 'Фрагментация TLS',
    'fragment_d': 'Анти-DPI: разбивает TLS hello на меньшие пакеты',
    'frag_tune': 'Фрагментация и шумы',
    'frag_tune_d':
        'Тонкая настройка Xray. Если сайты не открываются, попробуйте другой профиль.',
    'frag_off': 'Выкл.',
    'frag_reset': 'Сбросить',
    'frag_presets': 'Готовые профили',
    'frag_p_std': 'Стандарт',
    'frag_p_soft': 'Мягкий',
    'frag_p_strong': 'Сильный',
    'frag_p_wide': 'Первые пакеты',
    'frag_packets': 'Какие пакеты дробить',
    'frag_pk_tls': 'TLS hello',
    'frag_pk_13': 'Пакеты 1–3',
    'frag_pk_15': 'Пакеты 1–5',
    'frag_length': 'Длина фрагмента',
    'frag_interval': 'Задержка между фрагментами',
    'frag_bytes': 'байт',
    'frag_need_tls':
        'Фрагментация работает только для серверов с TLS. Для остальных настройка пропускается.',
    'noise': 'Шумы',
    'noise_d':
        'Шумовые пакеты для UDP-транспорта Xray. Обычный TCP не изменяется.',
    'noise_size': 'Размер шума',
    'noise_delay': 'Пауза после шума',
    'frag_preview':
        'Пакет делится на ~{n} частей по ~{len} байт, пауза ~{ms} мс.',
    'frag_preview_off': 'Фрагментация выключена: пакет уходит целиком.',
    'frag_preview_noise': 'Перед UDP-данными добавляются шумовые пакеты.',
    'apply_next': 'Изменения применятся при следующем подключении.',
    'backup': 'Резервная копия', 'backup_copy': 'Копировать резервную копию',
    'backup_copied': 'Резервная копия скопирована в буфер обмена',
    'backup_restore': 'Восстановить из резервной копии',
    'backup_hint': 'Вставьте скопированную резервную копию',
    'backup_bad': 'Это не резервная копия BR Tun',
    'restore': 'Восстановить', 'about': 'О приложении',
    'privacy': 'Политика конфиденциальности', 'version': 'Версия',
    // дополнения
    'speed_test': 'Тест скорости', 'my_ip': 'Мой IP', 'mbps': 'Мбит/с',
    'start_test': 'Начать тест', 'testing': 'Идёт тест…', 'again': 'Ещё раз',
    'speed_fail': 'Не удалось измерить скорость', 'search': 'Поиск серверов',
    'nothing_found': 'Ничего не найдено',
    'sec_motion': 'Анимации и отклик', 'fx_on': 'Анимации',
    'fx_on_d': 'Плавные эффекты и живые иконки. Выключите, если телефон слабый',
    'haptics': 'Вибрация',
    'haptics_d': 'Лёгкий отклик при нажатиях',
    'gallery': 'Галерея анимаций',
    'effects_word': 'эффектов',
    'icons_word': 'анимированных иконок',
    'gallery_hint': 'Нажмите на плитку, чтобы проиграть ещё раз',
    'g_enter': 'Появление',
    'g_loops': 'Непрерывные',
    'g_press': 'Нажатие',
    'g_text': 'Текст',
    'g_loaders': 'Загрузка', 'g_status': 'Результат', 'g_bg': 'Живые фоны',
    'g_icons': 'Иконки',
  },
  'en': {
    'nav_home': 'Home', 'nav_subs': 'Subscriptions', 'nav_configs': 'Configs',
    'tools': 'Tools',
    'nav_shop': 'BroVPN',
    'nav_logs': 'Logs',
    'nav_settings': 'Settings',
    'ready': 'Ready to connect', 'connecting': 'Connecting…',
    'connected': 'CONNECTED', 'disconnecting': 'Disconnecting…',
    'reconnecting': 'Reconnecting…',
    'no_server': 'Choose a server', 'download': 'Download', 'upload': 'Upload',
    'expires': 'Expires', 'auto_update_short': 'Auto-update', 'h': 'h',
    'ms': 'ms', 'na': 'n/a', 's': 's',
    'auto_pick': 'Auto-select by ping',
    'auto_pick_d': 'The fastest server of all',
    'check_conn': 'Check current connection',
    'your_ip': 'Your IP',
    'ip_fail': 'Could not detect the IP. Check your internet.',
    'close': 'Close',
    'hide_all': 'Hide all', 'show_all': 'Show all',
    'empty_title': 'Add a subscription link or a config',
    'empty_sub':
        'Paste the link from your VPN service, scan a QR code or pick a file.',
    'all': 'All', 'no_configs': 'No configs yet. Add one',
    'no_subs': 'No subscriptions yet', 'configs_word': 'configs',
    'servers_count': 'Servers',
    'add': 'Add', 'save': 'Save', 'cancel': 'Cancel', 'refresh': 'Refresh',
    'ping_all': 'Test ping', 'clear': 'Clear',
    'copied': 'Copied', 'updated': 'Subscription updated',
    'update_failed': 'Could not update the subscription',
    'menu_update': 'Update', 'menu_ping': 'Ping', 'menu_edit': 'Edit',
    'menu_copy': 'Copy link', 'menu_copy_url': 'Copy subscription link',
    'menu_delete': 'Delete', 'menu_pin': 'Pin', 'menu_unpin': 'Unpin',
    'delete_sub_q': 'Delete subscription?',
    'add_title': 'Add config or subscription',
    'add_sub':
        'Paste, scan or pick a file. Everything is detected automatically.',
    'add_hint': 'Subscription or config link (vless://, vmess:// …)',
    'add_also': 'Works with subscriptions and all protocols below',
    'kind_sub': 'Subscription link',
    'kind_config': 'Config',
    'kind_configs': 'Several configs',
    'kind_unknown': 'Does not look like a link or config',
    'from_clipboard': 'Pasted from clipboard', 'name': 'Name', 'file': 'File',
    'manual': 'Manual', 'scan_qr': 'Scan QR code',
    'added_n': 'Servers added: {n}', 'sub_link': 'Subscription link',
    'server': 'Server', 'address': 'Address', 'port': 'Port',
    'password': 'Password', 'security': 'Security', 'transport': 'Transport',
    'manual_required': 'Fill in address, port and UUID/password',
    'err_empty': 'Paste a link or a config', 'err_dup': 'Already added',
    'err_device_limit':
        'Subscription device limit reached. Remove an old device with your provider.',
    'err_hwid_required':
        'The provider did not accept the BR Tun installation ID.',
    'err_unrecognized': 'Could not recognise the link or config',
    'err_http': 'The subscription server returned an error. Check the link',
    'err_net': 'Cannot reach the server. Check your internet and the link',
    'err_unsupported_client':
        'The provider returned an unsupported-client placeholder. Request a universal subscription from your provider.',
    'err_html_subscription': 'The URL returned a web page, not a subscription.',
    'err_no_servers': 'The subscription has no usable servers',
    'err_other': 'Error',
    'skip': 'Skip', 'start': 'Start', 'next': 'Next', 'back': 'Back',
    'allow': 'Allow', 'not_now': 'Not now',
    'ob_welcome': 'Welcome to',
    'ob_welcome_d': 'A few quick choices and you are ready to connect.',
    'ob_lang': 'Choose your language',
    'ob_lang_d': 'You can change this later in Settings.',
    'ob_theme': 'Choose a look',
    'ob_notif': 'Status notification',
    'ob_notif_d':
        'The app shows the connection status in a notification with a disconnect button. Android will ask for permission first.',
    'ob_ready': 'All set',
    'ob_ready_d': 'Add a subscription link or a config to connect.',
    'logs_empty': 'Log is empty', 'verbose': 'Verbose log',
    'verbose_d': 'Records every check; takes effect immediately',
    'src_app': 'App', 'src_core': 'Core', 'lv_error': 'Error',
    'lv_warn': 'Warnings', 'lv_info': 'Info',
    'appearance': 'Appearance', 'theme': 'Theme', 'accent': 'Accent colour',
    'language': 'Language', 'lang_auto': 'Automatic (system)',
    't_system': 'System', 't_light': 'Light', 't_dark': 'Dark',
    't_darkBlue': 'Dark blue',
    'flat_theme': 'Simple theme',
    'flat_theme_d': 'Plain dark background, no gradient',
    'sec_configs': 'Configs', 'auto_update': 'Auto-update subscriptions',
    'auto_update_d': 'Refresh subscriptions on schedule at launch',
    'auto_ping': 'Auto ping configs',
    'auto_ping_d': 'Check ping when the app starts',
    'ping_timeout': 'Ping timeout',
    'ping_timeout_d':
        'How long to wait for a server before treating it as unreachable.',
    'connection': 'Connection',
    'routing': 'Routing mode',
    'route_smart': 'Smart (Russian sites direct)',
    'route_global': 'Everything via VPN',
    'dns': 'Tunnel DNS',
    'dns_default': 'Default',
    'dns_cloudflare': 'Cloudflare',
    'dns_google': 'Google',
    'dns_adguard': 'AdGuard',
    'sec_network': 'Network and anti-censorship', 'mux': 'Mux',
    'mux_d': 'Multiplex connections to cut handshakes',
    'fragment': 'TLS fragmentation',
    'fragment_d': 'Anti-DPI: splits the TLS hello into smaller packets',
    'frag_tune': 'Fragmentation and noise',
    'frag_tune_d':
        'Fine tuning for Xray. If sites do not open, try another profile.',
    'frag_off': 'Off',
    'frag_reset': 'Reset',
    'frag_presets': 'Ready profiles',
    'frag_p_std': 'Standard',
    'frag_p_soft': 'Soft',
    'frag_p_strong': 'Strong',
    'frag_p_wide': 'First packets',
    'frag_packets': 'Which packets to split',
    'frag_pk_tls': 'TLS hello',
    'frag_pk_13': 'Packets 1–3',
    'frag_pk_15': 'Packets 1–5',
    'frag_length': 'Fragment length',
    'frag_interval': 'Delay between fragments',
    'frag_bytes': 'bytes',
    'frag_need_tls':
        'Fragmentation works only for TLS servers. It is skipped for others.',
    'noise': 'Noise',
    'noise_d':
        'Noise packets for Xray UDP transports. Regular TCP is unchanged.',
    'noise_size': 'Noise size',
    'noise_delay': 'Delay after noise',
    'frag_preview':
        'The packet is split into ~{n} parts of ~{len} bytes, ~{ms} ms apart.',
    'frag_preview_off': 'Fragmentation is off: the packet is sent whole.',
    'frag_preview_noise': 'Noise packets are added before UDP data.',
    'apply_next': 'Changes apply on the next connection.',
    'backup': 'Backup', 'backup_copy': 'Copy backup',
    'backup_copied': 'Backup copied to the clipboard',
    'backup_restore': 'Restore from backup',
    'backup_hint': 'Paste the copied backup',
    'backup_bad': 'This is not a BR Tun backup',
    'restore': 'Restore', 'about': 'About', 'privacy': 'Privacy policy',
    'version': 'Version',
    // additions
    'speed_test': 'Speed test', 'my_ip': 'My IP', 'mbps': 'Mbit/s',
    'start_test': 'Start test', 'testing': 'Testing…', 'again': 'Again',
    'speed_fail': 'Could not measure the speed', 'search': 'Search servers',
    'nothing_found': 'Nothing found',
    'sec_motion': 'Animations and feedback', 'fx_on': 'Animations',
    'fx_on_d': 'Smooth effects and live icons. Turn off on a weak phone',
    'haptics': 'Vibration',
    'haptics_d': 'Light feedback on taps',
    'gallery': 'Animation gallery',
    'effects_word': 'effects',
    'icons_word': 'animated icons',
    'gallery_hint': 'Tap a tile to play it again', 'g_enter': 'Entrances',
    'g_loops': 'Loops', 'g_press': 'Press', 'g_text': 'Text',
    'g_loaders': 'Loaders', 'g_status': 'Result', 'g_bg': 'Live backgrounds',
    'g_icons': 'Icons',
  },
};

/// Языки интерфейса. Остальные (فارسی, 中文, Deutsch, Español) добавятся с переводами.
const List<(String, String)> _langNames = [
  ('ru', 'Русский'),
  ('en', 'English'),
];

String _effective(String setting) {
  if (setting == 'ru' || setting == 'en') return setting;
  final sys = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  return sys == 'ru' ? 'ru' : 'en';
}

/// Перевод строки. Вызывать внутри build() и обработчиков с контекстом.
String tr(BuildContext c, String key) {
  final lang = _effective(Provider.of<SettingsStore>(c, listen: false).lang);
  return productText[lang]?[key] ??
      _s[lang]?[key] ??
      productText['ru']?[key] ??
      _s['ru']![key] ??
      key;
}

/// Список языков для выбора, первым идёт «Автоматически».
List<(String, String)> languageOptions(BuildContext c) => [
  ('auto', tr(c, 'lang_auto')),
  ..._langNames,
];

/// Понятный текст ошибки добавления/загрузки подписки.
String errText(BuildContext c, Object e) {
  final code = e is SubException ? e.code : 'other';
  final key = 'err_$code';
  final t = tr(c, key);
  return t == key ? tr(c, 'err_other') : t;
}
