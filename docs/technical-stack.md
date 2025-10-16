# pptxflow 技術スタック

## 1. コア技術

### 1.1 プログラミング言語

| 技術 | バージョン | 理由 |
|------|-----------|------|
| Python | 3.10+ | • 豊富な TTS SDK<br>• 型ヒント標準サポート<br>• 非同期処理サポート<br>• 外部ツール連携が容易 |

**Python 3.10+ の必須理由:**
- Union 型の簡潔表記（`str | None`）
- Structural Pattern Matching（`match`）
- Pydantic 2.x の型チェック強化

### 1.2 CLI フレームワーク

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **Click** | 8.x | サブコマンド構造、引数パース、ヘルプ生成 |

**Click を選んだ理由:**
- サブコマンドの階層構造をサポート
- 型アノテーションによる自動検証
- コンテキスト管理で設定共有が容易
- Rich な出力（プログレスバー、色付き）

**代替案との比較:**

| フレームワーク | 利点 | 欠点 | 選定 |
|--------------|------|------|------|
| Click | サブコマンド、装飾子、コンテキスト | やや冗長 | ✅ 採用 |
| Typer | 型ヒント、モダン、シンプル | サブコマンドが弱い | ❌ |
| argparse | 標準ライブラリ | 冗長、サブコマンド煩雑 | ❌ |
| fire | 超シンプル | カスタマイズ困難 | ❌ |

### 1.3 PPTX 処理

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **python-pptx** | 0.6.x | Speaker Notes 抽出、スライド情報取得 |

**機能:**
- `.pptx` ファイルの読み取り（書き込みは不要）
- Speaker Notes のテキスト抽出
- スライド数取得

### 1.4 SRT 処理

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **srt** | 3.x | SRT ファイルのパース・生成 |

**srt ライブラリを使う理由:**
- SRT フォーマットの標準的な実装
- `Subtitle` データクラスでタイプセーフ
- タイムスタンプを `timedelta` で扱える
- パース・生成が簡潔

**主要 API:**
```python
import srt
from datetime import timedelta

# SRT ファイルをパース
with open('subtitle.srt', 'r', encoding='utf-8') as f:
    subtitles = list(srt.parse(f.read()))

# Subtitle オブジェクト作成
sub = srt.Subtitle(
    index=1,
    start=timedelta(seconds=0),
    end=timedelta(seconds=3.5),
    content="今日のプレゼンテーションでは"
)

# SRT 形式に変換
srt_text = srt.compose([sub])
```

**代替案との比較:**

| 方法 | 利点 | 欠点 | 選定 |
|------|------|------|------|
| srt ライブラリ | 標準実装、型安全、簡潔 | - | ✅ 採用 |
| 自前実装 | カスタマイズ容易 | バグリスク高、メンテナンス負担 | ❌ |
| pysrt | 古い標準ライブラリ | メンテナンス停止気味 | ❌ |

### 1.5 設定管理

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **PyYAML** | 6.x | config.yaml パース |
| **Pydantic** | 2.x | 設定バリデーション、型検証、デフォルト値 |

**Pydantic 2.x の利点:**
- パフォーマンス向上（Rust 実装）
- 厳密な型検証
- JSON Schema 自動生成
- カスタムバリデータ

### 1.6 ロギング

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **structlog** | 23.x | 構造化ログ、コンテキスト付きログ |

**structlog の利点:**
- JSON/Logfmt 形式出力
- ログコンテキスト自動引き継ぎ
- パフォーマンス良好

### 1.7 進捗表示

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **tqdm** | 4.x | プログレスバー、進捗表示 |

**tqdm を使う理由:**
- ユーザー体験の大幅な向上
- 並列処理との相性が良い
- 処理時間の見積もりが可能
- ログとの併用が容易

**主要 API:**
```python
from tqdm import tqdm
from concurrent.futures import ThreadPoolExecutor, as_completed

# 基本的な使い方
for item in tqdm(items, desc="Processing"):
    process(item)

# 並列処理での使い方
futures = {executor.submit(task, x): x for x in items}
for future in tqdm(as_completed(futures), total=len(futures), desc="TTS synthesis"):
    result = future.result()

# 手動更新
with tqdm(total=100, desc="Building slides") as pbar:
    for i in range(100):
        process_slide(i)
        pbar.update(1)
```

**適用箇所:**
- synth-audio: 音声合成（時間がかかる）
- build-slide: 動画生成（CPU集約的）
- export-png: PNG変換（スライド数が多い場合）

