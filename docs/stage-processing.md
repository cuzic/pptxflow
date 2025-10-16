# ステージ処理詳細ドキュメント

各ステージの内部処理を詳細に日本語で記載します。

---

## 目次

1. [export-png - PNG エクスポート処理](#1-export-png---png-エクスポート処理)
2. [extract-srt - SRT 抽出処理](#2-extract-srt---srt-抽出処理)
3. [synth-audio - TTS 音声合成処理](#3-synth-audio---tts-音声合成処理)
4. [resolve-srt - SRT タイミング確定処理](#4-resolve-srt---srt-タイミング確定処理)
5. [build-slide - スライド動画生成処理](#5-build-slide---スライド動画生成処理)
6. [concat - 動画連結処理](#6-concat---動画連結処理)
7. [pipeline - パイプライン実行処理](#7-pipeline---パイプライン実行処理)

---

## 1. export-png - PNG エクスポート処理

### 1.1 処理概要

PowerPoint ファイル（.pptx）を LibreOffice の headless モードで起動し、各スライドを PNG 画像に変換します。

### 1.2 詳細処理フロー

#### ステップ 1: 入力検証

```python
def validate_inputs(pptx_path: Path, out_dir: Path):
    """入力パラメータの検証"""
    # 1. PPTX ファイルの存在確認
    if not pptx_path.exists():
        raise FileNotFoundError(f"PPTX file not found: {pptx_path}")

    # 2. PPTX ファイルの妥当性確認
    if pptx_path.suffix.lower() != '.pptx':
        raise ValueError(f"Invalid file type: {pptx_path.suffix}")

    # 3. MIME タイプ確認（オプション）
    mime_type = magic.from_file(str(pptx_path), mime=True)
    expected = 'application/vnd.openxmlformats-officedocument.presentationml.presentation'
    if mime_type != expected:
        raise ValueError(f"Invalid MIME type: {mime_type}")

    # 4. 出力ディレクトリの親が存在するか確認
    if not out_dir.parent.exists():
        raise ValueError(f"Parent directory does not exist: {out_dir.parent}")
```

#### ステップ 2: 出力ディレクトリ準備

```python
def prepare_output_directory(out_dir: Path, overwrite: bool):
    """出力ディレクトリの準備"""
    if out_dir.exists():
        if overwrite:
            # 既存ファイルを削除
            import shutil
            shutil.rmtree(out_dir)
            out_dir.mkdir(parents=True)
        else:
            # 既存ファイルがあればエラー
            existing_files = list(out_dir.glob('slide_*.png'))
            if existing_files:
                raise FileExistsError(
                    f"Output directory contains {len(existing_files)} PNG files. "
                    f"Use --overwrite to replace them."
                )
    else:
        # ディレクトリ作成
        out_dir.mkdir(parents=True, exist_ok=True)
```

#### ステップ 3: スライド数の取得

```python
def get_slide_count(pptx_path: Path) -> int:
    """PPTX からスライド数を取得"""
    from pptx import Presentation

    prs = Presentation(str(pptx_path))
    return len(prs.slides)
```

#### ステップ 4: LibreOffice による変換

```python
def export_slides_to_png(
    pptx_path: Path,
    temp_dir: Path,
    dpi: int,
    soffice_path: str = "soffice"
):
    """LibreOffice で PPTX → PNG 変換"""

    # 1. 一時ディレクトリ作成
    temp_output = temp_dir / "output"
    temp_output.mkdir(parents=True, exist_ok=True)

    # 2. soffice コマンド構築
    # LibreOffice は --convert-to で一括変換
    cmd = [
        soffice_path,
        '--headless',                    # GUI なし
        '--convert-to', 'png',           # PNG 形式
        '--outdir', str(temp_output),    # 出力先
        str(pptx_path.resolve())         # 入力ファイル（絶対パス）
    ]

    # DPI 設定（LibreOffice の場合は環境変数で制御）
    env = os.environ.copy()
    # 解像度を上げる場合の設定（実装依存）
    if dpi != 96:
        # 実際には soffice のフィルタオプションで指定
        # 例: --infilter="impress_png_Export:PixelWidth=2048,PixelHeight=1536"
        pass

    # 3. コマンド実行
    logger.info(f"Running: {' '.join(cmd)}")
    result = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        timeout=soffice_timeout,  # タイムアウト設定
        env=env
    )

    # 4. エラーチェック
    if result.returncode != 0:
        logger.error(f"soffice stderr: {result.stderr}")
        raise ExternalToolError(
            f"LibreOffice conversion failed: {result.stderr}"
        )

    return temp_output
```

**LibreOffice の動作詳細:**
- `--headless` モードでは GUI を起動せずにバックグラウンドで変換
- PPTX を開いて各スライドを個別に PNG としてレンダリング
- 出力ファイル名は LibreOffice が自動命名（例: `slides_1.png`, `slides_2.png`）

#### ステップ 5: ファイル名の正規化（tqdm で進捗表示）

```python
from tqdm import tqdm

def normalize_filenames(temp_output: Path, out_dir: Path, slide_count: int):
    """LibreOffice の出力ファイルを連番にリネーム"""

    # 1. LibreOffice が生成したファイルを検索
    # パターン例: slides_1.png, slides_2.png, ...
    generated_files = sorted(temp_output.glob('*.png'))

    if len(generated_files) != slide_count:
        logger.warning(
            f"Expected {slide_count} slides, found {len(generated_files)} PNG files"
        )

    # 2. ファイルを連番にリネーム（進捗表示付き）
    for i, src_file in tqdm(
        enumerate(generated_files, start=1),
        total=len(generated_files),
        desc="Renaming PNG files",
        unit="file"
    ):
        # ゼロパディング 3 桁
        # 1000 スライド以上の場合は自動調整
        padding = max(3, len(str(slide_count)))
        dst_filename = f"slide_{i:0{padding}d}.png"
        dst_path = out_dir / dst_filename

        # 移動（またはコピー）
        shutil.move(str(src_file), str(dst_path))
        logger.debug(f"Renamed: {src_file.name} → {dst_filename}")

    logger.info(f"Exported {len(generated_files)} slides to {out_dir}")
```

#### ステップ 6: スライド範囲のフィルタリング

```python
def filter_by_range(out_dir: Path, slide_range: str):
    """slide-range に基づいてフィルタリング"""

    if slide_range == "1-":
        # 全スライド対象
        return

    # 1. 範囲をパース
    target_slides = parse_slide_range(slide_range)
    # 例: "1-5,10" → {1, 2, 3, 4, 5, 10}

    # 2. 対象外のファイルを削除
    all_files = sorted(out_dir.glob('slide_*.png'))
    for png_file in all_files:
        # ファイル名から番号抽出
        match = re.search(r'slide_(\d+)\.png', png_file.name)
        if match:
            slide_num = int(match.group(1))
            if slide_num not in target_slides:
                png_file.unlink()
                logger.debug(f"Removed (out of range): {png_file.name}")

def parse_slide_range(range_str: str) -> set[int]:
    """スライド範囲文字列をパース"""
    # "1-5,10,15-20" → {1,2,3,4,5,10,15,16,17,18,19,20}
    result = set()

    for part in range_str.split(','):
        if '-' in part:
            start, end = part.split('-')
            start = int(start) if start else 1
            end = int(end) if end else float('inf')
            result.update(range(start, end + 1))
        else:
            result.add(int(part))

    return result
```

#### ステップ 7: メタデータ保存

```python
def save_metadata(out_dir: Path, metadata: dict):
    """実行メタデータを JSON で保存"""
    metadata_file = out_dir.parent / 'logs' / 'export_png.json'
    metadata_file.parent.mkdir(parents=True, exist_ok=True)

    metadata_content = {
        'timestamp': datetime.now().isoformat(),
        'slide_count': metadata['slide_count'],
        'dpi': metadata['dpi'],
        'output_dir': str(out_dir),
        'files': [f.name for f in sorted(out_dir.glob('slide_*.png'))]
    }

    with open(metadata_file, 'w', encoding='utf-8') as f:
        json.dump(metadata_content, f, indent=2, ensure_ascii=False)
```

### 1.3 パフォーマンス最適化

#### キャッシュ機能（diskcache 使用）

```python
import diskcache as dc
import hashlib
import json

def check_cache(pptx_path: Path, out_dir: Path, config: Config) -> bool:
    """diskcache を使ってキャッシュを確認"""
    if not config.cache.enable or not config.cache.cache_png:
        return False

    # 1. diskcache インスタンス作成
    cache = dc.Cache(str(config.cache.dir / 'png'))

    # 2. キャッシュキー生成
    cache_key = _generate_cache_key(pptx_path, config)

    # 3. キャッシュが存在するか確認
    if cache_key in cache:
        # キャッシュデータ取得
        cached_files = cache.get(cache_key)

        if cached_files:
            # キャッシュされたファイルを復元
            logger.info(f"Cache hit for {pptx_path.name}")
            _restore_cached_files(cached_files, out_dir)
            return True

    logger.debug(f"Cache miss for {pptx_path.name}")
    return False

def save_to_cache(pptx_path: Path, out_dir: Path, config: Config):
    """生成した PNG をキャッシュに保存"""
    if not config.cache.enable or not config.cache.cache_png:
        return

    cache = dc.Cache(str(config.cache.dir / 'png'))
    cache_key = _generate_cache_key(pptx_path, config)

    # 生成されたファイルを収集
    png_files = sorted(out_dir.glob('slide_*.png'))

    # ファイルデータをキャッシュに保存
    cached_files = {}
    for png_file in png_files:
        cached_files[png_file.name] = png_file.read_bytes()

    # TTL 付きでキャッシュ保存（デフォルト: 7日）
    ttl_seconds = int(parse_duration(config.cache.ttl).total_seconds())
    cache.set(cache_key, cached_files, expire=ttl_seconds)

    logger.info(f"Saved {len(png_files)} files to cache")

def _generate_cache_key(pptx_path: Path, config: Config) -> str:
    """キャッシュキーを生成"""
    # PPTX ファイルのハッシュ
    pptx_hash = hashlib.sha256(pptx_path.read_bytes()).hexdigest()[:16]

    # 設定のハッシュ
    config_data = {
        'dpi': config.export.dpi,
        'format': config.export.format,
        'background': config.export.background
    }
    config_str = json.dumps(config_data, sort_keys=True)
    config_hash = hashlib.sha256(config_str.encode()).hexdigest()[:8]

    return f"{pptx_hash}_{config_hash}"

def _restore_cached_files(cached_files: dict, out_dir: Path):
    """キャッシュからファイルを復元"""
    out_dir.mkdir(parents=True, exist_ok=True)

    for filename, content in cached_files.items():
        output_path = out_dir / filename
        output_path.write_bytes(content)

    logger.debug(f"Restored {len(cached_files)} files from cache")
```

### 1.4 エラーハンドリング

#### LibreOffice 起動失敗

```python
def handle_soffice_error(error: subprocess.CalledProcessError):
    """LibreOffice エラーの詳細解析"""
    stderr = error.stderr.lower()

    if 'command not found' in stderr or 'no such file' in stderr:
        raise ExternalToolError(
            "LibreOffice (soffice) not found. "
            "Install: sudo apt-get install libreoffice"
        )

    if 'timeout' in stderr or error.returncode == -9:
        raise TimeoutError(
            f"LibreOffice conversion timed out. "
            f"Increase 'export.soffice_timeout' in config."
        )

    if 'permission denied' in stderr:
        raise PermissionError(
            "Cannot write to output directory. Check permissions."
        )

    # その他のエラー
    raise ExternalToolError(f"LibreOffice error: {error.stderr}")
```

---

## 2. extract-srt - SRT 抽出処理

### 2.1 処理概要

PPTX の Speaker Notes を読み取り、行単位で分割して SRT（字幕）ファイルを生成します。

### 2.2 詳細処理フロー

#### ステップ 1: PPTX から Speaker Notes 読み取り

```python
def extract_notes_from_pptx(pptx_path: Path) -> dict[int, str]:
    """PPTX から各スライドの Speaker Notes を抽出"""
    from pptx import Presentation

    prs = Presentation(str(pptx_path))
    notes_dict = {}

    for i, slide in enumerate(prs.slides, start=1):
        # Speaker Notes を取得
        if slide.has_notes_slide:
            notes_slide = slide.notes_slide
            text_frame = notes_slide.notes_text_frame

            # テキストを結合
            notes_text = text_frame.text

            if notes_text.strip():
                notes_dict[i] = notes_text
                logger.debug(f"Slide {i}: {len(notes_text)} characters")
            else:
                logger.warning(f"Slide {i}: No notes found")
        else:
            logger.warning(f"Slide {i}: No notes slide")

    logger.info(f"Extracted notes from {len(notes_dict)} slides")
    return notes_dict
```

**python-pptx の動作:**
- `slide.notes_slide` で Notes スライドにアクセス
- `notes_text_frame.text` でテキストを一括取得
- 改行やフォーマットはプレーンテキストとして取得

#### ステップ 2: テキストの前処理

```python
def preprocess_notes_text(text: str, config: SrtConfig) -> str:
    """ノートテキストの前処理"""

    # 1. 改行の正規化
    if config.normalize_newlines:
        text = text.replace('\r\n', '\n').replace('\r', '\n')

    # 2. 制御文字の削除
    if config.remove_control_chars:
        # 改行・タブ以外の制御文字を削除
        import unicodedata
        text = ''.join(
            char for char in text
            if unicodedata.category(char)[0] != 'C' or char in '\n\t'
        )

    # 3. HTML 特殊文字のエスケープ
    if config.escape_html:
        import html
        text = html.escape(text, quote=False)

    # 4. SSML 特殊文字のエスケープ（TTS 用）
    if config.escape_ssml:
        text = (text
            .replace('&', '&amp;')
            .replace('<', '&lt;')
            .replace('>', '&gt;')
            .replace('"', '&quot;')
            .replace("'", '&apos;'))

    return text
```

#### ステップ 3: 行への分割

```python
def split_into_lines(text: str, config: SrtConfig) -> list[str]:
    """テキストを行に分割"""

    # 1. 行区切り文字で分割
    lines = text.split(config.line_separator)

    # 2. フィルタリング
    filtered_lines = []
    for line in lines:
        # 空行を無視
        if config.ignore_empty_lines and not line:
            continue

        # 空白のみの行を無視
        if config.ignore_whitespace_only and not line.strip():
            continue

        # 前後の空白を削除
        if config.trim_lines:
            line = line.strip()

        # 長すぎる行を分割
        if config.max_line_length and len(line) > config.max_line_length:
            # 文字数で分割（日本語対応）
            chunks = [
                line[i:i+config.max_line_length]
                for i in range(0, len(line), config.max_line_length)
            ]
            filtered_lines.extend(chunks)
        else:
            filtered_lines.append(line)

    logger.debug(f"Split into {len(filtered_lines)} lines")
    return filtered_lines
```

**行分割の工夫:**
- 日本語の場合、単語境界がないため文字数で単純分割
- 英語の場合は単語境界を考慮（将来拡張）

#### ステップ 4: Subtitle オブジェクトの生成（srt ライブラリ使用）

```python
import srt
from datetime import timedelta

def create_subtitle_objects(lines: list[str]) -> list[srt.Subtitle]:
    """行文字列から srt.Subtitle オブジェクトを生成"""
    subtitles = []

    for i, text in enumerate(lines, start=1):
        # 可視文字数をカウント（文字数按分用）
        char_count = len([c for c in text if not c.isspace()])

        # srt.Subtitle オブジェクト作成（仮の時刻）
        subtitle = srt.Subtitle(
            index=i,
            start=timedelta(seconds=0),  # 仮の値
            end=timedelta(seconds=1),    # 仮の値
            content=text
        )
        # 文字数を属性として追加（後の処理で使用）
        subtitle.char_count = char_count
        subtitles.append(subtitle)

    return subtitles
```

**srt.Subtitle の構造:**
```python
@dataclass
class Subtitle:
    index: int                # 字幕番号（1始まり）
    start: timedelta          # 開始時刻
    end: timedelta            # 終了時刻
    content: str              # テキスト内容
    proprietary: str = ''     # 独自データ（通常は空）
```

#### ステップ 5: タイミングの設定

**placeholder モード:**
```python
def set_placeholder_timing(subtitles: list[srt.Subtitle]) -> list[srt.Subtitle]:
    """プレースホルダー時刻を設定"""
    for subtitle in subtitles:
        # すべて 00:00:00,000 → 00:00:01,000
        subtitle.start = timedelta(seconds=0)
        subtitle.end = timedelta(seconds=1)

    return subtitles
```

**estimated モード（文字数按分）:**
```python
def set_estimated_timing(
    subtitles: list[srt.Subtitle],
    config: TimingConfig
) -> list[srt.Subtitle]:
    """文字数から暫定時刻を推定"""

    # 1. 総文字数を計算
    total_chars = sum(sub.char_count for sub in subtitles)
    if total_chars == 0:
        return set_placeholder_timing(subtitles)

    # 2. CPS（文字/秒）から総時間を推定
    estimated_total_time = total_chars / config.cps

    # 3. 各行に時間を按分
    current_time = 0.0
    for subtitle in subtitles:
        # この行にかかる時間
        proportion = subtitle.char_count / total_chars
        duration = proportion * estimated_total_time

        # 最小時間を保証
        duration = max(config.min_seconds, duration)

        # 時刻を設定（timedelta で）
        subtitle.start = timedelta(seconds=current_time)
        subtitle.end = timedelta(seconds=current_time + duration)

        # 次の行のための時間を進める（ギャップを追加）
        current_time += duration + config.gap_seconds

    logger.info(f"Estimated total time: {current_time:.1f} seconds")
    return subtitles
```

**按分アルゴリズムの詳細:**
```
総文字数: C_total = Σ C_i
CPS (Characters Per Second): cps = 6.5

各行の時間:
  t_i = max(min_seconds, (C_i / C_total) * (C_total / cps))
      = max(min_seconds, C_i / cps)

累積時刻:
  start_i = Σ(t_j + gap) for j < i
  end_i = start_i + t_i
```

#### ステップ 6: SRT ファイルの書き込み（srt ライブラリ使用）

```python
def write_srt_file(subtitles: list[srt.Subtitle], output_path: Path):
    """SRT フォーマットでファイルを書き込み"""

    # srt.compose() で SRT 形式の文字列を生成
    srt_content = srt.compose(subtitles)

    # ファイルに書き込み
    with open(output_path, 'w', encoding='utf-8') as f:
        f.write(srt_content)

    logger.info(f"Wrote {len(subtitles)} subtitles to {output_path}")
```

**srt.compose() の利点:**
- タイムスタンプの形式を自動で正しく生成
- インデックスの採番を自動化
- SRT 仕様に完全準拠

**SRT フォーマット仕様:**
```
1                          ← 字幕番号
00:00:00,000 --> 00:00:03,500  ← 開始 --> 終了
今日のプレゼンテーションでは  ← テキスト
                           ← 空行

2
00:00:03,600 --> 00:00:08,100
新製品の概要をご紹介します

...
```

### 2.3 エラーハンドリング

```python
def handle_extract_errors(pptx_path: Path):
    """抽出時のエラーハンドリング"""
    try:
        notes = extract_notes_from_pptx(pptx_path)
    except Exception as e:
        if 'zip' in str(e).lower():
            raise ValueError(
                f"Invalid PPTX file (not a valid ZIP): {pptx_path}"
            )
        if 'permission' in str(e).lower():
            raise PermissionError(
                f"Cannot read PPTX file: {pptx_path}"
            )
        raise

    if not notes:
        raise NoNotesFoundError(
            f"No Speaker Notes found in {pptx_path}. "
            f"Add notes to slides before extracting."
        )
```

---

## 3. synth-audio - TTS 音声合成処理

### 3.1 処理概要

Speaker Notes のテキストを TTS エンジンに送信し、スライド単位で音声ファイルを生成します。
Google/Polly の場合は行境界のタイムスタンプも取得します。

### 3.2 詳細処理フロー

#### ステップ 1: ノートテキストの取得

```python
def get_notes_for_synthesis(pptx_path: Path) -> dict[int, str]:
    """TTS 用にノートテキストを取得"""
    notes = extract_notes_from_pptx(pptx_path)

    # 空のノートを除外
    filtered_notes = {
        slide_num: text
        for slide_num, text in notes.items()
        if text.strip()
    }

    return filtered_notes
```

#### ステップ 2: エンジンの初期化

```python
def initialize_engine(config: EngineConfig) -> TTSEngine:
    """TTS エンジンを初期化"""
    engine_type = config.type

    if engine_type == 'google':
        from pptxflow.engines.google_tts import GoogleTTSEngine
        engine = GoogleTTSEngine(config.google)

        # 認証確認
        try:
            engine.test_connection()
        except Exception as e:
            raise GoogleAuthError(
                "Google TTS authentication failed. "
                "Set GOOGLE_APPLICATION_CREDENTIALS environment variable."
            ) from e

    elif engine_type == 'polly':
        from pptxflow.engines.polly_tts import PollyTTSEngine
        engine = PollyTTSEngine(config.polly)

        # 認証確認
        try:
            engine.test_connection()
        except Exception as e:
            raise PollyAuthError(
                "AWS Polly authentication failed. "
                "Run 'aws configure' or set AWS credentials."
            ) from e

    elif engine_type == 'voicevox':
        from pptxflow.engines.voicevox_tts import VoicevoxTTSEngine
        engine = VoicevoxTTSEngine(config.voicevox)

        # 接続確認
        try:
            engine.test_connection()
        except Exception as e:
            raise VoicevoxConnectionError(
                f"Cannot connect to VOICEVOX at {config.voicevox.base_url}. "
                f"Start VOICEVOX engine: docker run -p 50021:50021 voicevox/voicevox_engine"
            ) from e

    else:
        raise ValueError(f"Unknown engine type: {engine_type}")

    logger.info(f"Initialized TTS engine: {engine_type}")
    return engine
```

#### ステップ 3: 並列処理の準備

```python
def setup_parallel_processing(config: EngineConfig):
    """並列処理の設定"""
    parallel = config.common.parallel

    # ThreadPoolExecutor（I/O バウンド）
    executor = ThreadPoolExecutor(max_workers=parallel)

    # レート制限用セマフォ
    rate_limit = config.common.rate_limit
    rate_semaphore = Semaphore(rate_limit)

    # リトライ設定
    retry_config = {
        'max_retries': config.common.retry,
        'base_delay': config.common.retry_delay,
        'backoff': config.common.retry_backoff
    }

    return executor, rate_semaphore, retry_config
```

#### ステップ 4: 行境界位置の計算

```python
def calculate_line_positions(text: str) -> list[int]:
    """テキスト内の行境界位置（文字インデックス）を計算"""
    lines = text.split('\n')
    positions = []
    current_pos = 0

    for i, line in enumerate(lines):
        if line.strip():  # 空行は無視
            positions.append(current_pos)
        current_pos += len(line) + 1  # +1 は改行文字

    return positions
```

#### ステップ 5: TTS 合成（エンジン別）

**Google TTS の場合:**

```python
class GoogleTTSEngine(TTSEngine):
    def synthesize(
        self,
        text: str,
        output_path: Path,
        voice: str,
        speed: float = 1.0,
        format: str = 'mp3',
        mark_positions: list[int] | None = None
    ) -> SynthesisResult:
        """Google TTS で音声合成"""

        # 1. SSML 構築（行ごとに <mark> タグ挿入）
        ssml = self._build_ssml_with_marks(text, mark_positions)

        # 2. API リクエスト準備
        synthesis_input = texttospeech.SynthesisInput(ssml=ssml)

        voice_params = texttospeech.VoiceSelectionParams(
            language_code=voice[:5],  # "ja-JP"
            name=voice                # "ja-JP-Neural2-B"
        )

        audio_config = texttospeech.AudioConfig(
            audio_encoding=texttospeech.AudioEncoding.MP3,
            speaking_rate=speed,
            pitch=self.config.pitch,
            volume_gain_db=self.config.volume_gain_db
        )

        # 3. API 呼び出し
        response = self.client.synthesize_speech(
            input=synthesis_input,
            voice=voice_params,
            audio_config=audio_config,
            enable_time_pointing=['SSML_MARK']  # タイムスタンプ有効化
        )

        # 4. 音声ファイル保存
        output_path.write_bytes(response.audio_content)

        # 5. タイムスタンプ抽出
        timepoints = [
            {'mark': tp.mark_name, 'time_sec': tp.time_seconds}
            for tp in response.timepoints
        ]

        # 6. 音声長を取得
        duration = self._get_duration_ffprobe(output_path)

        return SynthesisResult(
            audio_path=output_path,
            duration_sec=duration,
            timepoints=timepoints,
            raw_marks={'timepoints': timepoints}
        )

    def _build_ssml_with_marks(
        self,
        text: str,
        mark_positions: list[int] | None
    ) -> str:
        """SSML で <mark> タグを挿入"""
        if not mark_positions:
            # marks なしの場合は通常の SSML
            return f'<speak>{text}</speak>'

        # 行ごとに <mark> を挿入
        lines = text.split('\n')
        ssml_parts = ['<speak>']

        for i, line in enumerate(lines):
            if line.strip():
                # LINE_000, LINE_001, ... というマーク名
                mark_name = f'LINE_{i:03d}'
                ssml_parts.append(f'<mark name="{mark_name}"/>{line}')

        ssml_parts.append('</speak>')
        return ''.join(ssml_parts)
```

**SSML の例:**
```xml
<speak>
  <mark name="LINE_000"/>今日のプレゼンテーションでは
  <mark name="LINE_001"/>新製品の概要をご紹介します
  <mark name="LINE_002"/>まず機能面から説明いたします
</speak>
```

**Amazon Polly の場合:**

```python
class PollyTTSEngine(TTSEngine):
    def synthesize(
        self,
        text: str,
        output_path: Path,
        voice: str,
        speed: float = 1.0,
        format: str = 'mp3',
        mark_positions: list[int] | None = None
    ) -> SynthesisResult:
        """Amazon Polly で音声合成"""

        # 1. SSML 構築（Polly 用）
        ssml = self._build_polly_ssml(text, speed)

        # 2. 音声合成リクエスト
        response = self.client.synthesize_speech(
            Text=ssml,
            TextType='ssml',
            VoiceId=voice,
            Engine=self.config.engine,  # 'neural' or 'standard'
            OutputFormat=format,
            SampleRate=self.config.sample_rate
        )

        # 3. 音声ファイル保存
        with open(output_path, 'wb') as f:
            f.write(response['AudioStream'].read())

        # 4. SpeechMarks 取得（タイムスタンプ用）
        speech_marks = self._get_speech_marks(text, voice)

        # 5. 音声長を取得
        duration = self._get_duration_ffprobe(output_path)

        return SynthesisResult(
            audio_path=output_path,
            duration_sec=duration,
            timepoints=None,  # Polly は後処理で timepoints に変換
            raw_marks={'speech_marks': speech_marks}
        )

    def _get_speech_marks(self, text: str, voice: str) -> list[dict]:
        """SpeechMarks を取得（別リクエスト）"""
        response = self.client.synthesize_speech(
            Text=text,
            VoiceId=voice,
            OutputFormat='json',  # SpeechMarks 形式
            SpeechMarkTypes=self.config.speech_mark_types  # ['sentence', 'word']
        )

        # JSON Lines 形式をパース
        marks = []
        for line in response['AudioStream'].read().decode().strip().split('\n'):
            marks.append(json.loads(line))

        return marks
```

**VOICEVOX の場合:**

```python
class VoicevoxTTSEngine(TTSEngine):
    def synthesize(
        self,
        text: str,
        output_path: Path,
        voice: str,  # 使用しない（speaker_id を使用）
        speed: float = 1.0,
        format: str = 'mp3',
        mark_positions: list[int] | None = None
    ) -> SynthesisResult:
        """VOICEVOX で音声合成"""

        # 1. 音声クエリ作成
        query_url = f"{self.config.base_url}/audio_query"
        query_params = {
            'text': text,
            'speaker': self.config.speaker_id
        }

        response = requests.post(query_url, params=query_params)
        response.raise_for_status()
        audio_query = response.json()

        # 2. パラメータ調整
        audio_query['speedScale'] = self.config.speed_scale
        audio_query['pitchScale'] = self.config.pitch_scale
        audio_query['intonationScale'] = self.config.intonation_scale
        audio_query['volumeScale'] = self.config.volume_scale
        audio_query['prePhonemeLength'] = self.config.pre_phoneme_length
        audio_query['postPhonemeLength'] = self.config.post_phoneme_length
        audio_query['outputSamplingRate'] = self.config.output_sampling_rate

        # 3. 音声合成
        synthesis_url = f"{self.config.base_url}/synthesis"
        synthesis_params = {
            'speaker': self.config.speaker_id
        }

        response = requests.post(
            synthesis_url,
            params=synthesis_params,
            json=audio_query,
            timeout=self.config.timeout
        )
        response.raise_for_status()

        # 4. WAV 保存（または MP3 に変換）
        if format == 'wav':
            output_path.write_bytes(response.content)
        else:
            # WAV → MP3 変換（ffmpeg）
            wav_temp = output_path.with_suffix('.wav')
            wav_temp.write_bytes(response.content)
            self._convert_to_mp3(wav_temp, output_path)
            wav_temp.unlink()

        # 5. 音声長を取得
        duration = self._get_duration_ffprobe(output_path)

        return SynthesisResult(
            audio_path=output_path,
            duration_sec=duration,
            timepoints=None,  # VOICEVOX はタイムスタンプなし
            raw_marks=None
        )
```

#### ステップ 6: 並列実行とリトライ（tenacity + tqdm 使用）

```python
from tenacity import (
    retry,
    stop_after_attempt,
    wait_exponential,
    retry_if_exception_type,
    before_sleep_log
)
from tqdm import tqdm
from concurrent.futures import ThreadPoolExecutor, as_completed
import logging

logger = logging.getLogger(__name__)

def synthesize_all_slides_parallel(
    notes: dict[int, str],
    engine: TTSEngine,
    output_dir: Path,
    marks_dir: Path | None,
    executor: ThreadPoolExecutor,
    rate_semaphore: Semaphore,
    retry_config: dict
) -> dict[int, SynthesisResult]:
    """全スライドを並列で音声合成（tqdm で進捗表示）"""

    results = {}
    errors = {}

    # 各スライドの処理をサブミット
    futures = {}
    for slide_num, text in notes.items():
        future = executor.submit(
            synthesize_slide,
            engine, text, slide_num, output_dir, marks_dir,
            rate_semaphore, retry_config
        )
        futures[future] = slide_num

    # 完了を待機（tqdm で進捗表示）
    for future in tqdm(
        as_completed(futures),
        total=len(futures),
        desc="TTS synthesis",
        unit="slide"
    ):
        slide_num = futures[future]
        try:
            result = future.result()
            results[slide_num] = result
        except Exception as e:
            errors[slide_num] = e
            logger.error(f"Slide {slide_num} failed: {e}")

    # エラーサマリー
    if errors:
        logger.warning(f"{len(errors)} slides failed:")
        for slide_num, error in errors.items():
            logger.warning(f"  Slide {slide_num}: {error}")

    return results

# tenacity デコレータでリトライを簡潔に実装
def synthesize_slide(
    engine: TTSEngine,
    text: str,
    slide_num: int,
    output_dir: Path,
    marks_dir: Path | None,
    rate_semaphore: Semaphore,
    retry_config: dict
) -> SynthesisResult:
    """リトライ付き音声合成"""

    # tenacity デコレータを動的に適用
    @retry(
        stop=stop_after_attempt(retry_config['max_retries'] + 1),
        wait=wait_exponential(
            multiplier=retry_config['base_delay'],
            max=60  # 最大60秒待機
        ),
        retry=retry_if_exception_type((TTSEngineError, TimeoutError, ConnectionError)),
        before_sleep=before_sleep_log(logger, logging.WARNING)
    )
    def _do_synthesize():
        # レート制限
        with rate_semaphore:
            # 出力パス
            output_path = output_dir / f"slide_{slide_num:03d}.mp3"

            # 行境界位置を計算
            mark_positions = calculate_line_positions(text)

            # 合成実行
            result = engine.synthesize(
                text=text,
                output_path=output_path,
                voice=engine.config.voice,
                speed=engine.config.speed,
                mark_positions=mark_positions
            )

            # タイムスタンプを保存
            if marks_dir and result.raw_marks:
                marks_path = marks_dir / f"slide_{slide_num:03d}.timepoints.json"
                marks_path.write_text(
                    json.dumps(result.raw_marks, indent=2, ensure_ascii=False),
                    encoding='utf-8'
                )

            return result

    try:
        return _do_synthesize()
    except Exception as e:
        raise TTSEngineError(
            f"Slide {slide_num} failed after {retry_config['max_retries'] + 1} attempts: {e}"
        ) from e
```

**tenacity の利点:**
- デコレータで簡潔に記述
- Exponential Backoff 自動実装
- リトライログが自動出力
- 例外種別ごとの制御が容易

### 3.3 タイムスタンプの処理

**Google TTS の timepoints:**
```json
{
  "engine": "google",
  "duration_sec": 15.3,
  "timepoints": [
    {"mark": "LINE_000", "time_sec": 0.0},
    {"mark": "LINE_001", "time_sec": 3.5},
    {"mark": "LINE_002", "time_sec": 8.2}
  ]
}
```

**Polly の SpeechMarks:**
```json
{
  "engine": "polly",
  "duration_sec": 14.8,
  "speech_marks": [
    {"type": "sentence", "start": 0, "end": 42, "time": 0, "value": "今日の..."},
    {"type": "sentence", "start": 42, "end": 78, "time": 3200, "value": "新製品の..."},
    {"type": "word", "start": 0, "end": 9, "time": 0, "value": "今日の"},
    ...
  ]
}
```

---

## 4. resolve-srt - SRT タイミング確定処理

### 4.1 処理概要

仮時刻の SRT ファイルに、音声ファイルの長さとタイムスタンプ情報をもとに正確な時刻を設定します。

### 4.2 詳細処理フロー

#### ステップ 1: ファイルペアの検出と処理（tqdm で進捗表示）

```python
from tqdm import tqdm

def find_file_pairs(
    srt_dir: Path,
    audio_dir: Path,
    marks_dir: Path | None
) -> list[FilePair]:
    """SRT・音声・タイムスタンプのファイルペアを検出"""

    @dataclass
    class FilePair:
        slide_num: int
        srt_path: Path
        audio_path: Path
        marks_path: Path | None

    # SRT ファイルを取得
    srt_files = sorted(srt_dir.glob('slide_*.srt'))

    pairs = []
    for srt_file in srt_files:
        # ファイル名から番号抽出
        match = re.search(r'slide_(\d+)\.srt', srt_file.name)
        if not match:
            continue

        slide_num = int(match.group(1))

        # 対応する音声ファイルを検索
        # mp3 と wav の両方を試す
        audio_path = audio_dir / f"slide_{slide_num:03d}.mp3"
        if not audio_path.exists():
            audio_path = audio_dir / f"slide_{slide_num:03d}.wav"

        if not audio_path.exists():
            logger.warning(f"Slide {slide_num}: Audio file not found")
            continue

        # タイムスタンプファイル（オプション）
        marks_path = None
        if marks_dir:
            marks_path = marks_dir / f"slide_{slide_num:03d}.timepoints.json"
            if not marks_path.exists():
                marks_path = None

        pairs.append(FilePair(
            slide_num=slide_num,
            srt_path=srt_file,
            audio_path=audio_path,
            marks_path=marks_path
        ))

    logger.info(f"Found {len(pairs)} file pairs")
    return pairs

def resolve_all_srt_files(
    pairs: list[FilePair],
    resolver: TimingResolver,
    config: TimingConfig
) -> dict[int, Path]:
    """全SRTファイルのタイミングを解決（tqdm で進捗表示）"""

    results = {}

    for pair in tqdm(pairs, desc="Resolving SRT timing", unit="slide"):
        try:
            # 1. SRT 読み込み
            subtitles = parse_srt(pair.srt_path)

            # 2. 音声長取得
            audio_duration = get_audio_duration(pair.audio_path)

            # 3. タイムスタンプ読み込み（あれば）
            marks = None
            if pair.marks_path and pair.marks_path.exists():
                with open(pair.marks_path, 'r', encoding='utf-8') as f:
                    marks = json.load(f)

            # 4. タイミング解決
            subtitles = resolver.resolve(subtitles, audio_duration, marks)

            # 5. 調整適用
            if config.adjustment.enable:
                subtitles = apply_adjustments(subtitles, config.adjustment)

            # 6. 保存
            write_resolved_srt(subtitles, pair.srt_path)

            results[pair.slide_num] = pair.srt_path

        except Exception as e:
            logger.error(f"Slide {pair.slide_num} failed: {e}")

    return results
```

#### ステップ 2: SRT ファイルの読み込み（srt ライブラリ使用）

```python
import srt
from datetime import timedelta

def parse_srt(srt_path: Path) -> list[srt.Subtitle]:
    """SRT ファイルをパース"""
    with open(srt_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # srt.parse() で Subtitle オブジェクトのリストに変換
    subtitles = list(srt.parse(content))

    # 文字数を属性として追加（文字数按分モードで使用）
    for subtitle in subtitles:
        subtitle.char_count = len([c for c in subtitle.content if not c.isspace()])

    logger.debug(f"Parsed {len(subtitles)} subtitles from {srt_path.name}")
    return subtitles
```

**srt.parse() の利点:**
- SRT フォーマットの厳密なパース
- タイムスタンプを自動的に `timedelta` に変換
- 不正な形式のエラーハンドリング
- 複数行テキストの正しい処理

**timedelta と秒の相互変換:**
```python
# timedelta → 秒
def timedelta_to_seconds(td: timedelta) -> float:
    """timedelta を秒（float）に変換"""
    return td.total_seconds()

# 秒 → timedelta
def seconds_to_timedelta(seconds: float) -> timedelta:
    """秒（float）を timedelta に変換"""
    return timedelta(seconds=seconds)

# 使用例
subtitle.start.total_seconds()  # timedelta → float
timedelta(seconds=3.5)          # float → timedelta
```

#### ステップ 3: 音声長の取得（ffmpeg-python 使用）

```python
import ffmpeg

def get_audio_duration(audio_path: Path) -> float:
    """ffmpeg-python で音声の長さを取得"""
    try:
        probe = ffmpeg.probe(str(audio_path))
        duration = float(probe['format']['duration'])

        logger.debug(f"{audio_path.name}: {duration:.2f} seconds")
        return duration

    except ffmpeg.Error as e:
        # ffmpeg のエラーを捕捉
        stderr = e.stderr.decode() if e.stderr else ''
        raise FFprobeError(
            f"Failed to probe audio file {audio_path.name}: {stderr}"
        ) from e
```

**ffmpeg-python の利点:**
- subprocess よりシンプル
- JSON パースが自動
- エラーハンドリングが容易
- Python 的な API

#### ステップ 4: タイミング解決戦略の選択

```python
def select_timing_resolver(
    engine: str,
    timing_mode: str,
    marks_available: bool,
    config: TimingConfig
) -> TimingResolver:
    """タイミング解決戦略を選択"""

    if timing_mode == 'marks' or (timing_mode == 'auto' and marks_available):
        # タイムスタンプベース
        if engine in ['google', 'polly']:
            from pptxflow.timing.marks import MarksBasedResolver
            return MarksBasedResolver(
                gap_seconds=config.gap_seconds
            )
        else:
            logger.warning(
                f"Engine '{engine}' does not support marks. "
                f"Falling back to proportional."
            )

    # 文字数按分
    from pptxflow.timing.proportional import ProportionalResolver
    return ProportionalResolver(
        min_seconds=config.min_seconds,
        max_seconds=config.max_seconds,
        gap_seconds=config.gap_seconds,
        cps=config.cps
    )
```

#### ステップ 5: タイムスタンプベースの解決

```python
import srt
from datetime import timedelta

class MarksBasedResolver(TimingResolver):
    """Google/Polly のタイムスタンプを使う resolver"""

    def resolve(
        self,
        subtitles: list[srt.Subtitle],
        audio_duration: float,
        marks: dict | None = None
    ) -> list[srt.Subtitle]:
        """timepoints から時刻を確定"""

        if not marks or 'timepoints' not in marks:
            raise ValueError('Marks required but not available')

        timepoints = marks['timepoints']

        # 各行に timepoint を割り当て
        for i, subtitle in enumerate(subtitles):
            mark_name = f'LINE_{i:03d}'

            # この行の timepoint を検索
            tp = next(
                (t for t in timepoints if t['mark'] == mark_name),
                None
            )

            if tp:
                # 開始時刻（timedelta に変換）
                subtitle.start = timedelta(seconds=tp['time_sec'])

                # 終了時刻: 次の行の開始 - gap
                if i + 1 < len(subtitles):
                    next_mark = f'LINE_{i+1:03d}'
                    next_tp = next(
                        (t for t in timepoints if t['mark'] == next_mark),
                        None
                    )
                    if next_tp:
                        end_sec = next_tp['time_sec'] - self.gap_seconds
                        subtitle.end = timedelta(seconds=end_sec)
                    else:
                        # 次の timepoint がない場合は音声の終わりまで
                        subtitle.end = timedelta(seconds=audio_duration)
                else:
                    # 最後の行
                    subtitle.end = timedelta(seconds=audio_duration)
            else:
                logger.warning(f"Subtitle {i}: No timepoint found for {mark_name}")

        return subtitles
```

#### ステップ 6: 文字数按分の解決

```python
class ProportionalResolver(TimingResolver):
    """文字数按分による resolver"""

    def resolve(
        self,
        subtitles: list[srt.Subtitle],
        audio_duration: float,
        marks: dict | None = None
    ) -> list[srt.Subtitle]:
        """文字数から時刻を按分"""

        # 総文字数
        total_chars = sum(sub.char_count for sub in subtitles)
        if total_chars == 0:
            logger.warning("No characters found in subtitles")
            return subtitles

        # 各行に時間を配分
        current_time = 0.0

        for subtitle in subtitles:
            # この行の割合
            proportion = subtitle.char_count / total_chars

            # この行の長さ（秒）
            raw_duration = proportion * audio_duration

            # 最小・最大時間で制約
            duration = max(
                self.min_seconds,
                min(self.max_seconds, raw_duration)
            )

            # ギャップを引く
            duration -= self.gap_seconds
            duration = max(self.min_seconds, duration)

            # 時刻を設定（timedelta に変換）
            subtitle.start = timedelta(seconds=current_time)
            subtitle.end = timedelta(seconds=current_time + duration)

            # 次の行のために時間を進める
            current_time = subtitle.end.total_seconds() + self.gap_seconds

        # 最後の行の終了時刻を音声長に合わせる
        if subtitles:
            subtitles[-1].end = timedelta(seconds=audio_duration)

        logger.info(
            f"Resolved timing: {len(subtitles)} subtitles, "
            f"total {audio_duration:.1f}s"
        )
        return subtitles
```

**按分アルゴリズムの詳細:**
```
入力:
  lines: [Line_1, Line_2, ..., Line_n]
  audio_duration: D (秒)

処理:
  total_chars = Σ C_i

  for each line i:
    proportion_i = C_i / total_chars
    raw_duration_i = proportion_i * D

    # 制約適用
    duration_i = clamp(raw_duration_i - gap, min_seconds, max_seconds)

    start_i = Σ(duration_j + gap) for j < i
    end_i = start_i + duration_i

  # 最後の行を調整
  end_n = D
```

#### ステップ 7: 時刻調整（オプション）

```python
def apply_adjustments(
    subtitles: list[srt.Subtitle],
    adjustment_config: TimingAdjustmentConfig
) -> list[srt.Subtitle]:
    """時刻の微調整を適用"""

    if not adjustment_config.enable:
        return subtitles

    offset = adjustment_config.offset
    stretch = adjustment_config.stretch

    for subtitle in subtitles:
        # 時間軸の伸縮（timedelta で計算）
        start_sec = subtitle.start.total_seconds()
        end_sec = subtitle.end.total_seconds()

        new_start_sec = start_sec * stretch + offset
        new_end_sec = end_sec * stretch + offset

        subtitle.start = timedelta(seconds=new_start_sec)
        subtitle.end = timedelta(seconds=new_end_sec)

    logger.debug(
        f"Applied adjustments: offset={offset}s, stretch={stretch}x"
    )
    return subtitles
```

#### ステップ 8: SRT ファイルの上書き（srt ライブラリ使用）

```python
def write_resolved_srt(subtitles: list[srt.Subtitle], output_path: Path):
    """確定した時刻で SRT を書き込み"""

    # srt.compose() で SRT 形式の文字列を生成
    srt_content = srt.compose(subtitles)

    # ファイルに書き込み
    with open(output_path, 'w', encoding='utf-8') as f:
        f.write(srt_content)

    logger.info(f"Wrote resolved SRT: {output_path}")
```

---

## 5. build-slide - スライド動画生成処理

### 5.1 処理概要

静止画（PNG）、音声、字幕（SRT）から FFmpeg を使って 1 つのスライド動画を生成します。

### 5.2 詳細処理フロー

#### ステップ 1: 入力ファイルの検証

```python
def validate_slide_inputs(
    image_path: Path,
    audio_path: Path,
    srt_path: Path
):
    """入力ファイルの存在確認"""

    if not image_path.exists():
        raise FileNotFoundError(f"Image not found: {image_path}")

    if not audio_path.exists():
        raise FileNotFoundError(f"Audio not found: {audio_path}")

    if not srt_path.exists():
        raise FileNotFoundError(f"SRT not found: {srt_path}")

    # ファイル形式確認
    if image_path.suffix.lower() not in ['.png', '.jpg', '.jpeg']:
        raise ValueError(f"Invalid image format: {image_path.suffix}")

    if audio_path.suffix.lower() not in ['.mp3', '.wav', '.m4a']:
        raise ValueError(f"Invalid audio format: {audio_path.suffix}")
```

#### ステップ 2: FFmpeg コマンドの構築（ソフト字幕）

```python
def build_ffmpeg_command_soft_subtitle(
    image_path: Path,
    audio_path: Path,
    srt_path: Path,
    output_path: Path,
    config: VideoConfig,
    subtitle_config: SubtitleConfig
) -> list[str]:
    """ソフト字幕モードの ffmpeg コマンドを構築"""

    cmd = [
        'ffmpeg',
        '-y',  # 上書き

        # 入力: 静止画（ループ）
        '-loop', '1',
        '-i', str(image_path),

        # 入力: 音声
        '-i', str(audio_path),

        # 入力: 字幕
        '-i', str(srt_path),

        # ストリームマッピング
        '-map', '0:v',  # 動画: 入力0（画像）
        '-map', '1:a',  # 音声: 入力1（音声）
        '-map', '2:s',  # 字幕: 入力2（SRT）

        # 動画コーデック
        '-c:v', config.video_codec,
        '-preset', config.preset,
        '-crf', str(config.crf),
        '-pix_fmt', config.pixel_format,

        # 音声コーデック
        '-c:a', config.audio_codec,
        '-b:a', config.audio_bitrate,
        '-ar', str(config.audio_sample_rate),
        '-ac', str(config.audio_channels),

        # 字幕コーデック
        '-c:s', subtitle_config.soft.codec,  # mov_text
        '-metadata:s:s:0', f'language={subtitle_config.soft.language}',
        '-metadata:s:s:0', f'title={subtitle_config.soft.title}',
    ]

    # 字幕をデフォルトに設定
    if subtitle_config.soft.default:
        cmd.extend(['-disposition:s:0', 'default'])

    # 解像度指定（オプション）
    if config.resolution:
        cmd.extend(['-s', config.resolution])

    # H.264 プロファイル
    if config.video_codec == 'libx264':
        cmd.extend([
            '-profile:v', config.profile,
            '-level', config.level,
            '-g', str(config.gop_size),
            '-bf', str(config.bf),
        ])

    # MP4 最適化フラグ
    if config.movflags:
        cmd.extend(['-movflags', config.movflags])

    # スレッド数
    if config.threads:
        cmd.extend(['-threads', str(config.threads)])

    # 長さ: 音声の長さに合わせる
    cmd.extend(['-shortest'])

    # 出力
    cmd.append(str(output_path))

    return cmd
```

**生成されるコマンド例:**
```bash
ffmpeg -y \
  -loop 1 -i slide_001.png \
  -i slide_001.mp3 \
  -i slide_001.srt \
  -map 0:v -map 1:a -map 2:s \
  -c:v libx264 -preset medium -crf 23 -pix_fmt yuv420p \
  -c:a aac -b:a 192k -ar 44100 -ac 2 \
  -c:s mov_text \
  -metadata:s:s:0 language=jpn \
  -metadata:s:s:0 title=Japanese \
  -disposition:s:0 default \
  -movflags +faststart \
  -shortest \
  slide_001.mp4
```

#### ステップ 3: FFmpeg コマンドの構築（焼き込み字幕）

```python
def build_ffmpeg_command_burn_subtitle(
    image_path: Path,
    audio_path: Path,
    srt_path: Path,
    output_path: Path,
    config: VideoConfig,
    burn_config: BurnSubtitleConfig
) -> list[str]:
    """焼き込み字幕モードの ffmpeg コマンドを構築"""

    # SRT パスをエスケープ（Windows 対応）
    srt_escaped = str(srt_path).replace('\\', '\\\\').replace(':', '\\:')

    # フォントディレクトリを抽出
    font_dir = Path(burn_config.font).parent

    # subtitles フィルタで字幕を焼き込み
    # ASS スタイルで詳細設定
    force_style = (
        f"FontName={burn_config.fontname},"
        f"FontSize={burn_config.font_size},"
        f"PrimaryColour={burn_config.font_color},"
        f"OutlineColour={burn_config.outline_color},"
        f"BackColour={burn_config.back_color},"
        f"Bold={1 if burn_config.bold else 0},"
        f"Italic={1 if burn_config.italic else 0},"
        f"Outline={burn_config.outline},"
        f"Shadow={burn_config.shadow},"
        f"Alignment={burn_config.alignment},"
        f"MarginV={burn_config.margin_v},"
        f"MarginL={burn_config.margin_l},"
        f"MarginR={burn_config.margin_r}"
    )

    vf = f"subtitles={srt_escaped}:fontsdir={font_dir}:force_style='{force_style}'"

    cmd = [
        'ffmpeg',
        '-y',

        # 入力: 静止画（ループ）
        '-loop', '1',
        '-i', str(image_path),

        # 入力: 音声
        '-i', str(audio_path),

        # ビデオフィルタ（字幕焼き込み）
        '-vf', vf,

        # 動画コーデック
        '-c:v', config.video_codec,
        '-preset', config.preset,
        '-crf', str(config.crf),
        '-pix_fmt', config.pixel_format,

        # 音声コーデック
        '-c:a', config.audio_codec,
        '-b:a', config.audio_bitrate,

        # 長さ
        '-shortest',

        # 出力
        str(output_path)
    ]

    return cmd
```

**生成されるコマンド例:**
```bash
ffmpeg -y \
  -loop 1 -i slide_001.png \
  -i slide_001.mp3 \
  -vf "subtitles=slide_001.srt:fontsdir=/usr/share/fonts:force_style='FontName=Noto Sans CJK JP,FontSize=24,...'" \
  -c:v libx264 -preset medium -crf 23 -pix_fmt yuv420p \
  -c:a aac -b:a 192k \
  -shortest \
  slide_001.mp4
```

#### ステップ 4: FFmpeg 実行

```python
def execute_ffmpeg(cmd: list[str], timeout: int) -> None:
    """ffmpeg コマンドを実行"""

    logger.debug(f"Executing: {' '.join(cmd)}")

    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout
        )

        if result.returncode != 0:
            logger.error(f"ffmpeg stderr:\n{result.stderr}")
            raise FFmpegError(
                f"ffmpeg failed with return code {result.returncode}: "
                f"{result.stderr}"
            )

        # 警告をログ出力
        if 'warning' in result.stderr.lower():
            logger.warning(f"ffmpeg warnings:\n{result.stderr}")

    except subprocess.TimeoutExpired:
        raise TimeoutError(
            f"ffmpeg timed out after {timeout} seconds. "
            f"Increase 'video.timeout' in config."
        )
```

#### ステップ 5: 出力ファイルの検証（ffmpeg-python 使用）

```python
import ffmpeg

def verify_output_video(output_path: Path):
    """出力動画ファイルの妥当性を検証"""

    if not output_path.exists():
        raise FileNotFoundError(f"Output video not created: {output_path}")

    # ファイルサイズ確認
    size_bytes = output_path.stat().st_size
    if size_bytes < 1024:  # 1KB 未満
        raise ValueError(
            f"Output video too small ({size_bytes} bytes). "
            f"Encoding may have failed."
        )

    # ffmpeg-python で動画情報を取得
    try:
        probe = ffmpeg.probe(str(output_path))

        # 動画ストリームの存在確認
        video_streams = [s for s in probe['streams'] if s['codec_type'] == 'video']
        audio_streams = [s for s in probe['streams'] if s['codec_type'] == 'audio']

        if not video_streams:
            raise ValueError("Output video has no video stream")

        if not audio_streams:
            raise ValueError("Output video has no audio stream")

        duration = float(probe['format']['duration'])
        logger.info(
            f"Output video: {output_path.name}, "
            f"{duration:.1f}s, {size_bytes / 1024 / 1024:.1f}MB"
        )

    except ffmpeg.Error as e:
        stderr = e.stderr.decode() if e.stderr else ''
        raise FFprobeError(
            f"Cannot read output video {output_path.name}: {stderr}"
        ) from e
```

**ffmpeg-python の利点:**
- subprocess より簡潔
- JSON パースが不要
- エラーハンドリングが統一的

---

## 6. concat - 動画連結処理

### 6.1 処理概要

複数のスライド動画を FFmpeg の concat demuxer で連結し、1 つの動画ファイルにします。

### 6.2 詳細処理フロー

#### ステップ 1: 動画ファイルの収集

```python
def collect_video_files(
    video_dir: Path,
    pattern: str,
    sort_method: str
) -> list[Path]:
    """動画ファイルを収集してソート"""

    # パターンマッチング
    video_files = list(video_dir.glob(pattern))

    if not video_files:
        raise FileNotFoundError(
            f"No video files found in {video_dir} matching {pattern}"
        )

    # ソート方法を選択
    if sort_method == 'natural':
        # 自然順ソート（slide_1, slide_2, ..., slide_10）
        video_files = natural_sort(video_files)
    elif sort_method == 'alphabetical':
        # アルファベット順
        video_files = sorted(video_files)
    elif sort_method == 'mtime':
        # 更新日時順
        video_files = sorted(video_files, key=lambda p: p.stat().st_mtime)
    else:
        raise ValueError(f"Unknown sort method: {sort_method}")

    logger.info(f"Found {len(video_files)} video files")
    return video_files

def natural_sort(paths: list[Path]) -> list[Path]:
    """自然順ソート"""
    import re

    def natural_key(path: Path) -> list:
        # "slide_001.mp4" → ["slide_", 1, ".mp4"]
        return [
            int(text) if text.isdigit() else text.lower()
            for text in re.split(r'(\d+)', path.name)
        ]

    return sorted(paths, key=natural_key)
```

#### ステップ 2: ファイルリストの生成

```python
def create_concat_filelist(
    video_files: list[Path],
    temp_dir: Path
) -> Path:
    """concat demuxer 用のファイルリストを生成"""

    filelist_path = temp_dir / 'concat_filelist.txt'

    with open(filelist_path, 'w', encoding='utf-8') as f:
        for video_file in video_files:
            # 相対パスまたは絶対パス
            # ffmpeg の concat demuxer では絶対パスが安全
            abs_path = video_file.resolve()

            # ファイルパスをエスケープ（シングルクォートで囲む）
            f.write(f"file '{abs_path}'\n")

    logger.debug(f"Created filelist: {filelist_path}")
    return filelist_path
```

**ファイルリストの例:**
```
file '/path/to/out/video/slide_001.mp4'
file '/path/to/out/video/slide_002.mp4'
file '/path/to/out/video/slide_003.mp4'
```

#### ステップ 3: FFmpeg concat demuxer の実行

```python
def concat_videos_demuxer(
    filelist_path: Path,
    output_path: Path,
    timeout: int = 300
) -> None:
    """concat demuxer で動画を連結（再エンコードなし）"""

    cmd = [
        'ffmpeg',
        '-y',  # 上書き
        '-f', 'concat',      # concat demuxer
        '-safe', '0',        # 安全モード無効（絶対パスを許可）
        '-i', str(filelist_path),
        '-c', 'copy',        # ストリームコピー（再エンコードなし）
        str(output_path)
    ]

    logger.info(f"Concatenating {output_path.name}...")
    logger.debug(f"Command: {' '.join(cmd)}")

    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout
        )

        if result.returncode != 0:
            logger.error(f"ffmpeg stderr:\n{result.stderr}")
            raise FFmpegError(
                f"Concatenation failed: {result.stderr}"
            )

        logger.info(f"Concatenated video created: {output_path}")

    except subprocess.TimeoutExpired:
        raise TimeoutError(
            f"Concatenation timed out after {timeout} seconds"
        )
```

**メリット:**
- `-c copy` により再エンコードなしで高速
- 画質劣化なし
- CPU 負荷が低い

**制約:**
- すべての動画が同じコーデック・解像度・フレームレートである必要がある

#### ステップ 3b: 大量動画のバッチ連結（more-itertools 使用）

```python
from more_itertools import batched
from send2trash import send2trash

def concat_videos_in_batches(
    video_files: list[Path],
    output_path: Path,
    batch_size: int = 50,
    temp_dir: Path = None
) -> None:
    """大量の動画をバッチ単位で連結（メモリ効率化）"""

    # 動画数が少ない場合は通常連結
    if len(video_files) <= batch_size:
        logger.info(f"Concatenating {len(video_files)} videos directly")
        filelist = create_concat_filelist(video_files, temp_dir or Path('.'))
        concat_videos_demuxer(filelist, output_path)
        return

    # 大量の場合はバッチ処理
    logger.info(f"Concatenating {len(video_files)} videos in batches of {batch_size}")

    temp_dir = temp_dir or Path('.') / 'temp'
    temp_dir.mkdir(parents=True, exist_ok=True)

    intermediate_videos = []

    # バッチごとに連結
    for i, batch in enumerate(batched(video_files, batch_size)):
        batch_list = list(batch)
        logger.info(f"Processing batch {i+1}/{(len(video_files) + batch_size - 1) // batch_size}")

        # 中間ファイル
        intermediate_output = temp_dir / f"batch_{i:03d}.mp4"

        # バッチ連結
        filelist = create_concat_filelist(batch_list, temp_dir)
        concat_videos_demuxer(filelist, intermediate_output)

        intermediate_videos.append(intermediate_output)

        # ファイルリスト削除
        filelist.unlink()

    # 最終連結
    logger.info(f"Final concatenation of {len(intermediate_videos)} batches")
    final_filelist = create_concat_filelist(intermediate_videos, temp_dir)
    concat_videos_demuxer(final_filelist, output_path)

    # クリーンアップ（ゴミ箱へ移動）
    logger.info("Cleaning up intermediate files")
    for f in intermediate_videos:
        send2trash(str(f))

    final_filelist.unlink()

    logger.info(f"Batch concatenation complete: {output_path}")
```

**more-itertools の利点:**
- メモリ効率: 大量ファイルを少しずつ処理
- 進捗管理: バッチ単位でログ出力
- エラー回復: バッチ単位でリトライ可能

**使用例:**
```python
# 1000 個の動画を 50 個ずつバッチ連結
video_files = sorted(video_dir.glob('slide_*.mp4'))
concat_videos_in_batches(
    video_files,
    output_path=video_dir / 'final.mp4',
    batch_size=50,
    temp_dir=video_dir / 'temp'
)
```

#### ステップ 4: トランジション付き連結（オプション）

```python
def concat_videos_with_transition(
    video_files: list[Path],
    output_path: Path,
    transition_type: str,
    transition_duration: float,
    config: VideoConfig
) -> None:
    """フィルタで動画を連結（トランジション付き）"""

    # xfade フィルタを使用
    # 複雑な filter_complex を構築

    # 入力ファイル指定
    inputs = []
    for vf in video_files:
        inputs.extend(['-i', str(vf)])

    # xfade フィルタチェーンを構築
    filter_parts = []
    for i in range(len(video_files) - 1):
        if i == 0:
            filter_parts.append(
                f"[0:v][1:v]xfade=transition={transition_type}:"
                f"duration={transition_duration}:offset={get_offset(0)}[v01]"
            )
        else:
            filter_parts.append(
                f"[v{i-1}{i}][{i+1}:v]xfade=transition={transition_type}:"
                f"duration={transition_duration}:offset={get_offset(i)}[v{i}{i+1}]"
            )

    # 音声もミックス
    audio_filter = f"{''.join([f'[{i}:a]' for i in range(len(video_files))])}concat=n={len(video_files)}:v=0:a=1[a]"

    filter_complex = ';'.join(filter_parts) + ';' + audio_filter

    cmd = [
        'ffmpeg',
        '-y',
        *inputs,
        '-filter_complex', filter_complex,
        '-map', f'[v{len(video_files)-2}{len(video_files)-1}]',
        '-map', '[a]',
        '-c:v', config.video_codec,
        '-c:a', config.audio_codec,
        str(output_path)
    ]

    # 実行（再エンコードが必要なため時間がかかる）
    execute_ffmpeg(cmd, timeout=1800)  # 30分
```

---

## 7. pipeline - パイプライン実行処理

### 7.1 処理概要

6 つのステージを順次実行し、PPTX から最終動画まで一括で生成します。

### 7.2 詳細処理フロー

#### ステップ 1: 設定の読み込みとバリデーション

```python
def load_and_validate_config(config_path: Path, cli_overrides: dict) -> Config:
    """設定ファイルを読み込み、CLI 引数でオーバーライド"""

    # 1. YAML ファイル読み込み
    config = Config.from_yaml(config_path)

    # 2. CLI 引数でオーバーライド
    if 'pptx' in cli_overrides:
        config.pptx = Path(cli_overrides['pptx'])
    if 'engine' in cli_overrides:
        config.engine.type = cli_overrides['engine']
    # ... 他のオーバーライド

    # 3. バリデーション
    config.validate()

    # 4. プロファイル適用
    if 'profile' in cli_overrides:
        profile_name = cli_overrides['profile']
        if profile_name in config.profiles:
            config.apply_profile(profile_name)
        else:
            raise ConfigError(f"Unknown profile: {profile_name}")

    return config
```

#### ステップ 2: ディレクトリ構造の作成

```python
def setup_output_directories(base_dir: Path) -> dict[str, Path]:
    """出力ディレクトリ構造を作成"""

    dirs = {
        'slides_png': base_dir / 'slides_png',
        'srt': base_dir / 'srt',
        'audio': base_dir / 'audio',
        'marks': base_dir / 'marks',
        'video': base_dir / 'video',
        'logs': base_dir / 'logs',
        'cache': base_dir / 'cache'
    }

    for name, path in dirs.items():
        path.mkdir(parents=True, exist_ok=True)
        logger.debug(f"Created directory: {path}")

    return dirs
```

#### ステップ 3: ステージの順次実行

```python
def run_pipeline(config: Config, skip_stages: list[str]) -> PipelineResult:
    """パイプライン全体を実行"""

    # ディレクトリ準備
    dirs = setup_output_directories(config.out_dir)

    # 実行するステージのリスト
    stages_to_run = [
        'export-png',
        'extract-srt',
        'synth-audio',
        'resolve-srt',
        'build-slide',
        'concat'
    ]

    # スキップするステージを除外
    stages_to_run = [s for s in stages_to_run if s not in skip_stages]

    results = {}
    errors = {}

    try:
        # Stage 1: export-png
        if 'export-png' in stages_to_run:
            logger.info("=" * 60)
            logger.info("Stage 1/6: export-png")
            logger.info("=" * 60)

            stage = ExportPngStage(config)
            result = stage.run(
                pptx=config.pptx,
                out_dir=dirs['slides_png'],
                dpi=config.export.dpi,
                overwrite=config.export.overwrite
            )
            results['export-png'] = result

        # Stage 2: extract-srt
        if 'extract-srt' in stages_to_run:
            logger.info("=" * 60)
            logger.info("Stage 2/6: extract-srt")
            logger.info("=" * 60)

            stage = ExtractSrtStage(config)
            result = stage.run(
                pptx=config.pptx,
                out_dir=dirs['srt'],
                timing=config.timing.mode
            )
            results['extract-srt'] = result

        # Stage 3: synth-audio
        if 'synth-audio' in stages_to_run:
            logger.info("=" * 60)
            logger.info("Stage 3/6: synth-audio")
            logger.info("=" * 60)

            stage = SynthAudioStage(config)
            result = stage.run(
                pptx=config.pptx,
                out_dir=dirs['audio'],
                engine=config.engine.type,
                marks_out=dirs['marks'],
                parallel=config.engine.common.parallel
            )
            results['synth-audio'] = result

        # Stage 4: resolve-srt
        if 'resolve-srt' in stages_to_run:
            logger.info("=" * 60)
            logger.info("Stage 4/6: resolve-srt")
            logger.info("=" * 60)

            stage = ResolveSrtStage(config)
            result = stage.run(
                srt_dir=dirs['srt'],
                audio_dir=dirs['audio'],
                marks_dir=dirs['marks'],
                engine=config.engine.type
            )
            results['resolve-srt'] = result

        # Stage 5: build-slide（並列処理可能）
        if 'build-slide' in stages_to_run:
            logger.info("=" * 60)
            logger.info("Stage 5/6: build-slide")
            logger.info("=" * 60)

            result = run_build_slide_for_all(
                png_dir=dirs['slides_png'],
                audio_dir=dirs['audio'],
                srt_dir=dirs['srt'],
                video_dir=dirs['video'],
                config=config
            )
            results['build-slide'] = result

        # Stage 6: concat
        if 'concat' in stages_to_run:
            logger.info("=" * 60)
            logger.info("Stage 6/6: concat")
            logger.info("=" * 60)

            stage = ConcatStage(config)
            result = stage.run(
                video_dir=dirs['video'],
                out=dirs['video'] / 'final.mp4'
            )
            results['concat'] = result

        # 成功
        logger.info("=" * 60)
        logger.info("Pipeline completed successfully!")
        logger.info(f"Final video: {dirs['video'] / 'final.mp4'}")
        logger.info("=" * 60)

        return PipelineResult(
            success=True,
            results=results,
            errors=errors,
            final_video=dirs['video'] / 'final.mp4'
        )

    except Exception as e:
        logger.error(f"Pipeline failed: {e}", exc_info=True)

        if config.advanced.stop_on_error:
            raise

        errors['pipeline'] = e
        return PipelineResult(
            success=False,
            results=results,
            errors=errors,
            final_video=None
        )
```

#### ステップ 4: build-slide の一括実行

```python
def run_build_slide_for_all(
    png_dir: Path,
    audio_dir: Path,
    srt_dir: Path,
    video_dir: Path,
    config: Config
) -> dict:
    """全スライドの build-slide を実行"""

    # 1. ファイルペアを検出
    file_pairs = find_slide_file_pairs(png_dir, audio_dir, srt_dir)

    if not file_pairs:
        raise FileMappingError("No matching slide files found")

    # 2. 並列実行設定
    parallel = config.pipeline.stage_overrides.get('build-slide', {}).get('parallel', 2)
    executor = ThreadPoolExecutor(max_workers=parallel)

    # 3. 各スライドを処理
    futures = {}
    for pair in file_pairs:
        output_path = video_dir / f"slide_{pair.slide_num:03d}.mp4"

        future = executor.submit(
            build_single_slide,
            pair.png_path,
            pair.audio_path,
            pair.srt_path,
            output_path,
            config
        )
        futures[future] = pair.slide_num

    # 4. 完了を待機（tqdm で進捗表示）
    errors = {}

    for future in tqdm(
        as_completed(futures),
        total=len(futures),
        desc="Building slide videos",
        unit="slide"
    ):
        slide_num = futures[future]
        try:
            future.result()
        except Exception as e:
            errors[slide_num] = e
            logger.error(f"Slide {slide_num} failed: {e}")

    # 5. エラーチェック
    if errors:
        if len(errors) > config.advanced.max_errors:
            raise PipelineError(
                f"Too many errors: {len(errors)} slides failed"
            )

    return {
        'total': total,
        'completed': completed,
        'errors': len(errors)
    }

def find_slide_file_pairs(
    png_dir: Path,
    audio_dir: Path,
    srt_dir: Path
) -> list[FilePair]:
    """スライドファイルのペアを検出"""

    # PNG ファイルを基準に
    png_files = sorted(png_dir.glob('slide_*.png'))

    pairs = []
    for png_file in png_files:
        # ファイル名から番号抽出
        match = re.search(r'slide_(\d+)\.png', png_file.name)
        if not match:
            continue

        slide_num = int(match.group(1))

        # 対応する音声ファイル
        audio_file = audio_dir / f"slide_{slide_num:03d}.mp3"
        if not audio_file.exists():
            audio_file = audio_dir / f"slide_{slide_num:03d}.wav"

        if not audio_file.exists():
            logger.warning(f"Slide {slide_num}: Audio file not found")
            continue

        # 対応する SRT ファイル
        srt_file = srt_dir / f"slide_{slide_num:03d}.srt"
        if not srt_file.exists():
            logger.warning(f"Slide {slide_num}: SRT file not found")
            continue

        pairs.append(FilePair(
            slide_num=slide_num,
            png_path=png_file,
            audio_path=audio_file,
            srt_path=srt_file
        ))

    return pairs
```

---

**ドキュメントバージョン:** 1.0
**最終更新日:** 2025-10-16
**関連ドキュメント:** [stages-spec.md](stages-spec.md), [architecture.md](architecture.md)
