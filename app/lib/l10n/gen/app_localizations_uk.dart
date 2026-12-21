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
  String get recordsEmpty =>
      'Записів ще немає. Автомобілі та записи з\'являться в наступному оновленні.';

  @override
  String get reportsEmpty =>
      'Тут з\'являться найближчі ТО та підсумки відстеження.';

  @override
  String get aboutCommit => 'Коміт';

  @override
  String get secretChanged => 'PIN-код або пароль змінено';
}