### 1.8 リトライ処理

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **tenacity** | 8.x | リトライロジック、Exponential Backoff |

**tenacity を使う理由:**
- デコレータベースで簡潔
- Exponential Backoff が組み込み
- 例外種別ごとの制御が容易
- リトライ条件を柔軟に設定可能

**主要 API:**
```python
from tenacity import (
    retry,
    stop_after_attempt,
    wait_exponential,
    retry_if_exception_type,
    before_sleep_log
)
import logging

logger = logging.getLogger(__name__)

# 基本的な使い方
@retry(
    stop=stop_after_attempt(3),
    wait=wait_exponential(multiplier=1.0, max=30),
    retry=retry_if_exception_type((TTSEngineError, TimeoutError)),
    before_sleep=before_sleep_log(logger, logging.WARNING)
)
def synthesize_audio(engine, text):
    """最大3回リトライ、指数バックオフ"""
    return engine.synthesize(text)

# 詳細設定
@retry(
    stop=stop_after_attempt(5),
    wait=wait_exponential(multiplier=1.0, min=1, max=60),
    retry=retry_if_exception_type(TTSEngineError)
)
def call_tts_api(text):
    # リトライ回数: 5回
    # 待機時間: 1s → 2s → 4s → 8s → 16s (max 60s)
    return api.call(text)
```

**代替案との比較:**

| ライブラリ | 利点 | 欠点 | 選定 |
|-----------|------|------|------|
| tenacity | 多機能、デコレータ、active | やや重い | ✅ 採用 |
| retry | 軽量、シンプル | 機能限定的 | ❌ |
| retrying | 古い標準 | 保守性低下 | ❌ |

**適用箇所:**
- synth-audio: TTS API 呼び出し（ネットワークエラー）
- export-png: LibreOffice 実行（稀に失敗）
- build-slide: ffmpeg 実行（リソース不足時）

### 1.9 メディア処理

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **ffmpeg-python** | 0.2.x | ffprobe/ffmpeg の Python インターフェース |

**ffmpeg-python を使う理由:**
- subprocess の直接実行より安全
- Python 的な API（辞書で結果取得）
- エラーハンドリングが容易
- JSON パースを自動化

**主要 API:**
```python
import ffmpeg

# 音声長の取得（resolve-srt で使用）
def get_audio_duration(audio_path: Path) -> float:
    """ffmpeg-python で音声長を取得"""
    probe = ffmpeg.probe(str(audio_path))
    duration = float(probe['format']['duration'])
    return duration

# 動画情報の取得（build-slide で検証に使用）
def get_video_info(video_path: Path) -> dict:
    """動画の詳細情報を取得"""
    probe = ffmpeg.probe(str(video_path))
    video_stream = next(
        (s for s in probe['streams'] if s['codec_type'] == 'video'),
        None
    )
    audio_stream = next(
        (s for s in probe['streams'] if s['codec_type'] == 'audio'),
        None
    )
    return {
        'duration': float(probe['format']['duration']),
        'video_codec': video_stream['codec_name'] if video_stream else None,
        'audio_codec': audio_stream['codec_name'] if audio_stream else None,
        'width': video_stream['width'] if video_stream else None,
        'height': video_stream['height'] if video_stream else None,
    }

# 音声形式の検出（resolve-srt で使用）
def detect_audio_format(audio_path: Path) -> str:
    """音声ファイルの形式を検出"""
    probe = ffmpeg.probe(str(audio_path))
    codec = probe['streams'][0]['codec_name']
    return codec  # 'mp3', 'pcm_s16le' など
```

**代替案との比較:**

| 方法 | 利点 | 欠点 | 選定 |
|------|------|------|------|
| ffmpeg-python | Python的、簡潔、保守性高 | 小さな依存追加 | ✅ 採用 |
| subprocess 直実行 | 依存なし | JSON パース手動、エラー処理複雑 | ❌ |
| PyAV | より高機能 | 重い、C拡張 | ❌ |
| pymediainfo | MediaInfo専用 | ffmpeg と二重依存 | ❌ |

**適用箇所:**
- resolve-srt: 音声長の取得（ステップ3）
- build-slide: 動画の検証（ステップ5）
- synth-audio: 生成音声の長さ確認（ステップ5）

---

## 2. 外部ツール依存

### 2.1 LibreOffice

| 項目 | 詳細 |
|------|------|
| 最小バージョン | 7.0+ |
| 用途 | PPTX → PNG 変換 |
| コマンド | `soffice --headless --convert-to png` |
| インストール | Ubuntu: `sudo apt-get install libreoffice` |
| 代替案 | なし（無料で PPTX レンダリング可能な唯一のツール） |

