# pptxflow 設計ドキュメント

## ドキュメント概要

このドキュメント群は、pptxflow の設計仕様を包括的に記載しています。
各トピックは独立したファイルに分割されており、必要な情報に素早くアクセスできます。

---

## ドキュメント構成

### 📋 要件・仕様

| ドキュメント | 説明 | 対象読者 |
|------------|------|---------|
| **[requirements.md](requirements.md)** | プロジェクトの要件定義書（改訂版） | 全員 |
| **[stages-spec.md](stages-spec.md)** | 各サブコマンドの入出力・パラメータ仕様 | 開発者・運用者 |
| **[config-spec.md](config-spec.md)** | config.yaml の詳細仕様・パラメータ一覧 | 開発者・運用者 |

### 🏗️ アーキテクチャ・設計

| ドキュメント | 説明 | 対象読者 |
|------------|------|---------|
| **[architecture.md](architecture.md)** | システムアーキテクチャ・設計パターン・データフロー設計 | 開発者・アーキテクト |
| **[technical-stack.md](technical-stack.md)** | 技術スタック・ライブラリ選定理由・プロジェクト構造 | 開発者 |

### 🚀 運用・デプロイ

| ドキュメント | 説明 | 対象読者 |
|------------|------|---------|
| **[deployment.md](deployment.md)** | インストール手順・認証設定・Docker デプロイ・トラブルシューティング | 運用者・DevOps |

---

## クイックリファレンス

### 目的別ガイド

**新規参加者向け:**
1. [requirements.md](requirements.md) - プロジェクト全体像を把握
2. [technical-stack.md](technical-stack.md) - 使用技術を確認
3. [deployment.md](deployment.md) - ローカル環境構築

**開発者向け:**
1. [architecture.md](architecture.md) - アーキテクチャ設計原則
2. [technical-stack.md](technical-stack.md) - モジュール構造
3. [stages-spec.md](stages-spec.md) - 各ステージの入出力仕様
4. [config-spec.md](config-spec.md) - 設定パラメータ仕様

