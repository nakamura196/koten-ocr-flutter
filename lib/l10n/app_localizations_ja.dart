// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'KotenOCR';

  @override
  String get loadingModels => 'OCRモデルを読み込み中...';

  @override
  String get initError => '初期化エラー';

  @override
  String get camera => 'カメラ';

  @override
  String get gallery => 'ギャラリー';

  @override
  String get flash => 'フラッシュ';

  @override
  String get history => '履歴';

  @override
  String get settings => '設定';

  @override
  String get crop => 'トリミング';

  @override
  String get skipCrop => 'スキップ';

  @override
  String get cancel => 'キャンセル';

  @override
  String get confirm => '確認';

  @override
  String get reCrop => '再トリミング';

  @override
  String get runOcr => 'OCR実行';

  @override
  String get recognizingText => 'テキストを認識中...';

  @override
  String get back => '戻る';

  @override
  String get boxesToggle => 'ボックス';

  @override
  String get regions => '領域';

  @override
  String get copy => 'コピー';

  @override
  String get copied => 'コピーしました';

  @override
  String get shareText => 'テキストを共有';

  @override
  String get exportTxt => 'TXTエクスポート';

  @override
  String get exportPdf => 'PDFエクスポート';

  @override
  String get tabOcr => 'OCR結果';

  @override
  String get tabTranslation => '現代語訳';

  @override
  String get translateButton => '現代語訳';

  @override
  String get retranslateButton => '再翻訳';

  @override
  String get translating => '翻訳中...';

  @override
  String get translationEmpty => '現代語訳がまだありません';

  @override
  String get translationNoKeyTitle => 'APIキーが必要です';

  @override
  String get translationNoKeyMessage => '設定画面でOpenAI互換APIキーを登録してください。';

  @override
  String get translationOpenSettings => '設定を開く';

  @override
  String get editDetectionTitle => 'テキスト編集';

  @override
  String get editCancel => 'キャンセル';

  @override
  String get editSave => '保存';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsAbout => 'このアプリについて';

  @override
  String get settingsVersion => 'バージョン';

  @override
  String get settingsTranslationApi => '現代語訳';

  @override
  String get settingsTranslationNav => '現代語訳設定';

  @override
  String get settingsCamera => 'カメラ';

  @override
  String get settingsSaveToLibrary => '写真ライブラリに保存';

  @override
  String get settingsTheme => '外観';

  @override
  String get themeSystem => 'システム';

  @override
  String get themeLight => 'ライト';

  @override
  String get themeDark => 'ダーク';

  @override
  String get settingsLanguage => '言語';

  @override
  String get languageSystem => 'システム';

  @override
  String get languageJa => '日本語';

  @override
  String get languageEn => '英語';

  @override
  String get settingsTipjar => 'サポート';

  @override
  String get tipjarNavTitle => 'チップジャー';

  @override
  String get settingsLicenses => 'ライセンス';

  @override
  String get settingsLinks => 'リンク';

  @override
  String get historyTitle => '履歴';

  @override
  String get historyEmpty => 'スキャン履歴はまだありません';

  @override
  String get historyDeleteAll => 'すべて削除';

  @override
  String get historyDeleteAllTitle => '全履歴を削除';

  @override
  String get historyDeleteAllMessage => 'すべてのスキャン履歴を削除しますか？この操作は取り消せません。';

  @override
  String get historyRegions => '領域';

  @override
  String get historyTranslatedBadge => '翻訳済';

  @override
  String get onboardingWelcome => 'KotenOCRへようこそ';

  @override
  String get onboardingDescription =>
      '古典日本語テキスト（くずし字）のOCRアプリ。NDL古典籍OCR-Liteを搭載し、完全にオンデバイスで動作します。';

  @override
  String get onboardingGetStarted => 'はじめる';

  @override
  String get translationProvider => 'APIプロバイダ';

  @override
  String get translationApiKey => 'APIキー';

  @override
  String get translationEndpoint => 'エンドポイントURL';

  @override
  String get translationModel => 'モデル';

  @override
  String get translationLevel => '翻訳レベル';

  @override
  String get translationTargetLanguage => '翻訳先言語';

  @override
  String get providerOpenrouter => 'OpenRouter';

  @override
  String get providerOpenai => 'OpenAI';

  @override
  String get providerCustom => 'カスタム';

  @override
  String get levelGeneral => '一般向け';

  @override
  String get levelGeneralDesc => 'わかりやすい現代語訳と簡単な解説';

  @override
  String get levelStudent => '学生向け';

  @override
  String get levelStudentDesc => '正確な訳と語注・文法解説';

  @override
  String get levelResearcher => '研究者向け';

  @override
  String get levelResearcherDesc => '原文に忠実な直訳と詳細な注釈';

  @override
  String get targetLangJa => '日本語（現代語）';

  @override
  String get targetLangEn => 'English';

  @override
  String get close => '閉じる';

  @override
  String get ok => 'OK';

  @override
  String get languageRestartTitle => '再起動が必要です';

  @override
  String get languageRestartMessage => '言語の変更を適用するにはアプリを再起動してください。';

  @override
  String get noCamera => 'カメラが利用できません';

  @override
  String get noCameraMessage => 'このデバイスにはカメラがないか、カメラへのアクセスが拒否されました。';

  @override
  String get tipjarTitle => '応援する';

  @override
  String get tipjarDescription =>
      'KotenOCRは無料でお使いいただけます。開発を応援していただける方は、チップを贈ることができます。';

  @override
  String get tipjarThanks => 'ありがとうございます！応援に感謝します。';

  @override
  String get tipjarNoProducts => '現在利用可能な商品がありません';

  @override
  String get ocrModeKoten => '古典籍 OCR';

  @override
  String get ocrModeNdl => '近代 OCR';

  @override
  String get loadingModelsSwitch => 'モデルを読み込み中...';
}