**使用理由:**
- PowerPoint の代替として高い互換性
- ヘッドレスモード対応
- 無料・オープンソース

**制約:**
- 起動コストが高い（1-2 秒/回）
- メモリ消費が大きい（100-200 MB）
- PDF 経由よりも PNG 直接出力が高速

### 2.2 FFmpeg

| 項目 | 詳細 |
|------|------|
| 最小バージョン | 4.4+ |
| 用途 | 動画・音声処理、字幕埋め込み |
| 主要コマンド | `ffmpeg`, `ffprobe` |
| インストール | Ubuntu: `sudo apt-get install ffmpeg` |

**使用機能:**
- 静止画 + 音声 → 動画生成
- ソフト字幕埋め込み（mov_text）
- 焼き込み字幕（subtitles フィルタ）
- 動画連結（concat demuxer）
- 音声長取得（ffprobe）

**FFmpeg 5.x の新機能（オプション）:**
- より高速な H.265 エンコード
- AV1 コーデックサポート

---

## 3. TTS エンジン SDK

### 3.1 Google Cloud Text-to-Speech

| 項目 | 詳細 |
|------|------|
| ライブラリ | `google-cloud-texttospeech` 2.x |
| 認証 | サービスアカウント JSON |
| タイムスタンプ | SSML `<mark>` による timepoints（高精度） |
| 料金 | $4/100万文字（Standard）、$16/100万文字（Neural2） |

**主要機能:**
- 日本語 Neural2 音声（最高品質）
- SSML マークによる行境界タイムスタンプ
- ピッチ・速度・音量調整

**認証設定:**
```bash
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account.json"
```

**推奨音声:**
- `ja-JP-Neural2-B`: 男性（自然）
- `ja-JP-Neural2-C`: 女性（柔らかい）
- `ja-JP-Neural2-D`: 男性（力強い）

### 3.2 Amazon Polly

| 項目 | 詳細 |
|------|------|
| ライブラリ | `boto3` 1.x |
| 認証 | AWS 認証情報（`~/.aws/credentials`） |
| タイムスタンプ | SpeechMarks（sentence/word レベル） |
| 料金 | $4/100万文字（Standard）、$16/100万文字（Neural） |

**主要機能:**
- Neural エンジン（Mizuki, Kazuha, Tomoko）
- SpeechMarks による文・単語レベルタイムスタンプ
- SSML サポート

**制約:**
- 日本語 Neural 音声は限定的（3 種類のみ）
- SpeechMarks の精度は Google より低め

**認証設定:**
```bash
aws configure
# または
export AWS_ACCESS_KEY_ID="..."
export AWS_SECRET_ACCESS_KEY="..."
```

### 3.3 VOICEVOX Engine

| 項目 | 詳細 |
|------|------|
| ライブラリ | `requests` 2.x（HTTP API） |
| 認証 | 不要（ローカル実行） |
| タイムスタンプ | なし（文字数按分で代替） |
| 料金 | 無料 |

**主要機能:**
- ローカル実行（クラウド料金不要）
- 複数の日本語音声（四国めたん、春日部つむぎなど）
- 速度・ピッチ・抑揚調整

**制約:**
- タイムスタンプ取得不可
- 品質は Google/Polly より劣る
- GPU があると高速化

**インストール:**
```bash
# Docker で実行
docker pull voicevox/voicevox_engine:cpu-ubuntu20.04-latest
docker run --rm -p 50021:50021 voicevox/voicevox_engine:cpu-ubuntu20.04-latest
```

---

## 4. 開発・テスト環境

### 4.1 パッケージ管理

| ツール | バージョン | 用途 |
|--------|-----------|------|
| **Poetry** | 1.6+ | 依存関係管理、仮想環境、ビルド |

**Poetry の利点:**
- `pyproject.toml` 一元管理
- ロックファイルによる再現性
- プライベート PyPI サポート
- ビルド・パブリッシュ統合

**pyproject.toml 例:**
```toml
[tool.poetry]
name = "pptxflow"
version = "0.1.0"
description = "PowerPoint to Video with TTS and Subtitles"

[tool.poetry.dependencies]
python = "^3.10"
# CLI & 設定
click = "^8.1"
pyyaml = "^6.0"
pydantic = "^2.0"

# PPTX & SRT 処理
python-pptx = "^0.6.21"
srt = "^3.5"

# ロギング
structlog = "^23.0"

# TTS エンジン SDK (オプション)
google-cloud-texttospeech = {version = "^2.14", optional = true}
boto3 = {version = "^1.28", optional = true}
requests = "^2.31"

[tool.poetry.extras]
google = ["google-cloud-texttospeech"]
polly = ["boto3"]
all = ["google-cloud-texttospeech", "boto3"]

[tool.poetry.scripts]
pptxflow = "pptxflow.__main__:main"
```

