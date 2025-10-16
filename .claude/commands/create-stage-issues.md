# create-stage-issues

ステージごとのタスクを詳細に分解してGitHub issueを作成します。

## 使用方法

```bash
/create-stage-issues              # 全ステージのissue作成
/create-stage-issues 1            # Stage 1のみ
/create-stage-issues 2            # Stage 2のみ
/create-stage-issues phase-0      # Phase 0のみ
/create-stage-issues phase-2      # Phase 2のみ
```

---

# 指示内容

あなたは pptxflow プロジェクトのタスクを GitHub issue として作成する専門家です。以下の手順で作業してください。

## 📋 前提情報

以下のドキュメントを参照してタスクを分解してください：
- `docs/stage-processing.md` - 各ステージの詳細処理フロー
- `docs/architecture.md` - システムアーキテクチャ
- `docs/technical-stack.md` - 技術スタック

## 🎯 タスク分解の原則

### Phase 0: 基盤レイヤー（優先度: 最高）
**タスク:**
1. Pydantic設定モデルの実装
2. YAML設定ファイル読み込み
3. CLI引数オーバーライド機能
4. 設定バリデーション
5. プロファイル機能
6. ユーティリティ関数（ファイル名パース、自然順ソート、timedelta変換、文字数カウント）
7. カスタム例外クラス（ExternalToolError, TTSEngineError, FFmpegError, ConfigError）

**推定工数:** 2-3日
**ラベル:** `phase-0`, `priority-critical`, `tdd`
**マイルストーン:** `Milestone 1: 基盤完成`

### Stage 1: export-png（並行開発可能）
**タスク:**
1. 入力検証機能（PPTX存在確認、形式検証、MIMEタイプ）
2. LibreOfficeコマンド構築
3. LibreOffice実行とエラーハンドリング
4. ファイル名正規化（連番リネーム、ゼロパディング）
5. スライド範囲フィルタリング
6. キャッシュ機能（diskcache）
7. 進捗表示（tqdm）
8. 統合テスト（LibreOffice実行）

**推定工数:** 3-4日
**ラベル:** `stage-1-export-png`, `priority-high`, `tdd`
**マイルストーン:** `Milestone 2: 基本ステージ`
**依存:** Phase 0完了

### Stage 2: extract-srt（並行開発可能）
**タスク:**
1. Speaker Notes読み取り（python-pptx）
2. テキスト前処理（改行正規化、制御文字削除、エスケープ）
3. 行分割（区切り文字、空行フィルタ、長い行分割）
4. Subtitleオブジェクト生成（srtライブラリ）
5. タイミング設定（Placeholder/Estimatedモード）
6. SRTファイル書き込み（srt.compose）
7. エラーハンドリング

**推定工数:** 2-3日
**ラベル:** `stage-2-extract-srt`, `priority-high`, `tdd`
**マイルストーン:** `Milestone 2: 基本ステージ`
**依存:** Phase 0完了

### Stage 3: synth-audio（MVP核心）
**タスク:**
1. TTSEngine抽象基底クラス設計
2. TTSEngineFactory実装（プラグインシステム）
3. NijiVoiceEngine - API認証
4. NijiVoiceEngine - 音声合成リクエスト
5. NijiVoiceEngine - ワードレベルタイムスタンプ取得
6. NijiVoiceEngine - エラーハンドリング
7. リトライ機能（tenacity統合）
8. 並列処理（ThreadPoolExecutor、Semaphore）
9. 進捗表示（tqdm）
10. タイムスタンプファイル保存
11. 単体テスト（APIモック）
12. 統合テスト（実際のAPI呼び出し）

**推定工数:** 4-5日
**ラベル:** `stage-3-synth-audio`, `priority-critical`, `tdd`, `mvp`
**マイルストーン:** `Milestone 3: TTS統合`
**依存:** Stage 2完了

### Stage 4: resolve-srt
**タスク:**
1. ファイルペア検出（SRT/Audio/Marks）
2. SRTパース（srt.parse）
3. 音声長取得（ffmpeg-python）
4. MarksBasedResolver実装（タイムスタンプベース）
5. ProportionalResolver実装（文字数按分）
6. タイミング解決戦略の選択ロジック
7. 時刻調整（オフセット、伸縮）
8. SRT上書き（srt.compose）
9. 進捗表示（tqdm）
10. エラーハンドリング

**推定工数:** 3-4日
**ラベル:** `stage-4-resolve-srt`, `priority-high`, `tdd`
**マイルストーン:** `Milestone 3: TTS統合`
**依存:** Stage 2, 3完了

### Stage 5: build-slide
**タスク:**
1. 入力検証（3ファイル存在確認）
2. FFmpegコマンド構築（ソフト字幕モード）
3. FFmpegコマンド構築（焼き込み字幕モード）
4. FFmpeg実行とエラーハンドリング
5. 出力検証（ffmpeg-python）
6. 並列処理（複数スライド同時ビルド）
7. 進捗表示（tqdm）
8. 統合テスト（実際のFFmpeg実行）

**推定工数:** 3-4日
**ラベル:** `stage-5-build-slide`, `priority-medium`, `tdd`
**マイルストーン:** `Milestone 4: 動画生成`
**依存:** Stage 1, 3, 4完了

### Stage 6: concat
**タスク:**
1. 動画ファイル収集・ソート（自然順ソート）
2. ファイルリスト生成（concat demuxer用）
3. concat demuxer実行
4. バッチ連結（more-itertools、send2trash）
5. トランジション付き連結（オプション）
6. エラーハンドリング
7. 統合テスト

**推定工数:** 2-3日
**ラベル:** `stage-6-concat`, `priority-medium`, `tdd`
**マイルストーン:** `Milestone 4: 動画生成`
**依存:** Stage 5完了

