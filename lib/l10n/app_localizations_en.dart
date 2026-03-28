// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'KotenOCR';

  @override
  String get loadingModels => 'Loading OCR Models...';

  @override
  String get initError => 'Initialization Error';

  @override
  String get camera => 'Camera';

  @override
  String get gallery => 'Gallery';

  @override
  String get flash => 'Flash';

  @override
  String get history => 'History';

  @override
  String get settings => 'Settings';

  @override
  String get crop => 'Crop';

  @override
  String get skipCrop => 'Skip';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get reCrop => 'Re-crop';

  @override
  String get runOcr => 'Run OCR';

  @override
  String get recognizingText => 'Recognizing text...';

  @override
  String get back => 'Back';

  @override
  String get boxesToggle => 'Boxes';

  @override
  String get regions => 'regions';

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get shareText => 'Share Text';

  @override
  String get exportTxt => 'Export TXT';

  @override
  String get exportPdf => 'Export PDF';

  @override
  String get tabOcr => 'OCR Results';

  @override
  String get tabTranslation => 'Translation';

  @override
  String get translateButton => 'Translate';

  @override
  String get retranslateButton => 'Re-translate';

  @override
  String get translating => 'Translating...';

  @override
  String get translationEmpty => 'No translation yet';

  @override
  String get translationNoKeyTitle => 'API Key Required';

  @override
  String get translationNoKeyMessage =>
      'Please register an OpenAI-compatible API key in Settings.';

  @override
  String get translationOpenSettings => 'Open Settings';

  @override
  String get editDetectionTitle => 'Edit Text';

  @override
  String get editCancel => 'Cancel';

  @override
  String get editSave => 'Save';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsVersion => 'Version';

  @override
  String get settingsTranslationApi => 'Translation';

  @override
  String get settingsTranslationNav => 'Translation Settings';

  @override
  String get settingsCamera => 'Camera';

  @override
  String get settingsSaveToLibrary => 'Save to Photo Library';

  @override
  String get settingsTheme => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageJa => 'Japanese';

  @override
  String get languageEn => 'English';

  @override
  String get settingsTipjar => 'Support Us';

  @override
  String get tipjarNavTitle => 'Tip Jar';

  @override
  String get settingsLicenses => 'Licenses';

  @override
  String get settingsLinks => 'Links';

  @override
  String get historyTitle => 'History';

  @override
  String get historyEmpty => 'No scan history yet';

  @override
  String get historyDeleteAll => 'Delete All';

  @override
  String get historyDeleteAllTitle => 'Delete All History';

  @override
  String get historyDeleteAllMessage =>
      'Are you sure you want to delete all scan history? This cannot be undone.';

  @override
  String get historyRegions => 'regions';

  @override
  String get historyTranslatedBadge => 'Translated';

  @override
  String get onboardingWelcome => 'Welcome to KotenOCR';

  @override
  String get onboardingDescription =>
      'OCR for classical Japanese texts (kuzushiji). Powered by NDL古典籍OCR-Lite, running entirely on-device.';

  @override
  String get onboardingGetStarted => 'Get Started';

  @override
  String get translationProvider => 'API Provider';

  @override
  String get translationApiKey => 'API Key';

  @override
  String get translationEndpoint => 'Endpoint URL';

  @override
  String get translationModel => 'Model';

  @override
  String get translationLevel => 'Translation Level';

  @override
  String get translationTargetLanguage => 'Target Language';

  @override
  String get providerOpenrouter => 'OpenRouter';

  @override
  String get providerOpenai => 'OpenAI';

  @override
  String get providerCustom => 'Custom';

  @override
  String get levelGeneral => 'General';

  @override
  String get levelGeneralDesc =>
      'Simple modern translation with brief commentary';

  @override
  String get levelStudent => 'Student';

  @override
  String get levelStudentDesc =>
      'Accurate translation with vocabulary and grammar notes';

  @override
  String get levelResearcher => 'Researcher';

  @override
  String get levelResearcherDesc =>
      'Literal translation with detailed glossary and analysis';

  @override
  String get targetLangJa => 'Japanese (Modern)';

  @override
  String get targetLangEn => 'English';

  @override
  String get close => 'Close';

  @override
  String get ok => 'OK';

  @override
  String get languageRestartTitle => 'Restart Required';

  @override
  String get languageRestartMessage =>
      'Please restart the app to apply the language change.';

  @override
  String get noCamera => 'Camera not available';

  @override
  String get noCameraMessage =>
      'This device does not have a camera or camera access was denied.';

  @override
  String get tipjarTitle => 'Support Us';

  @override
  String get tipjarDescription =>
      'KotenOCR is free to use. If you\'d like to support development, you can leave a tip.';

  @override
  String get tipjarThanks => 'Thank you! Your support means a lot.';

  @override
  String get tipjarNoProducts => 'No products available at this time';

  @override
  String get ocrModeKoten => 'Classical OCR';

  @override
  String get ocrModeNdl => 'Modern OCR';

  @override
  String get loadingModelsSwitch => 'Loading models...';
}