### 4.2 コード品質ツール

| ツール | バージョン | 用途 |
|--------|-----------|------|
| **black** | 23.x | コード整形（PEP 8 準拠） |
| **ruff** | 0.1.x | 高速リンター（Rust 実装） |
| **mypy** | 1.5+ | 静的型検証 |
| **isort** | 5.x | import 文ソート |

**ruff vs flake8/pylint:**

| ツール | 速度 | 設定 | ルール数 | 選定 |
|--------|------|------|---------|------|
| ruff | 超高速（Rust） | 簡単 | 500+ | ✅ 採用 |
| flake8 | 遅い | 複雑 | 300+ | ❌ |
| pylint | 最も遅い | 非常に複雑 | 400+ | ❌ |

**設定例:**
```toml
[tool.black]
line-length = 100
target-version = ['py310']

[tool.ruff]
line-length = 100
select = ["E", "F", "I", "N", "W", "UP"]

[tool.mypy]
python_version = "3.10"
strict = true
warn_return_any = true
warn_unused_configs = true
```

### 4.3 テストツール

| ツール | バージョン | 用途 |
|--------|-----------|------|
| **pytest** | 7.x | ユニット・統合テスト |
| **pytest-cov** | 4.x | カバレッジ測定 |
| **pytest-mock** | 3.x | モック・スタブ |
| **pytest-xdist** | 3.x | 並列テスト実行 |
| **pytest-timeout** | 2.x | タイムアウト制御 |

**テスト実行例:**
```bash
# 全テスト実行
pytest

# カバレッジ付き
pytest --cov=src/pptxflow --cov-report=html

# 並列実行（4 プロセス）
pytest -n 4

# 統合テストのみ
pytest tests/integration/

# マーカー指定
pytest -m "not slow"
```

### 4.4 CI/CD

| ツール | 用途 |
|--------|------|
| **GitHub Actions** | CI/CD パイプライン |
| **pre-commit** | コミット前フック |
| **tox** | 複数 Python バージョンテスト |

**.github/workflows/ci.yml 例:**
```yaml
name: CI

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        python-version: ["3.10", "3.11", "3.12"]

    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v4
        with:
          python-version: ${{ matrix.python-version }}

      - name: Install dependencies
        run: |
          sudo apt-get update
          sudo apt-get install -y libreoffice ffmpeg
          pip install poetry
          poetry install

      - name: Run tests
        run: poetry run pytest --cov

      - name: Upload coverage
        uses: codecov/codecov-action@v3
```

---

## 5. プロジェクト構造