### Pipeline: 全体統合
**タスク:**
1. 設定読み込みとバリデーション
2. ディレクトリ準備
3. ステージ順次実行ロジック
4. エラーハンドリング（stop-on-error）
5. スキップ機能
6. ログとメタデータ保存
7. build-slide一括実行（並列処理）
8. ファイルペア検出
9. E2Eテスト（PPTX→動画）

**推定工数:** 3-4日
**ラベル:** `stage-pipeline`, `priority-high`, `tdd`, `e2e-test`
**マイルストーン:** `Milestone 5: MVP完成`
**依存:** 全ステージ完了

## 📝 Issue作成手順

1. **ユーザー入力を解析**
   - 引数がない場合: 全フェーズ・全ステージのissue作成
   - `1`, `2`などの数字: 該当ステージのみ
   - `phase-0`, `phase-1`など: 該当フェーズのみ

2. **タスク一覧を表示**
   - 作成予定のissue一覧を表示
   - 総数を表示
   - ユーザーに確認を求める

3. **GitHub issueを作成**
   - `gh issue create`コマンドを使用
   - 以下のテンプレートに従う

## 📋 Issueテンプレート

```markdown
## 📋 概要
[タスクの簡潔な説明]

## 🎯 目的
[このタスクで達成すべきこと]

## 📝 詳細説明
[実装の詳細、考慮事項、stage-processing.mdからの引用]

## 🔗 依存関係
[依存するissue番号をリスト化。issue番号は後から手動で更新する前提で、まず「要確認」と記載]

## ✅ テスト要件
- [ ] 単体テスト作成（カバレッジ90%以上目標）
- [ ] 必要に応じて統合テスト作成
- [ ] モック化の境界を明確にする
- [ ] エッジケースのテスト

## 🏁 完了条件
- [ ] すべてのテストが通過（pytest）
- [ ] ruff format, ruff check が通過
- [ ] pyright の型チェックが通過
- [ ] コードレビュー完了（該当する場合）
- [ ] ドキュメント更新（該当する場合）

## 📌 実装チェックリスト
[具体的な実装項目をチェックリスト化]

## ⏱️ 推定工数
[時間またはストーリーポイント]

## 📚 参考資料
- docs/stage-processing.md
- docs/architecture.md
- docs/technical-stack.md
```

## 🏷️ ラベルとマイルストーン

### ラベル
- フェーズ: `phase-0`, `phase-1`, `phase-2`, `phase-3`, `phase-4`, `phase-5`
- ステージ: `stage-1-export-png`, `stage-2-extract-srt`, etc.
- 種別: `tdd`, `unit-test`, `integration-test`, `e2e-test`
- 優先度: `priority-critical`, `priority-high`, `priority-medium`, `priority-low`
- その他: `mvp`, `documentation`, `refactoring`

### マイルストーン
- `Milestone 1: 基盤完成`
- `Milestone 2: 基本ステージ`
- `Milestone 3: TTS統合`
- `Milestone 4: 動画生成`
- `Milestone 5: MVP完成`

## 🔧 実装例

```bash
# Phase 0のissue作成例
gh issue create \
  --title "[Phase 0] Pydantic設定モデルの実装" \
  --body "$(cat <<'EOF'
## 📋 概要
Pydanticを使用した型安全な設定モデルを実装する

## 🎯 目的
- YAML設定ファイルを厳密に型付け
- バリデーション機能を提供
- デフォルト値の管理

## 📝 詳細説明
以下の設定クラスを実装：
- `Config`: ルート設定
- `EngineConfig`: TTS エンジン設定
- `NijiVoiceConfig`: にじボイス設定
- `AudioConfig`: 音声設定
- `VideoConfig`: 動画設定
- `SubtitleConfig`: 字幕設定
- `CacheConfig`: キャッシュ設定

## 🔗 依存関係
なし（Phase 0の最初のタスク）

## ✅ テスト要件
- [ ] 各設定クラスの単体テスト
- [ ] バリデーションエラーのテスト
- [ ] デフォルト値のテスト
- [ ] カバレッジ95%以上

## 🏁 完了条件
- [ ] すべてのテストが通過
- [ ] pyright strict モードで型エラーなし
- [ ] ruff check 通過

## 📌 実装チェックリスト
- [ ] `src/pptxflow/config.py` 作成
- [ ] Pydantic BaseModel 継承
- [ ] Field() でバリデーション定義
- [ ] from_yaml() クラスメソッド実装
- [ ] validate() メソッド実装
- [ ] テストファイル作成

## ⏱️ 推定工数
4-6時間

## 📚 参考資料
- config.yaml.example
- docs/config-spec.md
EOF
)" \
  --label "phase-0,priority-critical,tdd" \
  --milestone "Milestone 1: 基盤完成"
```

## 📊 作業の流れ

1. ユーザー入力を確認
2. 該当するタスクリストを取得
3. 作成予定のissue一覧を表示（タイトルのみ）
4. 「続けますか？」と確認
5. 承認されたら、`gh issue create`を順次実行
6. 作成されたissue URLを一覧表示
7. 完了メッセージ

## ⚠️ 注意事項

- GitHub CLIが認証済みであることを確認してください
- ラベルは事前にリポジトリに作成されている必要があります
- マイルストーンも事前に作成してください
- 依存関係のissue番号は、作成後に手動で更新する必要があります

## 📝 実行前の確認事項

実行前に以下を確認してください：
```bash
# GitHub CLI認証確認
gh auth status

# リポジトリ確認
gh repo view

# ラベル一覧確認
gh label list

# マイルストーン一覧確認
gh milestone list
```

必要に応じて、先にラベルとマイルストーンを作成することを推奨します。