**運用者向け:**
1. [deployment.md](deployment.md) - インストール・認証設定
2. [config-spec.md](config-spec.md) - 設定ファイル調整
3. [deployment.md#トラブルシューティング](deployment.md#9-トラブルシューティング) - エラー対応

---

## プロジェクト概要（再掲）

### 目的

PowerPoint（.pptx）のスピーカーノートから、**行単位の字幕付き動画**を自動生成するツール。

### 主要機能

1. **PNG エクスポート**: LibreOffice で PPTX → PNG 変換
2. **SRT 抽出**: スピーカーノートから行ベースの字幕ファイル生成
3. **TTS 音声合成**: スライド単位で音声生成（Google/Polly/VOICEVOX）
4. **SRT タイミング確定**: エンジンのタイムスタンプまたは文字数按分で時刻確定
5. **動画生成**: 静止画 + 音声 + 字幕 → MP4
6. **動画連結**: 全スライドを 1 本の動画に結合

### アーキテクチャパターン

**パイプライン型 + プラグイン方式**

```
PPTX → PNG Export → SRT Extract → TTS Synth → Resolve SRT → Build Slide → Concat → Final Video
```

詳細: [architecture.md](architecture.md)

---

## システム要件

### 必須ツール

- **LibreOffice** 7.0+（PPTX → PNG 変換）
- **FFmpeg** 4.4+（動画・字幕処理）
- **Python** 3.10+

### TTS エンジン（いずれか 1 つ）

- **Google Cloud TTS**（最高品質・タイムスタンプ精度高）
- **Amazon Polly**（高品質・タイムスタンプ精度中）
- **VOICEVOX**（無料・ローカル実行・タイムスタンプなし）

詳細: [technical-stack.md](technical-stack.md)

---

## 設計原則

1. **疎結合**: 各ステージは独立したサブコマンドとして実行可能
2. **プラグイン方式**: TTS エンジンは抽象化され、切り替えが容易
3. **冪等性**: 失敗時の再実行を考慮した設計
4. **ファイルベース**: ステップ間のデータはファイルで受け渡し

詳細: [architecture.md#設計原則](architecture.md#12-設計原則)

---

## データフロー概要

```
┌─────────┐
│ .pptx   │
└────┬────┘
     │
     ├─→ [export-png] ─→ slide_001.png, slide_002.png, ...
     │
     ├─→ [extract-srt] ─→ slide_001.srt, slide_002.srt, ...
     │                     （仮時刻）
     │
     └─→ [synth-audio] ─→ slide_001.mp3, slide_001.timepoints.json, ...
                ↓
         [resolve-srt] ─→ slide_001.srt（確定時刻）
                ↓
         [build-slide] ─→ slide_001.mp4, slide_002.mp4, ...
                ↓
         [concat] ─────→ final.mp4
```

詳細: [architecture.md#データフロー設計](architecture.md#4-データフロー設計)

---

## 技術スタック概要

### コア技術

| 分類 | 技術 | 用途 |
|------|------|------|
| 言語 | Python 3.10+ | メインロジック |
| CLI | Click 8.x | サブコマンド・引数パース |
| 設定 | PyYAML + Pydantic | 設定読み込み・検証 |
| ログ | structlog | 構造化ログ |

### TTS SDK

| エンジン | ライブラリ | 特徴 |
|----------|-----------|------|
| Google | google-cloud-texttospeech | 高精度タイムスタンプ |
| Polly | boto3 | SpeechMarks |
| VOICEVOX | requests | ローカル・無料 |

詳細: [technical-stack.md](technical-stack.md)

---

## 設定ファイル例

```yaml
pptx: "slides.pptx"
out_dir: "out"

engine:
  type: "google"
  google:
    voice: "ja-JP-Neural2-B"
    speaking_rate: 1.0

timing:
  mode: "auto"
  min_seconds: 1.2
  gap_seconds: 0.1

subtitle:
  mode: "soft"

video:
  video_codec: "libx264"
  preset: "medium"
  crf: 23
```

詳細: [config-spec.md](config-spec.md)

---

## インストール・実行

### 最小セットアップ

```bash
# 1. リポジトリクローン
git clone https://github.com/yourorg/pptxflow.git
cd pptxflow

# 2. 依存関係インストール
sudo apt-get install -y libreoffice ffmpeg
curl -sSL https://install.python-poetry.org | python3 -
poetry install

# 3. 設定ファイル作成
cp config.yaml.example config.yaml

# 4. 実行
poetry run pptxflow pipeline --pptx slides.pptx
```

詳細: [deployment.md](deployment.md)

---

## CLI コマンド一覧

### サブコマンド

| コマンド | 説明 |
|---------|------|
| `export-png` | PPTX → PNG 変換 |
| `extract-srt` | ノート → SRT 抽出 |
| `synth-audio` | TTS 音声生成 |
| `resolve-srt` | SRT 時刻確定 |
| `build-slide` | スライド動画生成 |
| `concat` | 動画連結 |
| **`pipeline`** | 上記を一括実行 |

### 実行例

```bash
# 一括実行
pptxflow pipeline --pptx slides.pptx --engine google

# ステップ実行
pptxflow export-png --pptx slides.pptx --out-dir out/slides_png
pptxflow extract-srt --pptx slides.pptx --out-dir out/srt
pptxflow synth-audio --pptx slides.pptx --out-dir out/audio --engine google
# ... (以降のステップ)
```

詳細: [deployment.md#基本的な使い方](deployment.md#3-基本的な使い方)

---

## ディレクトリ構造

```
out/
├── slides_png/             # PNG 画像
│   ├── slide_001.png
│   └── slide_002.png
├── srt/                    # 字幕ファイル
│   ├── slide_001.srt
│   └── slide_002.srt
├── audio/                  # TTS 音声
│   ├── slide_001.mp3
│   └── slide_002.mp3
├── marks/                  # タイムスタンプ（オプション）
│   ├── slide_001.timepoints.json
│   └── slide_002.timepoints.json
├── video/                  # スライド動画
│   ├── slide_001.mp4
│   ├── slide_002.mp4
│   └── final.mp4           # 最終動画
└── logs/                   # ログ
    └── pptxflow.log
```

---

## トラブルシューティング

### よくある問題

| 問題 | 原因 | 解決策 |
|------|------|--------|
| `soffice: command not found` | LibreOffice 未インストール | `sudo apt-get install libreoffice` |
| `Google auth error` | 認証情報未設定 | `export GOOGLE_APPLICATION_CREDENTIALS=...` |
| `Memory error` | 並列数過多 | `engine.common.parallel` を減らす |
| `FFmpeg codec error` | フルビルド版未使用 | ppa から ffmpeg をインストール |

詳細: [deployment.md#トラブルシューティング](deployment.md#9-トラブルシューティング)

---

## 拡張性

### 新規 TTS エンジン追加

1. `engines/` に新しいエンジンクラスを追加（`TTSEngine` 継承）
2. `config.py` の `EngineConfig` に設定項目追加
3. `engines/factory.py` に登録

詳細: [architecture.md#デザインパターン](architecture.md#3-デザインパターン)

### 動画エフェクト追加

- トランジション効果（FFmpeg xfade フィルタ）
- イントロ・アウトロ動画挿入
- ロゴ透かし

---

## 参考資料

### 外部ドキュメント

- [python-pptx Documentation](https://python-pptx.readthedocs.io/)
- [Google Cloud TTS API - SSML Marks](https://cloud.google.com/text-to-speech/docs/ssml)
- [Amazon Polly Speech Marks](https://docs.aws.amazon.com/polly/latest/dg/speechmarks.html)
- [VOICEVOX Engine API](https://voicevox.github.io/voicevox_engine/api/)
- [FFmpeg Subtitle Guide](https://trac.ffmpeg.org/wiki/HowToBurnSubtitlesIntoVideo)
- [SRT Format Specification](https://en.wikipedia.org/wiki/SubRip)

### 内部ドキュメント

- [requirements.md](requirements.md) - 要件定義
- [architecture.md](architecture.md) - アーキテクチャ設計
- [technical-stack.md](technical-stack.md) - 技術スタック
- [stages-spec.md](stages-spec.md) - ステージ仕様
- [config-spec.md](config-spec.md) - 設定仕様
- [deployment.md](deployment.md) - 運用ガイド

---

## 貢献ガイドライン

### コーディング規約

- コードスタイル: black（line-length=100）
- リンター: ruff
- 型チェック: mypy（strict モード）
- テストカバレッジ: 80% 以上

### コミットメッセージ

```
<type>(<scope>): <subject>

<body>

<footer>
```

**Type:**
- `feat`: 新機能
- `fix`: バグ修正
- `docs`: ドキュメント
- `refactor`: リファクタリング
- `test`: テスト追加

---

## ライセンス

MIT License

---

## 変更履歴

| バージョン | 日付 | 変更内容 |
|----------|------|---------|
| 1.0 | 2025-10-16 | 初版作成・ドキュメント分割 |

---

**ドキュメントバージョン:** 1.0
**最終更新日:** 2025-10-16
**メンテナー:** pptxflow 開発チーム
