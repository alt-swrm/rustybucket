// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get appTitle => 'RustyBucket';

  @override
  String get continueAction => 'Продовжити';

  @override
  String get save => 'Зберегти';

  @override
  String get cancel => 'Скасувати';

  @override
  String get recoveryCodeTitle => 'Ваш код відновлення';

  @override
  String get recoveryCodeSubtitle =>
      'Якщо ви забудете PIN-код або пароль, лише цей код дозволить повернути дані. Запишіть його та зберігайте в надійному місці. Більше він не буде показаний.';

  @override
  String get recoveryCodeSaved => 'Код відновлення записано';

  @override
  String get secretKindPin => 'PIN-код';

  @override
  String get secretKindPassword => 'Пароль';

  @override
  String pinTooShort(int min) {
    return 'PIN-код має містити щонайменше $min цифр';
  }

  @override
  String passwordTooShort(int min) {
    return 'Пароль має містити щонайменше $min символів';
  }

  @override
  String get enterPin => 'PIN-код';

  @override
  String get enterPassword => 'Пароль';

  @override
  String get repeatPin => 'Повторіть PIN-код';

  @override
  String get repeatPassword => 'Повторіть пароль';

  @override
  String get secretsDontMatch => 'Значення не збігаються';

  @override
  String get setupTitle => 'Захистіть свої дані';

  @override
  String get setupSubtitle =>
      'Усі дані зберігаються на цьому пристрої в зашифрованому вигляді. Оберіть PIN-код або пароль для розблокування.';

  @override
  String get setupCreate => 'Створити сховище';

  @override
  String get resetSecretTitle => 'Новий PIN-код або пароль';

  @override
  String get resetSecretSubtitle =>
      'Ви розблокували сховище кодом відновлення. Оберіть новий PIN-код або пароль, щоб продовжити.';

  @override
  String get unlockTitle => 'Розблокувати RustyBucket';

  @override
  String get biometricPromptSubtitle => 'Підтвердіть відбитком пальця';

  @override
  String get usePinInstead => 'Використати PIN-код або пароль';

  @override
  String get biometricInvalidated =>
      'Відбитки на пристрої змінено. Розблокуйте PIN-кодом або паролем і знову увімкніть відбиток у налаштуваннях.';

  @override
  String get biometricLockout =>
      'Забагато спроб. Використайте PIN-код або пароль.';

  @override
  String get biometricFailed => 'Розблокування відбитком зараз недоступне';

  @override
  String get enterRecoveryCode => 'Код відновлення';

  @override
  String get unlock => 'Розблокувати';

  @override
  String get useFingerprint => 'Розблокувати відбитком';

  @override
  String get useSecretInstead => 'Використати PIN-код або пароль';

  @override
  String get forgotSecret => 'Забули PIN-код або пароль?';

  @override
  String errUnexpected(String details) {
    return 'Неочікувана помилка: $details';
  }

  @override
  String get errWrongCredentials =>
      'Неправильний PIN-код, пароль або код відновлення';

  @override
  String errTooManyAttempts(int seconds) {
    return 'Забагато спроб. Спробуйте знову через $seconds с.';
  }

  @override
  String get errWeakSecret => 'PIN-код або пароль занадто короткий';

  @override
  String get errVaultLocked => 'Сховище заблоковано';

  @override
  String get errCorrupt => 'Файл даних пошкоджено або його неможливо прочитати';

  @override
  String get errSchemaTooNew =>
      'Ці дані створено новішою версією застосунку. Будь ласка, оновіть його.';

  @override
  String get errNotFound => 'Запис не знайдено. Можливо, його видалено.';

  @override
  String get invalidEmptyName => 'Введіть назву';

  @override
  String get invalidDuplicateName => 'Ця назва вже використовується';

  @override
  String get autoLock => 'Автоблокування';

  @override
  String get autoLockImmediately => 'Одразу';

  @override
  String autoLockSeconds(int count) {
    return 'Через $count с';
  }

  @override
  String autoLockMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Через $count хвилини',
      many: 'Через $count хвилин',
      few: 'Через $count хвилини',
      one: 'Через $count хвилину',
    );
    return '$_temp0';
  }

  @override
  String get changeSecret => 'Змінити PIN-код або пароль';

  @override
  String get aboutAppVersion => 'Версія застосунку';

  @override
  String get aboutCoreVersion => 'Версія ядра';

  @override
  String get aboutSqlcipherVersion => 'Версія SQLCipher';

  @override
  String get aboutSchemaVersion => 'Схема бази даних';

  @override
  String get tabReports => 'Звіти';

  @override
  String get tabSettings => 'Налаштування';

  @override
  String get settingsSecurity => 'Безпека';

  @override
  String get settingsAbout => 'Про застосунок';

  @override
  String get newRecoveryCode => 'Новий код відновлення';

  @override
  String get newRecoveryCodeHint => 'Поточний код перестане діяти';

  @override
  String get newRecoveryCodeConfirm =>
      'Буде створено новий код відновлення, а поточний перестане діяти.';

  @override
  String get lockNow => 'Заблокувати';

  @override
  String get unlockWithFingerprint => 'Розблокування відбитком';

  @override
  String get enableFingerprintTitle => 'Увімкнути розблокування відбитком';

  @override
  String get tabRecords => 'Записи';

  @override
  String get invalidOutOfRange => 'Значення поза допустимими межами';

  @override
  String get aboutCommit => 'Коміт';

  @override
  String get secretChanged => 'PIN-код або пароль змінено';

  @override
  String get presetEngineOil => 'Моторна олива та фільтр';

  @override
  String get presetAirFilter => 'Повітряний фільтр';

  @override
  String get presetCabinFilter => 'Салонний фільтр';

  @override
  String get presetFuelFilter => 'Паливний фільтр';

  @override
  String get presetSparkPlugs => 'Свічки запалювання';

  @override
  String get presetBrakeFluid => 'Гальмівна рідина';

  @override
  String get presetBrakePads => 'Гальмівні колодки';

  @override
  String get presetCoolant => 'Охолоджувальна рідина';

  @override
  String get presetTransmissionFluid => 'Трансмісійна олива';

  @override
  String get presetTimingBelt => 'Ремінь ГРМ';

  @override
  String get vehicles => 'Автомобілі';

  @override
  String get addVehicle => 'Додати автомобіль';

  @override
  String get editVehicle => 'Редагувати автомобіль';

  @override
  String get firstVehicleTitle => 'Додайте перший автомобіль';

  @override
  String get firstVehicleBody =>
      'Записи, ТО та звіти ведуться окремо для кожного автомобіля.';

  @override
  String get vehicleName => 'Назва';

  @override
  String get vehicleNameHint => 'напр. Сімейне авто';

  @override
  String get vehicleMake => 'Марка';

  @override
  String get vehicleModel => 'Модель';

  @override
  String get vehicleYear => 'Рік випуску';

  @override
  String get vehiclePlate => 'Номерний знак';

  @override
  String get vehicleVin => 'VIN';

  @override
  String get distanceUnit => 'Одиниця відстані';

  @override
  String get unitKm => 'км';

  @override
  String get unitMi => 'миль';

  @override
  String get distanceUnitFixed => 'Не можна змінити пізніше';

  @override
  String get currency => 'Валюта';

  @override
  String get currencyHint => 'Три літери, напр. UAH';

  @override
  String get presetTypesTitle => 'Що відстежувати';

  @override
  String get presetTypesHint =>
      'Інтервали можна змінити пізніше в розділі «Типи ТО».';

  @override
  String get archive => 'Архівувати';

  @override
  String get unarchive => 'Повернути з архіву';

  @override
  String get archived => 'В архіві';

  @override
  String get delete => 'Видалити';

  @override
  String deleteNamed(String name) {
    return 'Видалити $name?';
  }

  @override
  String get deleteVehicleBody => 'Усі його записи та типи ТО буде видалено.';

  @override
  String get maintenanceTypes => 'Типи ТО';

  @override
  String get addMaintenanceType => 'Додати тип ТО';

  @override
  String get editMaintenanceType => 'Редагувати тип ТО';

  @override
  String intervalDistance(String unit) {
    return 'Кожні ($unit)';
  }

  @override
  String get intervalMonths => 'Кожні (місяців)';

  @override
  String get intervalHint => 'Заповніть одне або обидва — що настане раніше';

  @override
  String get lastDoneBeforeApp => 'Востаннє до застосунку';

  @override
  String get lastDoneBeforeAppHint => 'Якщо робилося до першого запису тут';

  @override
  String get date => 'Дата';

  @override
  String odometerUnit(String unit) {
    return 'Пробіг ($unit)';
  }

  @override
  String get clear => 'Очистити';

  @override
  String everyDistance(String distance, String unit) {
    return 'кожні $distance $unit';
  }

  @override
  String everyMonths(int count) {
    return 'кожні $count міс.';
  }

  @override
  String get orSeparator => ' або ';

  @override
  String get addMileage => 'Додати пробіг';

  @override
  String get addMaintenance => 'Додати ТО';

  @override
  String get editRecord => 'Редагувати запис';

  @override
  String get recordKindMileage => 'Пробіг';

  @override
  String get recordKindMaintenance => 'ТО';

  @override
  String get odometerRequired => 'Введіть пробіг';

  @override
  String get whatWasDone => 'Що зроблено';

  @override
  String costIn(String currency) {
    return 'Вартість ($currency)';
  }

  @override
  String get notes => 'Нотатки';

  @override
  String get invalidNumber => 'Введіть число';

  @override
  String get noRecords => 'Записів ще немає. Додайте поточний пробіг або ТО.';

  @override
  String get deleteRecordTitle => 'Видалити цей запис?';

  @override
  String get odometerConflictTitle => 'Перевірте пробіг';

  @override
  String odometerConflictEarlier(String date, String odometer) {
    return '$date пробіг був $odometer — більше, ніж зараз.';
  }

  @override
  String odometerConflictLater(String date, String odometer) {
    return '$date пробіг був $odometer — менше, ніж зараз.';
  }

  @override
  String get saveAnyway => 'Все одно зберегти';

  @override
  String get noMaintenanceTypes => 'Для цього автомобіля ще немає типів ТО.';

  @override
  String get latestReading => 'Останній запис';

  @override
  String get estimatedNow => 'Орієнтовно зараз';

  @override
  String get drivingRate => 'Пробіг';

  @override
  String perMonth(String distance, String unit) {
    return '$distance $unit/міс.';
  }

  @override
  String get notEnoughData =>
      'Додавайте пробіг принаймні два тижні, щоб прогнозувати дати за пробігом.';

  @override
  String get statusOverdue => 'Прострочено';

  @override
  String get statusDueSoon => 'Незабаром';

  @override
  String get statusUnknown => 'Коли робилося востаннє? Натисніть, щоб вказати.';

  @override
  String dueOn(String date) {
    return 'До $date';
  }

  @override
  String dueAt(String odometer, String unit) {
    return 'на $odometer $unit';
  }

  @override
  String distanceLeft(String distance, String unit) {
    return 'залишилось $distance $unit';
  }

  @override
  String distanceOver(String distance, String unit) {
    return 'перевищено на $distance $unit';
  }

  @override
  String inDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'через $count дня',
      many: 'через $count днів',
      few: 'через $count дні',
      one: 'через $count день',
      zero: 'сьогодні',
    );
    return '$_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня тому',
      many: '$count днів тому',
      few: '$count дні тому',
      one: '$count день тому',
    );
    return '$_temp0';
  }

  @override
  String lastDone(String date, String odometer, String unit) {
    return 'Востаннє: $date, $odometer $unit';
  }

  @override
  String lastDoneDate(String date) {
    return 'Востаннє: $date';
  }

  @override
  String lastDoneOdometer(String odometer, String unit) {
    return 'Востаннє: $odometer $unit';
  }

  @override
  String get invalidDate => 'Введіть правильну дату';

  @override
  String get invalidCurrencyCode => 'Код валюти — три літери';

  @override
  String get invalidIntervalRequired =>
      'Вкажіть інтервал за пробігом або за часом';

  @override
  String get invalidMaintenanceTypeRequired => 'Оберіть, що зроблено';

  @override
  String get invalidWrongVehicle => 'Цей тип ТО належить іншому автомобілю';

  @override
  String get invalidInUse => 'Використовується в записах. Архівуйте його.';

  @override
  String get trackedItems => 'Відстежувані предмети';

  @override
  String get addTrackedItem => 'Додати предмет';

  @override
  String get editTrackedItem => 'Редагувати предмет';

  @override
  String get trackedItemSlot => 'Група';

  @override
  String get trackedItemSlotHint =>
      'Предмети однієї групи замінюють одне одного, напр. Шини';

  @override
  String initialDistance(String unit) {
    return 'Пробіг до застосунку ($unit)';
  }

  @override
  String get trackedItemsEmpty =>
      'Відстежуйте пробіг на кожному комплекті шин, багажнику на даху тощо.';

  @override
  String get suggestSummerTyres => 'Літні шини';

  @override
  String get suggestWinterTyres => 'Зимові шини';

  @override
  String get suggestRoofRack => 'Багажник на даху';

  @override
  String get slotTyres => 'Шини';

  @override
  String get recordKindTracking => 'Встановлення';

  @override
  String get addTracking => 'Встановити або зняти';

  @override
  String get trackingItem => 'Предмет';

  @override
  String get actionInstall => 'Встановлено';

  @override
  String get actionRemove => 'Знято';

  @override
  String trackingInstalled(String item) {
    return '$item: встановлено';
  }

  @override
  String trackingRemoved(String item) {
    return '$item: знято';
  }

  @override
  String get invalidTrackedItemRequired => 'Оберіть предмет';

  @override
  String get noTrackedItems =>
      'Для цього автомобіля ще немає предметів для відстеження.';

  @override
  String get sectionMaintenance => 'Наступне ТО';

  @override
  String get sectionTracking => 'Відстеження';

  @override
  String get installedNow => 'Встановлено';

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count днів',
      few: '$count дні',
      one: '$count день',
    );
    return '$_temp0';
  }

  @override
  String get spanNow => 'зараз';

  @override
  String beforeApp(String distance, String unit) {
    return 'До застосунку: $distance $unit';
  }

  @override
  String mileageReminderBanner(String date) {
    return 'Пробіг не записувався з $date';
  }

  @override
  String get mileageReminderNever =>
      'Додайте поточний пробіг, щоб почати відстеження';

  @override
  String get mileageReminder => 'Нагадування про пробіг';

  @override
  String get reminderOff => 'Вимкнено';

  @override
  String afterDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Через $count дня без записів',
      many: 'Через $count днів без записів',
      few: 'Через $count дні без записів',
      one: 'Через $count день без записів',
    );
    return '$_temp0';
  }

  @override
  String get notifications => 'Сповіщення';

  @override
  String get notificationsHint => 'Нагадування про пробіг і ТО';

  @override
  String get notifMileageTitle => 'Час записати пробіг';

  @override
  String get notifMileageBody =>
      'Відкрийте RustyBucket і введіть показ одометра.';

  @override
  String get notifMaintenanceTitle => 'Незабаром ТО';

  @override
  String get notifMaintenanceBody =>
      'Відкрийте RustyBucket, щоб побачити, що потрібно зробити.';

  @override
  String get notifChannel => 'Нагадування';

  @override
  String get settingsReminders => 'Нагадування';

  @override
  String get backupChecking => 'Перевірка резервної копії…';

  @override
  String get backupCreating => 'Створення резервної копії…';

  @override
  String get backupEnterPassword => 'Пароль резервної копії';

  @override
  String get backupPasswordHint =>
      'Цей пароль захищає файл резервної копії. Він знадобиться для відновлення; відновити його неможливо.';

  @override
  String get backupPasswordTitle => 'Пароль резервної копії';

  @override
  String get backupRestoring => 'Відновлення…';

  @override
  String get backupSaved => 'Резервну копію збережено';

  @override
  String backupSummary(String date, int vehicles, int records) {
    return 'Створено $date\nАвтомобілі: $vehicles · Записи: $records';
  }

  @override
  String get backupWrongPassword => 'Неправильний пароль резервної копії';

  @override
  String get invalidEmptyPassword => 'Введіть пароль';

  @override
  String restoreDone(int count) {
    return 'Відновлено. Записів: $count';
  }

  @override
  String get restoreMerge => 'Обʼєднати';

  @override
  String get restoreMergeHint =>
      'Додати відсутнє; якщо запис є в обох, залишити новіший';

  @override
  String get restoreReplace => 'Замінити';

  @override
  String get restoreReplaceConfirm =>
      'Усі поточні дані в застосунку буде замінено даними з резервної копії. Цю дію не можна скасувати.';

  @override
  String get restoreReplaceConfirmTitle => 'Замінити всі дані?';

  @override
  String get restoreReplaceHint =>
      'Видалити поточні дані й використати дані з копії';

  @override
  String get restoreTitle => 'Відновлення резервної копії';

  @override
  String get settingsSync => 'Синхронізація';

  @override
  String syncAccount(String login, String server) {
    return '$login на $server';
  }

  @override
  String syncAccountGoogle(String email) {
    return 'Google Диск · $email';
  }

  @override
  String get syncAppPassword => 'Пароль застосунку';

  @override
  String get syncAppPasswordHint =>
      'Створіть його в Nextcloud → Налаштування → Безпека';

  @override
  String get syncCameraDenied =>
      'Для сканування коду потрібен доступ до камери. Натомість можна вставити код.';

  @override
  String get syncClockWarning =>
      'Годинник іншого пристрою поспішає більш ніж на добу. Перевірте дату й час на своїх пристроях.';

  @override
  String get syncCodeCopied => 'Код скопійовано';

  @override
  String get syncConnect => 'Під\'єднати Nextcloud';

  @override
  String get syncConnectAction => 'Під\'єднати';

  @override
  String get syncConnectGoogle => 'Під\'єднати Google Диск';

  @override
  String get syncConnectGoogleHint =>
      'У прихованій папці застосунку, окремо від ваших файлів';

  @override
  String get syncConnectHint => 'Почати синхронізацію даних цього пристрою';

  @override
  String get syncCopyCode => 'Копіювати код';

  @override
  String get syncDeviceName => 'Назва цього пристрою';

  @override
  String syncDeviceRemoved(String name) {
    return '$name вилучено із синхронізації';
  }

  @override
  String get syncDevices => 'Пристрої';

  @override
  String get syncDisconnect => 'Від\'єднати';

  @override
  String get syncDisconnectConfirm =>
      'Припинити синхронізацію на цьому пристрої та вийти? Дані залишаться на цьому та інших пристроях.';

  @override
  String syncErasedOn(String date) {
    return 'Дані стерто $date';
  }

  @override
  String get syncEraseWaiting =>
      'Очікує стирання: відбудеться, щойно пристрій розблокують і він буде в мережі';

  @override
  String get syncEraseWaitingNextcloud =>
      'Очікує стирання: відбудеться, щойно пристрій розблокують і він буде в мережі. Після цього відкличте його пароль застосунку.';

  @override
  String get syncGoogleBrowserDone =>
      'Вхід виконано. Можете закрити цю вкладку й повернутися до RustyBucket.';

  @override
  String get syncGoogleIntro =>
      'RustyBucket бачить лише власну приховану папку на вашому Google Диску, а не ваші файли. Те, що він там зберігає, зашифроване й займає місце у вашому сховищі Google.';

  @override
  String get syncGoogleSignInAgain => 'Увійти в Google знову';

  @override
  String get syncIntro =>
      'Дані шифруються на цьому пристрої ще до відправлення. Nextcloud, RustyLocker чи Google Диск зберігають лише файли, які не можуть прочитати.';

  @override
  String get syncJoinAction => 'Приєднатися';

  @override
  String get syncJoined => 'Готово. Тепер цей пристрій синхронізується.';

  @override
  String get syncJoinWithCode => 'Приєднатися за кодом';

  @override
  String get syncJoinWithCodeHint =>
      'Інший пристрій уже синхронізується: відскануйте або вставте його код';

  @override
  String get syncLogin => 'Логін';

  @override
  String get syncNeverSynced => 'Ще не синхронізовано';

  @override
  String get syncNow => 'Синхронізувати зараз';

  @override
  String get syncPairDevice => 'Додати пристрій';

  @override
  String get syncPairDeviceHint =>
      'Показати код, який інший пристрій сканує, щоб приєднатися';

  @override
  String get syncPairingCode => 'Код підключення';

  @override
  String get syncPairSteps =>
      'На іншому пристрої: встановіть RustyBucket, відкрийте Налаштування → Синхронізація → Приєднатися за кодом і відскануйте цей код або вставте його.';

  @override
  String get syncPairWarning =>
      'Цей код дає повний доступ до ваших фінансових даних. Показуйте його лише своїм пристроям.';

  @override
  String get syncPasteCodeHint => 'Вставте код з іншого пристрою';

  @override
  String get syncRemove => 'Вилучити';

  @override
  String get syncRemovedDevices => 'Вилучені пристрої';

  @override
  String get syncRemoveDevice => 'Вилучити із синхронізації';

  @override
  String syncRemoveDeviceConfirm(String name) {
    return '$name більше не отримуватиме нових синхронізованих даних. Те, що вже є на ньому, залишиться.\n\nСпершу відкличте його пароль застосунку в Nextcloud → Налаштування → Безпека («RustyBucket ($name)»), щоб він більше не мав доступу до сервера.';
  }

  @override
  String syncRemoveDeviceConfirmGoogle(String name) {
    return '$name більше не отримуватиме нових синхронізованих даних. Те, що вже є на ньому, залишиться.\n\nВін і далі бачитиме зашифровані файли на Google Диску, але не зможе прочитати нічого, записаного після видалення.';
  }

  @override
  String syncRemoveDeviceEraseConfirm(String name) {
    return '$name більше не отримуватиме нових синхронізованих даних і стере все, що RustyBucket зберігає на ньому, щойно його розблокують і він буде в мережі. Те, що він ще не синхронізував, буде втрачено; синхронізоване залишиться в групі.\n\nНе відкликайте його пароль застосунку в Nextcloud, доки тут не з\'явиться, що дані стерто: щоб дізнатися про стирання, пристрій має дістатися до сервера.';
  }

  @override
  String syncRemoveDeviceEraseConfirmGoogle(String name) {
    return '$name більше не отримуватиме нових синхронізованих даних і стере все, що RustyBucket зберігає на ньому, щойно його розблокують і він буде в мережі. Те, що він ще не синхронізував, буде втрачено; синхронізоване залишиться в групі.';
  }

  @override
  String syncRemoveDeviceTitle(String name) {
    return 'Вилучити $name?';
  }

  @override
  String get syncRemoveEraseOption => 'Також стерти його дані RustyBucket';

  @override
  String get syncRunning => 'Синхронізація…';

  @override
  String get syncScanCode => 'Сканувати QR-код';

  @override
  String get syncServerUrl => 'Адреса сервера';

  @override
  String get syncServerUrlHint => 'напр. cloud.example.com';

  @override
  String get syncSignInBrowser => 'Увійти через браузер';

  @override
  String get syncSignInGoogle => 'Увійти через Google';

  @override
  String syncSignInToJoin(String server) {
    return 'Увійдіть на $server, щоб приєднатися';
  }

  @override
  String syncSignInToJoinGoogle(String email) {
    return 'Щоб приєднатися, увійдіть у Google як $email';
  }

  @override
  String get syncStarted =>
      'Синхронізацію ввімкнено. Додайте інші пристрої за кодом.';

  @override
  String get syncStartNew => 'Почати синхронізацію з даними цього пристрою';

  @override
  String get syncStartNewHint => 'Інші пристрої потім приєднаються за кодом';

  @override
  String get syncThisDevice => 'Цей пристрій';

  @override
  String syncTileLastSync(String time) {
    return 'Остання синхронізація $time';
  }

  @override
  String get syncUseAppPassword => 'Використати пароль застосунку';

  @override
  String get syncWaitingForBrowser =>
      'Завершіть вхід у браузері й поверніться сюди.';

  @override
  String get syncTileNotSetUp =>
      'Тримайте пристрої узгодженими через Nextcloud чи Google Диск';

  @override
  String get createBackup => 'Створити резервну копію';

  @override
  String get createBackupHint => 'Зашифрований файл, захищений окремим паролем';

  @override
  String get restoreFromBackup => 'Відновити з резервної копії';

  @override
  String get restoreFromBackupHint =>
      'Обʼєднати з поточними даними або замінити їх';

  @override
  String get settingsBackup => 'Резервна копія';

  @override
  String get erasedTitle => 'Дані стерто';

  @override
  String erasedBody(String name) {
    return 'Пристрій $name вилучив цей пристрій із синхронізації, і дані RustyBucket на ньому стерто.';
  }

  @override
  String get erasedBodyUnknown =>
      'Інший пристрій вилучив цей пристрій із синхронізації, і дані RustyBucket на ньому стерто.';

  @override
  String get invalidNotABackup =>
      'Цей файл не є резервною копією RustyBucket або пошкоджений';

  @override
  String get errSyncOffline =>
      'Не вдається з\'єднатися із сервером. Перевірте підключення.';

  @override
  String get errSyncUnauthorized =>
      'Nextcloud відхилив вхід. Від\'єднайтеся й увійдіть знову.';

  @override
  String get errSyncServerFull => 'Сховище для синхронізації заповнене.';

  @override
  String get errSyncServer =>
      'Сервер повідомив про помилку. Спробуйте пізніше.';

  @override
  String get errSyncProtocol =>
      'Сервер відповів неочікувано. Це сервер Nextcloud?';

  @override
  String get errSyncCertificateExpired =>
      'Сертифікат сервера прострочений. Оновіть його на сервері, до того RustyBucket не під\'єднається.';

  @override
  String get errSyncCertificateUntrusted =>
      'Сертифікат сервера не довірений. RustyBucket під\'єднується лише до серверів із дійсним сертифікатом.';

  @override
  String get errSyncInsecure => 'Використовуйте адресу https://.';

  @override
  String get errSyncWrongKey =>
      'Код не відповідає даним синхронізації на сервері.';

  @override
  String get errSyncGroupMissing =>
      'Цю синхронізацію не знайдено на сервері. Її видалено чи ви увійшли в інший обліковий запис?';

  @override
  String get errSyncCorrupt => 'Дані синхронізації на сервері пошкоджені.';

  @override
  String get errSyncUpdateRequired =>
      'Інший пристрій має новішу версію RustyBucket. Оновіть застосунок, щоб продовжити синхронізацію.';

  @override
  String get errSyncMissingData =>
      'Частина даних синхронізації відсутня на сервері. Спробуйте пізніше.';

  @override
  String get errSyncInvalidCode => 'Це не код підключення RustyBucket.';

  @override
  String get errSyncWrongServer =>
      'Цей код належить іншому серверу Nextcloud. Спочатку від\'єднайтеся.';

  @override
  String get errSyncNotConfigured =>
      'Синхронізацію на цьому пристрої не налаштовано.';

  @override
  String get errSyncNotFound => 'Не знайдено на сервері. Перевірте адресу.';

  @override
  String get errSyncRemoved =>
      'Цей пристрій вилучено із синхронізації на іншому пристрої. Від\'єднайтеся; щоб знову синхронізуватися, приєднайтеся за новим кодом.';

  @override
  String get errSyncRotationUntrusted =>
      'Не вдалося перевірити зміну ключа на сервері, тож синхронізацію зупинено для захисту ваших даних.';

  @override
  String get errSyncGoogleSignIn => 'Google просить увійти знову.';

  @override
  String get errSyncWrongAccount =>
      'Цей код належить іншому обліковому запису Google. Спочатку від\'єднайтеся.';

  @override
  String get errSyncWrongStorage =>
      'Цей код для іншого сховища (Nextcloud чи Google Диск). Спочатку від\'єднайтеся.';

  @override
  String get errSyncCancelled => 'Вхід скасовано.';

  @override
  String get errSyncErased =>
      'Цей пристрій вилучено із синхронізації, а його дані стерто.';

  @override
  String get syncJoinExisting => 'Приєднатися до синхронізації';

  @override
  String get fuelUnit => 'Одиниця пального';

  @override
  String get unitLitre => 'л';

  @override
  String get unitGallon => 'гал';

  @override
  String get unitKwh => 'кВт·год';

  @override
  String consumptionPer100(String value, String fuel, String distance) {
    return '$value $fuel/100 $distance';
  }

  @override
  String consumptionMpg(String value) {
    return '$value миль/гал';
  }

  @override
  String consumptionPerUnit(String value, String distance, String fuel) {
    return '$value $distance/$fuel';
  }

  @override
  String get recordKindFuel => 'Пальне';

  @override
  String get recordKindExpense => 'Витрата';

  @override
  String get categoryInsurance => 'Страховка';

  @override
  String get categoryTax => 'Податок';

  @override
  String get categoryParking => 'Паркування';

  @override
  String get categoryWash => 'Мийка';

  @override
  String get categoryParts => 'Запчастини';

  @override
  String get categoryTolls => 'Платні дороги';

  @override
  String get categoryFines => 'Штрафи';

  @override
  String get categoryOther => 'Інше';

  @override
  String get addFuel => 'Заправка';

  @override
  String get addExpense => 'Витрата';

  @override
  String odometerOptional(String unit) {
    return 'Пробіг ($unit, необов’язково)';
  }

  @override
  String fuelQuantity(String unit) {
    return 'Кількість ($unit)';
  }

  @override
  String get invalidFuelQuantityRequired => 'Вкажіть, скільки заправлено';

  @override
  String get fuelFull => 'Повний бак';

  @override
  String get fuelFullHint =>
      'Заправлено доверху: витрата рахується між повними баками';

  @override
  String get fuelMissed => 'Пропущено попередні заправки';

  @override
  String get fuelMissedHint => 'Деякі заправки перед цією не внесено';

  @override
  String get expenseCategory => 'Категорія';

  @override
  String get invalidCostRequired => 'Вкажіть суму';

  @override
  String pricePerUnit(String price, String unit) {
    return '$price за $unit';
  }

  @override
  String get invalidFuelUnitInUse =>
      'Одиницю пального не можна змінити, коли вже є заправки';

  @override
  String get fuelPartial => 'неповна';

  @override
  String get sectionFuel => 'Пальне';

  @override
  String get sectionCosts => 'Витрати';

  @override
  String fuelAverageOver(String distance, String unit) {
    return 'Середня на $distance $unit';
  }

  @override
  String get fuelNeedsTwoFull =>
      'Для витрати потрібні дві заправки до повного баку';

  @override
  String fuelLastSpan(String from, String to) {
    return 'Остання: $from – $to';
  }

  @override
  String fuelBought(String quantity, String unit, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count заправки',
      many: '$count заправок',
      few: '$count заправки',
      one: '$count заправку',
    );
    return '$quantity $unit за $_temp0';
  }

  @override
  String pricePerUnitAverage(String price, String unit) {
    return 'у середньому $price за $unit';
  }

  @override
  String get costsLast12Months => 'Останні 12 місяців';

  @override
  String get costsAllTime => 'За весь час';

  @override
  String costPer100(String amount, String unit) {
    return '$amount на 100 $unit';
  }

  @override
  String fuelCostPer100(String amount, String unit) {
    return 'Пальне: $amount на 100 $unit';
  }

  @override
  String get exportCsv => 'Експорт у CSV';

  @override
  String get exportCsvHint => 'Записи у файл для таблиць';

  @override
  String get vehicle => 'Авто';

  @override
  String get allVehicles => 'Усі авто';

  @override
  String get exportFrom => 'Від';

  @override
  String get exportTo => 'До';

  @override
  String get exportAnyDate => 'Будь-коли';

  @override
  String get exportKinds => 'Записи';

  @override
  String get exportHint =>
      'Один рядок на запис, усі види в одному файлі. Суми у валюті авто, відстані в його одиницях.';

  @override
  String get exportSave => 'Експортувати';

  @override
  String exportDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Експортовано $count запису',
      many: 'Експортовано $count записів',
      few: 'Експортовано $count записи',
      one: 'Експортовано $count запис',
      zero: 'Експортовано, записів не знайдено',
    );
    return '$_temp0';
  }

  @override
  String get recordKindRepair => 'Ремонт';

  @override
  String get addRepair => 'Ремонт або доробка';

  @override
  String get repairTitle => 'Що зроблено';

  @override
  String get repairTitleHintRepair => 'напр. Замінено генератор';

  @override
  String get repairTitleHintUpgrade => 'напр. Встановлено відеореєстратор';

  @override
  String get invalidRepairTitleRequired => 'Вкажіть, що зроблено';

  @override
  String get repairWorkRepair => 'Ремонт';

  @override
  String get repairWorkUpgrade => 'Доробка';

  @override
  String get costsRepairs => 'Ремонти';

  @override
  String get costsUpgrades => 'Доробки';

  @override
  String get odometerEstimated =>
      'Залиште порожнім, якщо невідомо: буде використано оцінку';

  @override
  String get syncConnectLocker => 'Підключити RustyLocker';

  @override
  String get syncConnectLockerHint => 'Власний сервер синхронізації';

  @override
  String get syncLockerIntro =>
      'Увійдіть з обліковим записом RustyLocker. Пароль потрібен лише раз: сервер дає цьому пристрою власний доступ, який можна відкликати на вебсторінці RustyLocker у розділі «Пристрої».';

  @override
  String get syncLockerServerHint => 'напр. locker.example.com:8443';

  @override
  String get syncPassword => 'Пароль';

  @override
  String get syncLiveSynced => 'Отримано зміни з іншого пристрою';

  @override
  String get errSyncLockerUnauthorized =>
      'RustyLocker відхилив вхід. Перевірте логін і пароль або від\'єднайтеся й увійдіть знову.';

  @override
  String get errSyncLockerProtocol =>
      'Сервер відповів неочікувано. Це сервер RustyLocker?';

  @override
  String syncRemoveDeviceConfirmLocker(String name) {
    return '$name більше не отримуватиме нічого з синхронізації. Те, що вже є на ньому, залишиться.\n\nСпершу відкличте його на вебсторінці RustyLocker у розділі «Пристрої» («RustyBucket on $name»), щоб він більше не мав доступу до сервера.';
  }

  @override
  String syncRemoveDeviceEraseConfirmLocker(String name) {
    return '$name більше не отримуватиме нічого з синхронізації, а наступного разу, коли його розблокують і він буде в мережі, зітре все, що RustyBucket на ньому зберігає. Те, що він ще не синхронізував, буде втрачено; синхронізоване залишиться в групі.\n\nНе відкликайте його в RustyLocker, доки він не позначиться тут як стертий: він має дістатися сервера, щоб дізнатися про стирання.';
  }
}
