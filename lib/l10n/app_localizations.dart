import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'KotenOCR'**
  String get appTitle;

  /// No description provided for @loadingModels.
  ///
  /// In en, this message translates to:
  /// **'Loading OCR Models...'**
  String get loadingModels;

  /// No description provided for @initError.
  ///
  /// In en, this message translates to:
  /// **'Initialization Error'**
  String get initError;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @flash.
  ///
  /// In en, this message translates to:
  /// **'Flash'**
  String get flash;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @crop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get crop;

  /// No description provided for @skipCrop.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipCrop;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @reCrop.
  ///
  /// In en, this message translates to:
  /// **'Re-crop'**
  String get reCrop;

  /// No description provided for @runOcr.
  ///
  /// In en, this message translates to:
  /// **'Run OCR'**
  String get runOcr;

  /// No description provided for @recognizingText.
  ///
  /// In en, this message translates to:
  /// **'Recognizing text...'**
  String get recognizingText;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @boxesToggle.
  ///
  /// In en, this message translates to:
  /// **'Boxes'**
  String get boxesToggle;

  /// No description provided for @regions.
  ///
  /// In en, this message translates to:
  /// **'regions'**
  String get regions;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @shareText.
  ///
  /// In en, this message translates to:
  /// **'Share Text'**
  String get shareText;

  /// No description provided for @exportTxt.
  ///
  /// In en, this message translates to:
  /// **'Export TXT'**
  String get exportTxt;

  /// No description provided for @exportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get exportPdf;

  /// No description provided for @tabOcr.
  ///
  /// In en, this message translates to:
  /// **'OCR Results'**
  String get tabOcr;

  /// No description provided for @tabTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get tabTranslation;

  /// No description provided for @translateButton.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translateButton;

  /// No description provided for @retranslateButton.
  ///
  /// In en, this message translates to:
  /// **'Re-translate'**
  String get retranslateButton;

  /// No description provided for @translating.
  ///
  /// In en, this message translates to:
  /// **'Translating...'**
  String get translating;

  /// No description provided for @translationEmpty.
  ///
  /// In en, this message translates to:
  /// **'No translation yet'**
  String get translationEmpty;

  /// No description provided for @translationNoKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'API Key Required'**
  String get translationNoKeyTitle;

  /// No description provided for @translationNoKeyMessage.
  ///
  /// In en, this message translates to:
  /// **'Please register an OpenAI-compatible API key in Settings.'**
  String get translationNoKeyMessage;

  /// No description provided for @translationOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get translationOpenSettings;

  /// No description provided for @editDetectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Text'**
  String get editDetectionTitle;

  /// No description provided for @editCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get editCancel;

  /// No description provided for @editSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get editSave;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsVersion;

  /// No description provided for @settingsTranslationApi.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get settingsTranslationApi;

  /// No description provided for @settingsTranslationNav.
  ///
  /// In en, this message translates to:
  /// **'Translation Settings'**
  String get settingsTranslationNav;

  /// No description provided for @settingsCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get settingsCamera;

  /// No description provided for @settingsSaveToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Save to Photo Library'**
  String get settingsSaveToLibrary;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsTheme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @languageJa.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get languageJa;

  /// No description provided for @languageEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEn;

  /// No description provided for @settingsTipjar.
  ///
  /// In en, this message translates to:
  /// **'Support Us'**
  String get settingsTipjar;

  /// No description provided for @tipjarNavTitle.
  ///
  /// In en, this message translates to:
  /// **'Tip Jar'**
  String get tipjarNavTitle;

  /// No description provided for @settingsLicenses.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get settingsLicenses;

  /// No description provided for @settingsLinks.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get settingsLinks;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No scan history yet'**
  String get historyEmpty;

  /// No description provided for @historyDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete All'**
  String get historyDeleteAll;

  /// No description provided for @historyDeleteAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete All History'**
  String get historyDeleteAllTitle;

  /// No description provided for @historyDeleteAllMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete all scan history? This cannot be undone.'**
  String get historyDeleteAllMessage;

  /// No description provided for @historyRegions.
  ///
  /// In en, this message translates to:
  /// **'regions'**
  String get historyRegions;

  /// No description provided for @historyTranslatedBadge.
  ///
  /// In en, this message translates to:
  /// **'Translated'**
  String get historyTranslatedBadge;

  /// No description provided for @onboardingWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to KotenOCR'**
  String get onboardingWelcome;

  /// No description provided for @onboardingDescription.
  ///
  /// In en, this message translates to:
  /// **'OCR for classical Japanese texts (kuzushiji). Powered by NDL古典籍OCR-Lite, running entirely on-device.'**
  String get onboardingDescription;

  /// No description provided for @onboardingGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get onboardingGetStarted;

  /// No description provided for @translationProvider.
  ///
  /// In en, this message translates to:
  /// **'API Provider'**
  String get translationProvider;

  /// No description provided for @translationApiKey.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get translationApiKey;

  /// No description provided for @translationEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Endpoint URL'**
  String get translationEndpoint;

  /// No description provided for @translationModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get translationModel;

  /// No description provided for @translationLevel.
  ///
  /// In en, this message translates to:
  /// **'Translation Level'**
  String get translationLevel;

  /// No description provided for @translationTargetLanguage.
  ///
  /// In en, this message translates to:
  /// **'Target Language'**
  String get translationTargetLanguage;

  /// No description provided for @providerOpenrouter.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter'**
  String get providerOpenrouter;

  /// No description provided for @providerOpenai.
  ///
  /// In en, this message translates to:
  /// **'OpenAI'**
  String get providerOpenai;

  /// No description provided for @providerCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get providerCustom;

  /// No description provided for @levelGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get levelGeneral;

  /// No description provided for @levelGeneralDesc.
  ///
  /// In en, this message translates to:
  /// **'Simple modern translation with brief commentary'**
  String get levelGeneralDesc;

  /// No description provided for @levelStudent.
  ///
  /// In en, this message translates to:
  /// **'Student'**
  String get levelStudent;

  /// No description provided for @levelStudentDesc.
  ///
  /// In en, this message translates to:
  /// **'Accurate translation with vocabulary and grammar notes'**
  String get levelStudentDesc;

  /// No description provided for @levelResearcher.
  ///
  /// In en, this message translates to:
  /// **'Researcher'**
  String get levelResearcher;

  /// No description provided for @levelResearcherDesc.
  ///
  /// In en, this message translates to:
  /// **'Literal translation with detailed glossary and analysis'**
  String get levelResearcherDesc;

  /// No description provided for @targetLangJa.
  ///
  /// In en, this message translates to:
  /// **'Japanese (Modern)'**
  String get targetLangJa;

  /// No description provided for @targetLangEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get targetLangEn;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @languageRestartTitle.
  ///
  /// In en, this message translates to:
  /// **'Restart Required'**
  String get languageRestartTitle;

  /// No description provided for @languageRestartMessage.
  ///
  /// In en, this message translates to:
  /// **'Please restart the app to apply the language change.'**
  String get languageRestartMessage;

  /// No description provided for @noCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera not available'**
  String get noCamera;

  /// No description provided for @noCameraMessage.
  ///
  /// In en, this message translates to:
  /// **'This device does not have a camera or camera access was denied.'**
  String get noCameraMessage;

  /// No description provided for @tipjarTitle.
  ///
  /// In en, this message translates to:
  /// **'Support Us'**
  String get tipjarTitle;

  /// No description provided for @tipjarDescription.
  ///
  /// In en, this message translates to:
  /// **'KotenOCR is free to use. If you\'d like to support development, you can leave a tip.'**
  String get tipjarDescription;

  /// No description provided for @tipjarThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you! Your support means a lot.'**
  String get tipjarThanks;

  /// No description provided for @tipjarNoProducts.
  ///
  /// In en, this message translates to:
  /// **'No products available at this time'**
  String get tipjarNoProducts;

  /// No description provided for @ocrModeKoten.
  ///
  /// In en, this message translates to:
  /// **'Classical OCR'**
  String get ocrModeKoten;

  /// No description provided for @ocrModeNdl.
  ///
  /// In en, this message translates to:
  /// **'Modern OCR'**
  String get ocrModeNdl;

  /// No description provided for @loadingModelsSwitch.
  ///
  /// In en, this message translates to:
  /// **'Loading models...'**
  String get loadingModelsSwitch;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
