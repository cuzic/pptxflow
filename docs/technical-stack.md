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

### 1.10 キャッシュ管理

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **diskcache** | 5.x | ディスクベースのキャッシュ、TTL 管理 |

**diskcache を使う理由:**
- TTL（有効期限）をネイティブサポート
- スレッドセーフ
- シンプルな dict 風 API
- 自動クリーンアップ機能

**主要 API:**
```python
import diskcache as dc
from pathlib import Path

# キャッシュの初期化
cache = dc.Cache('out/cache/png')

# 基本的な使い方
cache_key = f"{pptx_hash}_{config_hash}"

# キャッシュの読み取り
if cache_key in cache:
    cached_result = cache[cache_key]
    logger.info("Cache hit")
    return cached_result

# キャッシュの書き込み（TTL: 24時間）
result = expensive_operation()
cache.set(cache_key, result, expire=86400)

# キャッシュのクリア
cache.clear()

# 統計情報
print(f"Cache size: {cache.volume()}")  # バイト数
print(f"Items: {len(cache)}")            # 項目数

# FanoutCache（並列処理対応）
cache = dc.FanoutCache('out/cache/audio', shards=4)
```

**代替案との比較:**

| ライブラリ | 利点 | 欠点 | 選定 |
|-----------|------|------|------|
| diskcache | TTL自動管理、スレッドセーフ、簡潔 | - | ✅ 採用 |
| functools.lru_cache | 標準ライブラリ | メモリのみ、永続化なし | ❌ |
| joblib.Memory | scikit-learn系と相性良 | やや重い | ❌ |
| 手作り | カスタマイズ容易 | TTL管理が複雑、バグリスク | ❌ |

**適用箇所:**
- export-png: PNG変換結果のキャッシュ（PPTX + config のハッシュをキーに）
- synth-audio: 音声合成結果のキャッシュ（テキスト + 音声設定のハッシュをキーに）
- extract-srt: SRT抽出結果のキャッシュ（軽量だが、頻繁に変わらない場合）

**実装例:**
```python
import diskcache as dc
import hashlib

class CacheManager:
    def __init__(self, cache_dir: Path, ttl: int = 86400):
        self.cache = dc.Cache(str(cache_dir))
        self.ttl = ttl

    def get_cache_key(self, data: dict) -> str:
        """辞書からキャッシュキーを生成"""
        import json
        serialized = json.dumps(data, sort_keys=True)
        return hashlib.sha256(serialized.encode()).hexdigest()

    def get(self, key: str):
        """キャッシュ取得"""
        return self.cache.get(key)

    def set(self, key: str, value, ttl: int = None):
        """キャッシュ保存"""
        expire = ttl or self.ttl
        self.cache.set(key, value, expire=expire)

    def clear(self):
        """全キャッシュクリア"""
        self.cache.clear()
```

### 1.11 安全なファイル削除

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **send2trash** | 1.x | ファイルをゴミ箱に移動 |

**send2trash を使う理由:**
- `unlink()` による即座の削除を回避
- ユーザーが誤削除から復旧可能
- クロスプラットフォーム対応（Windows/macOS/Linux）
- デバッグ時に便利

**主要 API:**
```python
from send2trash import send2trash
from pathlib import Path

# ファイルをゴミ箱へ移動
cache_file = Path("out/cache/old_file.png")
send2trash(str(cache_file))
logger.info(f"Moved to trash: {cache_file}")

# ディレクトリもゴミ箱へ移動可能
send2trash("out/cache/expired/")

# 複数ファイルをまとめて移動
old_files = [str(f) for f in cache_dir.glob("*.old")]
if old_files:
    send2trash(old_files)
```

**使用箇所:**
- キャッシュクリーンアップ（期限切れファイル削除時）
- 一時ファイルの削除
- デバッグモード時のファイル削除

**実装例:**
```python
from send2trash import send2trash
from pathlib import Path
from datetime import datetime, timedelta

def cleanup_expired_cache(cache_dir: Path, ttl: timedelta):
    """期限切れキャッシュをゴミ箱へ移動"""
    now = datetime.now()

    for cache_file in cache_dir.rglob('*'):
        if not cache_file.is_file():
            continue

        file_age = now - datetime.fromtimestamp(cache_file.stat().st_mtime)

        if file_age > ttl:
            try:
                send2trash(str(cache_file))
                logger.info(f"Removed expired cache: {cache_file.name}")
            except Exception as e:
                logger.warning(f"Failed to remove {cache_file}: {e}")
```

