# KotenOCR Flutter — TODO

## バグ修正

- [ ] **トリミング画面のボタンが押せない（iOS）** — `image_cropper`（TOCropViewController）のボタンがiPhoneのホームインジケーター/セーフエリアに重なっている可能性。`IOSUiSettings`の設定見直し、またはカスタムクロップUIへの移行を検討
- [ ] **カメラ権限フロー** — iOS版と同様に、オンボーディングPage 2で権限ステータスに応じた表示（許可済み/拒否済み/未設定）を行い、設定画面にもカメラ権限管理を追加

## 機能追加

- [ ] **ローカルAI対応（Apple Foundation Models）** — MethodChannelを使ってSwift側でFoundation Modelsを呼び出し、Flutter側から利用可能にする。iOS 26+限定
- [ ] **App Store Connect登録** — Bundle ID `com.nakamura196.kotenOcr` でアプリを新規登録し、TestFlight配信を可能にする
- [ ] **ITSAppUsesNonExemptEncryption** — Info.plistに追加してExport Complianceの手動設定をスキップ
- [ ] **PDF Export** — `pdf`パッケージを使ったPDFエクスポート機能の実装（result_view.dartのTODO）

## UI/UX改善

- [ ] **ローカライゼーション** — 各Viewに多数の`// TODO: Localize`が残っている。`app_en.arb`/`app_ja.arb`のキーを追加し、ハードコードされた日本語・英語文字列を置き換え
- [ ] **バージョン情報の動的取得** — settings_view.dartでハードコード`1.0.0 (1)`をPackageInfoから取得
- [ ] **リンクのURL起動** — settings_view.dartのNDL Lab GitHubリンクが未実装（`url_launcher`パッケージ追加）
- [ ] **CocoaPods static framework対応** — Podfileの`use_frameworks! :linkage => :static`が必要（onnxruntime対応済み）

## テスト・品質

- [ ] 実機テスト（iPhone / Android）
- [ ] カメラ権限の拒否→設定画面からの復帰フロー
- [ ] 大きな画像のメモリ管理
- [ ] Android固有の調整（ProGuardルール等）