```
pptxflow/
├── pyproject.toml              # Poetry 設定（依存関係、スクリプト）
├── README.md                   # プロジェクト概要
├── LICENSE                     # ライセンス（MIT）
├── .gitignore                  # Git 除外設定
├── .pre-commit-config.yaml     # pre-commit フック設定
├── config.yaml.example         # 設定ファイルサンプル
│
├── docs/                       # ドキュメント
│   ├── requirements.md         # 要件定義
│   ├── design.md               # 設計書インデックス
│   ├── architecture.md         # アーキテクチャ設計
│   ├── technical-stack.md      # 本ドキュメント
│   ├── module-design.md        # モジュール設計
│   ├── data-flow.md            # データフロー
│   ├── config-spec.md          # 設定仕様
│   └── deployment.md           # デプロイガイド
│
├── src/                        # ソースコード
│   └── pptxflow/
│       ├── __init__.py         # パッケージ初期化
│       ├── __main__.py         # エントリポイント（python -m pptxflow）
│       ├── cli.py              # Click コマンド定義
│       ├── config.py           # 設定読み込み・検証
│       ├── models.py           # Pydantic データモデル
│       ├── exceptions.py       # カスタム例外
│       │
│       ├── utils/              # ユーティリティ
│       │   ├── __init__.py
│       │   ├── file.py         # ファイル操作ヘルパー
│       │   ├── subprocess.py   # 外部コマンド実行
│       │   ├── logging.py      # ログ設定
│       │   └── cache.py        # キャッシュ管理
│       │
│       ├── stages/             # 処理ステージ
│       │   ├── __init__.py
│       │   ├── base.py         # Stage 抽象基底クラス
│       │   ├── export_png.py   # Stage 1: PNG Export
│       │   ├── extract_srt.py  # Stage 2: SRT Extract
│       │   ├── synth_audio.py  # Stage 3: TTS Synthesis
│       │   ├── resolve_srt.py  # Stage 4: SRT Resolve
│       │   ├── build_slide.py  # Stage 5: Slide Video Build
│       │   ├── concat.py       # Stage 6: Concat Videos
│       │   └── pipeline.py     # All-in-one Pipeline
│       │
│       ├── engines/            # TTS エンジン
│       │   ├── __init__.py
│       │   ├── base.py         # TTSEngine 抽象基底クラス
│       │   ├── factory.py      # エンジンファクトリ
│       │   ├── google_tts.py   # Google Cloud TTS 実装
│       │   ├── polly_tts.py    # Amazon Polly 実装
│       │   └── voicevox_tts.py # VOICEVOX 実装
│       │
│       ├── timing/             # タイミング解決
│       │   ├── __init__.py
│       │   ├── base.py         # TimingResolver 抽象基底クラス
│       │   ├── marks.py        # Marks-based resolver (Google/Polly)
│       │   └── proportional.py # 文字数按分 resolver
│       │
│       └── srt/                # SRT 処理
│           ├── __init__.py
│           ├── parser.py       # SRT パーサー
│           ├── writer.py       # SRT ライター
│           └── validator.py    # SRT 検証
│
├── tests/                      # テストコード
│   ├── __init__.py
│   ├── conftest.py             # pytest fixtures
│   │
│   ├── unit/                   # ユニットテスト
│   │   ├── test_config.py
│   │   ├── test_models.py
│   │   ├── test_engines.py
│   │   ├── test_timing.py
│   │   ├── test_srt.py
│   │   └── test_utils.py
│   │
│   ├── integration/            # 統合テスト
│   │   ├── test_export_png.py
│   │   ├── test_synth_audio.py
│   │   ├── test_build_slide.py
│   │   └── test_pipeline.py
│   │
│   └── fixtures/               # テストデータ
│       ├── sample.pptx         # テスト用 PPTX
│       ├── expected/           # 期待値ファイル
│       │   ├── slide_001.srt
│       │   └── slide_001.png
│       └── mocks/              # モックデータ
│           └── google_response.json
│
└── scripts/                    # ユーティリティスクリプト
    ├── install_deps.sh         # 外部ツールインストール
    ├── generate_sample.py      # サンプルPPTX生成
    └── benchmark.py            # ベンチマーク実行
```

---

## 6. 依存関係グラフ

```
┌─────────────┐
│    CLI      │  (click)
└──────┬──────┘
       │
       ↓
┌─────────────┐
│   Stages    │  (base, export_png, extract_srt, ...)
└──────┬──────┘
       │
       ├──→ ┌──────────┐
       │    │ Engines  │  (google_tts, polly_tts, voicevox_tts)
       │    └──────────┘
       │
       ├──→ ┌──────────┐
       │    │  Timing  │  (marks, proportional)
       │    └──────────┘
       │
       └──→ ┌──────────┐
            │   SRT    │  (parser, writer)
            └──────────┘

       ↓ (すべて依存)
┌──────────────────┐
│  Infrastructure  │  (config, utils, exceptions)
└──────────────────┘
```

---

## 7. 環境要件

### 7.1 開発環境

| 項目 | 要件 |
|------|------|
| OS | Linux (Ubuntu 20.04+) / macOS (12+) / Windows (WSL2) |
| Python | 3.10+ |
| メモリ | 4 GB以上推奨（8 GB 推奨） |
| ディスク | 5 GB 以上（キャッシュ含む） |
| CPU | 4 コア以上推奨 |

### 7.2 ランタイム環境

**最小構成:**
- Python 3.10
- LibreOffice 7.0+
- FFmpeg 4.4+
- 1 つの TTS エンジン（VOICEVOX または Google/Polly 認証情報）

**推奨構成:**
- Python 3.11+
- LibreOffice 7.6+
- FFmpeg 5.1+
- Google Cloud TTS 認証情報（最高品質）
- 16 GB RAM（並列処理用）

---

**ドキュメントバージョン:** 1.0
**最終更新日:** 2025-10-16
**変更履歴:**
- v1.0 (2025-10-16): 初版作成

**関連ドキュメント:** [design.md](design.md), [architecture.md](architecture.md)