**注意事項:**
- 本番環境では `unlink()` の方が確実（ゴミ箱が満杯の場合のエラー回避）
- デバッグモードでは `send2trash` を使用、本番では設定で切り替え可能に

### 1.12 バッチ処理

| ライブラリ | バージョン | 用途 |
|-----------|-----------|------|
| **more-itertools** | 10.x | イテレータの拡張ユーティリティ |

**more-itertools を使う理由:**
- 大量ファイル処理時のメモリ効率向上
- バッチ処理、チャンク処理が簡潔
- 標準ライブラリ itertools の拡張

**主要 API:**
```python
from more_itertools import batched, chunked, divide

# バッチ処理（グループ化）
files = list(out_dir.glob('slide_*.mp4'))
for batch in batched(files, 5):
    # 5個ずつ処理
    process_batch(batch)

# チャンク処理（固定サイズ分割）
large_list = range(1000)
for chunk in chunked(large_list, 100):
    # 100個ずつ処理
    process_chunk(chunk)

# 均等分割
items = range(100)
for group in divide(4, items):
    # 4グループに均等分割（25個ずつ）
    process_group(list(group))
```

**適用箇所:**
- concat: 大量の動画を複数回に分けて連結（メモリ節約）
- build-slide: スライドをバッチ処理（並列度の制御）
- キャッシュクリーンアップ: 大量ファイルを少しずつ削除

**実装例:**
```python
from more_itertools import batched
from pathlib import Path
import ffmpeg

def concat_videos_in_batches(video_dir: Path, output: Path, batch_size: int = 50):
    """大量の動画をバッチ連結"""
    video_files = sorted(video_dir.glob('slide_*.mp4'))

    if len(video_files) <= batch_size:
        # バッチ不要
        concat_all_videos(video_files, output)
        return

    # バッチごとに連結
    intermediate_videos = []
    for i, batch in enumerate(batched(video_files, batch_size)):
        intermediate_output = video_dir / f"batch_{i:03d}.mp4"
        concat_all_videos(list(batch), intermediate_output)
        intermediate_videos.append(intermediate_output)

    # 最終連結
    concat_all_videos(intermediate_videos, output)

    # 中間ファイル削除
    for f in intermediate_videos:
        f.unlink()
```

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

### 3.1 にじボイス（NijiVoice）**【初期実装対象】**

| 項目 | 詳細 |
|------|------|
| ライブラリ | `requests` 2.x（HTTP API） |
| 公式サイト | https://nijivoice.com/ |
| 認証 | API キー |
| タイムスタンプ | word レベルのタイムスタンプ対応 |
| 料金 | 従量課金制 |

**にじボイスを選んだ理由:**
- 高品質な日本語音声合成
- 豊富な日本語ボイスバリエーション
- シンプルな REST API
- word レベルのタイムスタンプ取得可能
- 日本語に特化した自然な発音

**主要機能:**
- 複数の日本語音声キャラクター
- 感情表現・抑揚調整
- 速度・ピッチ調整
- タイムスタンプ付き音声合成

**認証設定:**
```bash
export NIJIVOICE_API_KEY="your-api-key"
```

**主要 API:**
```python
import requests

# 音声合成リクエスト
def synthesize_audio(text: str, voice_id: str, api_key: str):
    """にじボイスで音声合成"""
    url = "https://api.nijivoice.com/v1/synthesis"
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json"
    }
    payload = {
        "text": text,
        "voice_id": voice_id,
        "speed": 1.0,
        "pitch": 0.0,
        "output_format": "mp3",
        "with_timestamps": True  # タイムスタンプ取得
    }

    response = requests.post(url, headers=headers, json=payload)
    response.raise_for_status()

    result = response.json()
    return {
        "audio_data": result["audio"],  # Base64エンコード
        "timestamps": result["timestamps"],  # word単位のタイムスタンプ
        "duration": result["duration"]
    }
```

**タイムスタンプ形式:**
```python
# にじボイスのタイムスタンプ例
timestamps = [
    {"word": "今日", "start": 0.0, "end": 0.5},
    {"word": "の", "start": 0.5, "end": 0.6},
    {"word": "プレゼンテーション", "start": 0.6, "end": 1.8},
    {"word": "では", "start": 1.8, "end": 2.1},
]
```

**実装の優先度:**
- ✅ **MVP (v0.1.0)**: にじボイスのみ実装
- 🔜 **v0.2.0以降**: 他のエンジン追加（プラグイン形式）

### 3.2 TTS エンジンの拡張性設計

**抽象基底クラス（`TTSEngine`）:**

すべてのTTSエンジンは、共通インターフェースを実装します。

```python
from abc import ABC, abstractmethod
from pathlib import Path
from typing import Optional

class TTSEngine(ABC):
    """TTS エンジンの抽象基底クラス"""

    @abstractmethod
    def synthesize(
        self,
        text: str,
        voice_id: str,
        output_path: Path,
        **kwargs
    ) -> dict:
        """
        音声合成を実行

        Returns:
            {
                "audio_path": Path,  # 生成された音声ファイルのパス
                "duration": float,   # 音声の長さ（秒）
                "timestamps": Optional[list[dict]],  # タイムスタンプ（あれば）
            }
        """
        pass

    @abstractmethod
    def get_available_voices(self) -> list[str]:
        """利用可能な音声IDのリストを取得"""
        pass

    @abstractmethod
    def validate_config(self, config: dict) -> bool:
        """設定の妥当性を検証"""
        pass
```

**ファクトリパターン:**

エンジンの選択は、ファクトリクラスで管理します。

```python
class TTSEngineFactory:
    """TTS エンジンのファクトリ"""

    _engines: dict[str, type[TTSEngine]] = {
        "nijivoice": NijiVoiceEngine,  # MVP で実装
        # 将来追加予定:
        # "google": GoogleTTSEngine,
        # "polly": PollyEngine,
        # "voicevox": VoicevoxEngine,
    }

    @classmethod
    def create(cls, engine_type: str, config: dict) -> TTSEngine:
        """指定されたエンジンのインスタンスを生成"""
        if engine_type not in cls._engines:
            raise ValueError(f"Unknown engine: {engine_type}")

        engine_class = cls._engines[engine_type]
        return engine_class(config)

    @classmethod
    def register_engine(cls, name: str, engine_class: type[TTSEngine]):
        """新しいエンジンを登録（プラグイン用）"""
        cls._engines[name] = engine_class
```

### 3.3 将来サポート予定のエンジン

初期バージョンでは実装しませんが、同じインターフェースで以下のエンジンもサポート可能：

**Google Cloud Text-to-Speech:**
- 高品質な Neural2 音声
- SSML マークによるタイムスタンプ
- ライブラリ: `google-cloud-texttospeech`
- 実装クラス: `GoogleTTSEngine(TTSEngine)`

**Amazon Polly:**
- Neural エンジン対応
- SpeechMarks によるタイムスタンプ
- ライブラリ: `boto3`
- 実装クラス: `PollyEngine(TTSEngine)`

**VOICEVOX Engine:**
- ローカル実行（無料）
- 複数の日本語音声
- ライブラリ: `requests`（HTTP API）
- 実装クラス: `VoicevoxEngine(TTSEngine)`

**カスタムエンジン:**
- ユーザー独自のTTSエンジンも`TTSEngine`を継承すれば追加可能
- `TTSEngineFactory.register_engine()`で登録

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

# ロギング & 進捗表示
structlog = "^23.0"
tqdm = "^4.66"

# リトライ & メディア処理
tenacity = "^8.2"
ffmpeg-python = "^0.2"

# キャッシュ & ファイル操作
diskcache = "^5.6"
send2trash = "^1.8"
more-itertools = "^10.1"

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

**ドキュメントバージョン:** 1.1
**最終更新日:** 2025-10-16
**変更履歴:**
- v1.1 (2025-10-16): 6つの新規ライブラリ追加（tqdm, tenacity, ffmpeg-python, diskcache, send2trash, more-itertools）
- v1.0 (2025-10-16): 初版作成

**関連ドキュメント:** [design.md](design.md), [architecture.md](architecture.md)
