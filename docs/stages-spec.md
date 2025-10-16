# pptxflow ステージ仕様書

各サブコマンド（ステージ）の入出力・パラメータ・動作を詳細に記載します。

---

## 目次

1. [export-png](#1-export-png) - PPTX → PNG 変換
2. [extract-srt](#2-extract-srt) - ノート → SRT 抽出
3. [synth-audio](#3-synth-audio) - TTS 音声生成
4. [resolve-srt](#4-resolve-srt) - SRT 時刻確定
5. [build-slide](#5-build-slide) - スライド動画生成
6. [concat](#6-concat) - 動画連結
7. [pipeline](#7-pipeline) - 一括実行

---

## 1. export-png

### 1.1 概要

PowerPoint ファイル（.pptx）を PNG 画像に変換します。LibreOffice の headless モードを使用します。

### 1.2 入力

#### ファイル入力

| ファイル | パス | 必須 | 説明 |
|---------|------|------|------|
| PPTX ファイル | `--pptx` で指定 | ✅ | PowerPoint プレゼンテーション |

#### CLI パラメータ

| パラメータ | 型 | デフォルト | 必須 | 説明 |
|-----------|----|-----------|----|------|
| `--pptx` | Path | - | ✅ | 入力 PPTX ファイルパス |
| `--out-dir` | Path | - | ✅ | 出力ディレクトリ |
| `--dpi` | int | `192` | ❌ | 解像度（96/144/192/288 推奨） |
| `--overwrite` | flag | `false` | ❌ | 既存ファイル上書き |
| `--slide-range` | str | `"1-"` | ❌ | 対象スライド範囲（例: "1-10", "5,7,9"） |

#### 設定ファイル（config.yaml）

```yaml
export:
  dpi: 192
  format: "png"
  quality: 95                    # jpg の場合のみ
  background: "white"            # transparent|white|black
  overwrite: false
  soffice_path: "soffice"
  soffice_timeout: 60
  temp_dir: null
```

### 1.3 出力

#### ファイル出力

| ファイル | パス | 形式 | 説明 |
|---------|------|------|------|
| PNG 画像 | `{out_dir}/slide_{num:03d}.png` | PNG | スライド画像（連番） |
| メタデータ | `{out_dir}/../logs/export_png.json` | JSON | 実行ログ（スライド数、解像度） |

**出力例:**
```
out/slides_png/
├── slide_001.png
├── slide_002.png
├── slide_003.png
...
```

#### 標準出力

```
[INFO] Exporting slide 1/10
[INFO] Exporting slide 2/10
...
[INFO] Export complete: 10 slides
```

### 1.4 動作フロー

```
1. PPTX ファイルの存在確認
2. 出力ディレクトリ作成
3. LibreOffice で PPTX → PNG 一括変換（一時ディレクトリ）
4. 出力ファイルを連番にリネーム（slide_001.png, slide_002.png, ...）
5. slide-range 指定がある場合はフィルタリング
6. メタデータ保存
```

### 1.5 エラーケース

| エラー | 原因 | 解決策 |
|-------|------|--------|
| `FileNotFoundError: slides.pptx` | PPTX ファイルが存在しない | パスを確認 |
| `ExternalToolError: soffice not found` | LibreOffice 未インストール | `sudo apt-get install libreoffice` |
| `PermissionError` | 出力ディレクトリへの書き込み権限なし | `chmod` で権限付与 |
| `TimeoutError` | LibreOffice がタイムアウト | `export.soffice_timeout` を増やす |

### 1.6 実行例

```bash
# 基本
pptxflow export-png \
    --pptx slides.pptx \
    --out-dir out/slides_png

# 高解像度・スライド範囲指定
pptxflow export-png \
    --pptx presentation.pptx \
    --out-dir output/images \
    --dpi 288 \
    --slide-range "1-5,10"

# 上書きモード
pptxflow export-png \
    --pptx slides.pptx \
    --out-dir out/slides_png \
    --overwrite
```

---

## 2. extract-srt

### 2.1 概要

PPTX の Speaker Notes から行単位の SRT（字幕）ファイルを抽出します。
Python の `srt` ライブラリを使用して SRT ファイルを生成します。

### 2.2 入力

#### ファイル入力

| ファイル | パス | 必須 | 説明 |
|---------|------|------|------|
| PPTX ファイル | `--pptx` で指定 | ✅ | Speaker Notes を含む PPTX |

#### CLI パラメータ

| パラメータ | 型 | デフォルト | 必須 | 説明 |
|-----------|----|-----------|----|------|
| `--pptx` | Path | - | ✅ | 入力 PPTX ファイルパス |
| `--out-dir` | Path | - | ✅ | 出力ディレクトリ |
| `--slide-range` | str | `"1-"` | ❌ | 対象スライド範囲 |
| `--timing` | str | `"placeholder"` | ❌ | タイミングモード（placeholder/estimated） |
| `--cps` | float | `6.5` | ❌ | 文字/秒（estimated モード用） |
| `--min-seconds` | float | `1.2` | ❌ | 最小表示時間（秒） |

#### 設定ファイル（config.yaml）

```yaml
srt:
  encoding: "utf-8"
  timing_placeholder: "00:00:00,000"
  line_separator: "\n"
  ignore_empty_lines: true
  ignore_whitespace_only: true
  trim_lines: true
  max_line_length: 42
  max_lines_per_subtitle: 2
  escape_html: true
  escape_ssml: true
  normalize_newlines: true
  remove_control_chars: true

timing:
  mode: "auto"
  min_seconds: 1.2
  gap_seconds: 0.1
  cps: 6.5
```

### 2.3 出力

#### ファイル出力

| ファイル | パス | 形式 | 説明 |
|---------|------|------|------|
| SRT 字幕 | `{out_dir}/slide_{num:03d}.srt` | SRT | スライドごとの字幕ファイル |

**出力例（slide_001.srt）:**

**placeholder モード:**
```srt
1
00:00:00,000 --> 00:00:01,000
今日のプレゼンテーションでは

2
00:00:01,000 --> 00:00:02,000
新製品の概要をご紹介します

3
00:00:02,000 --> 00:00:03,000
まず機能面から説明いたします
```

**estimated モード:**
```srt
1
00:00:00,000 --> 00:00:02,500
今日のプレゼンテーションでは

2
00:00:02,600 --> 00:00:05,100
新製品の概要をご紹介します

3
00:00:05,200 --> 00:00:07,800
まず機能面から説明いたします
```

### 2.4 動作フロー

```
1. PPTX ファイルを python-pptx で読み込み
2. 各スライドの Speaker Notes を取得
3. ノートを改行で分割して行リスト作成
4. 空行・空白のみ行をフィルタリング
5. 特殊文字エスケープ（HTML/SSML）
6. srt.Subtitle オブジェクト生成（index, start, end, content）
7. タイミングモードに応じて時刻設定:
   - placeholder: ダミー時刻（timedelta(seconds=0) → timedelta(seconds=1)）
   - estimated: 文字数按分で暫定時刻付与（timedelta 使用）
8. srt.compose() で SRT フォーマットに変換して保存
```

### 2.5 エラーケース

| エラー | 原因 | 解決策 |
|-------|------|--------|
| `FileNotFoundError: slides.pptx` | PPTX ファイルが存在しない | パスを確認 |
| `NoNotesFoundError` | Speaker Notes が空 | PPTX にノートを追加 |
| `UnicodeDecodeError` | ノートに非対応文字 | `srt.encoding` を調整 |

### 2.6 実行例

```bash
# 基本（placeholder モード）
pptxflow extract-srt \
    --pptx slides.pptx \
    --out-dir out/srt

# estimated モード（暫定時刻付き）
pptxflow extract-srt \
    --pptx slides.pptx \
    --out-dir out/srt \
    --timing estimated \
    --cps 6.5

# スライド範囲指定
pptxflow extract-srt \
    --pptx slides.pptx \
    --out-dir out/srt \
    --slide-range "1-10"
```

---

## 3. synth-audio

### 3.1 概要

Speaker Notes のテキストから TTS エンジンを使って音声ファイルを生成します。
スライド単位で 1 つの音声ファイルを生成し、エンジンがサポートする場合は行境界のタイムスタンプも取得します。

### 3.2 入力

#### ファイル入力

| ファイル | パス | 必須 | 説明 |
|---------|------|------|------|
| PPTX ファイル | `--pptx` で指定 | ✅ | Speaker Notes を含む PPTX |

#### CLI パラメータ

| パラメータ | 型 | デフォルト | 必須 | 説明 |
|-----------|----|-----------|----|------|
| `--pptx` | Path | - | ✅ | 入力 PPTX ファイルパス |
| `--out-dir` | Path | - | ✅ | 音声出力ディレクトリ |
| `--engine` | str | - | ✅ | TTS エンジン（google/polly/voicevox） |
| `--voice` | str | エンジン依存 | ❌ | 音声名 |
| `--speed` | float | `1.0` | ❌ | 話速 |
| `--format` | str | `"mp3"` | ❌ | 音声形式（mp3/wav） |
| `--marks-out` | Path | `null` | ❌ | タイムスタンプ出力ディレクトリ |
| `--parallel` | int | `4` | ❌ | 並列処理数 |
| `--retry` | int | `3` | ❌ | リトライ回数 |
| `--slide-range` | str | `"1-"` | ❌ | 対象スライド範囲 |

#### 設定ファイル（config.yaml）

```yaml
engine:
  type: "google"  # google|polly|voicevox

  # Google Cloud TTS
  google:
    voice: "ja-JP-Standard-A"
    language_code: "ja-JP"
    speaking_rate: 1.0
    pitch: 0.0
    volume_gain_db: 0.0
    audio_encoding: "MP3"
    sample_rate_hertz: null
    effects_profile_id: []

  # Amazon Polly
  polly:
    voice_id: "Mizuki"
    engine: "neural"
    language_code: "ja-JP"
    speaking_rate: "100%"
    pitch: "0%"
    volume: "0dB"
    output_format: "mp3"
    sample_rate: "24000"
    text_type: "text"
    lexicon_names: []
    speech_mark_types: ["sentence"]

  # VOICEVOX
  voicevox:
    base_url: "http://127.0.0.1:50021"
    speaker_id: 2
    speed_scale: 1.0
    pitch_scale: 0.0
    intonation_scale: 1.0
    volume_scale: 1.0
    pre_phoneme_length: 0.1
    post_phoneme_length: 0.1
    output_sampling_rate: 24000
    output_format: "mp3"
    timeout: 300

  # 共通設定
  common:
    format: "mp3"
    parallel: 4
    retry: 3
    retry_delay: 1.0
    retry_backoff: 2.0
    rate_limit: 10
    cache_audio: false
    cache_dir: "out/cache"
```

### 3.3 出力

#### ファイル出力

| ファイル | パス | 形式 | 説明 |
|---------|------|------|------|
| 音声ファイル | `{out_dir}/slide_{num:03d}.{format}` | MP3/WAV | スライドごとの音声 |
| タイムスタンプ | `{marks_out}/slide_{num:03d}.timepoints.json` | JSON | 行境界時刻（Google/Polly のみ） |

**出力例:**
```
out/audio/
├── slide_001.mp3
├── slide_002.mp3
├── slide_003.mp3
...

out/marks/
├── slide_001.timepoints.json
├── slide_002.timepoints.json
...
```

**タイムスタンプ例（slide_001.timepoints.json）:**

**Google TTS:**
```json
{
  "engine": "google",
  "duration_sec": 15.3,
  "timepoints": [
    {"mark": "LINE_000", "time_sec": 0.0},
    {"mark": "LINE_001", "time_sec": 3.5},
    {"mark": "LINE_002", "time_sec": 8.2},
    {"mark": "LINE_003", "time_sec": 12.1}
  ]
}
```

**Amazon Polly:**
```json
{
  "engine": "polly",
  "duration_sec": 14.8,
  "speech_marks": [
    {"type": "sentence", "start": 0, "end": 42, "time": 0, "value": "今日のプレゼンテーションでは"},
    {"type": "sentence", "start": 42, "end": 78, "time": 3200, "value": "新製品の概要をご紹介します"}
  ]
}
```

**VOICEVOX:**
```json
{
  "engine": "voicevox",
  "duration_sec": 16.1,
  "timepoints": null
}
```

### 3.4 動作フロー

```
1. PPTX から Speaker Notes 取得
2. 並列処理（ThreadPoolExecutor）で各スライド処理:
   a. ノートテキストを結合（行間に改行）
   b. エンジンに応じて前処理:
      - Google: SSML <mark> タグ挿入
      - Polly: SSML or plain text
      - VOICEVOX: そのまま
   c. TTS API 呼び出し（リトライ付き）
   d. 音声ファイル保存
   e. タイムスタンプ抽出・保存（対応エンジンのみ）
3. エラーサマリー表示
```

### 3.5 エラーケース

| エラー | 原因 | 解決策 |
|-------|------|--------|
| `GoogleAuthError` | Google 認証情報未設定 | `GOOGLE_APPLICATION_CREDENTIALS` 設定 |
| `PollyThrottlingException` | Polly レート制限 | `engine.common.rate_limit` 調整 |
| `VoicevoxConnectionError` | VOICEVOX 未起動 | `docker run voicevox/voicevox_engine` |
| `TTSEngineError: Timeout` | API タイムアウト | `engine.{engine}.timeout` を増やす |
| `RateLimitError` | API 制限超過 | `parallel` を減らす or 待機 |

### 3.6 実行例

```bash
# Google TTS
pptxflow synth-audio \
    --pptx slides.pptx \
    --out-dir out/audio \
    --engine google \
    --voice ja-JP-Neural2-B \
    --marks-out out/marks

# Amazon Polly
pptxflow synth-audio \
    --pptx slides.pptx \
    --out-dir out/audio \
    --engine polly \
    --voice Mizuki \
    --marks-out out/marks \
    --parallel 2

# VOICEVOX（ローカル）
pptxflow synth-audio \
    --pptx slides.pptx \
    --out-dir out/audio \
    --engine voicevox \
    --parallel 8

# 並列数・リトライ調整
pptxflow synth-audio \
    --pptx slides.pptx \
    --out-dir out/audio \
    --engine google \
    --parallel 8 \
    --retry 5
```

---

## 4. resolve-srt

### 4.1 概要

仮時刻が設定された SRT ファイルに、音声ファイルの長さとタイムスタンプ情報をもとに正確な時刻を設定します。
Python の `srt` ライブラリを使用して SRT ファイルを解析・変更します。

### 4.2 入力

#### ファイル入力

| ファイル | パス | 必須 | 説明 |
|---------|------|------|------|
| SRT 字幕 | `{srt_dir}/slide_*.srt` | ✅ | 仮時刻の SRT ファイル |
| 音声ファイル | `{audio_dir}/slide_*.{format}` | ✅ | TTS で生成した音声（MP3/WAV） |
| タイムスタンプ | `{marks_dir}/slide_*.timepoints.json` | ❌ | エンジンのタイムスタンプ（あれば） |

#### CLI パラメータ

| パラメータ | 型 | デフォルト | 必須 | 説明 |
|-----------|----|-----------|----|------|
| `--srt-dir` | Path | - | ✅ | SRT ファイルディレクトリ |
| `--audio-dir` | Path | - | ✅ | 音声ファイルディレクトリ |
| `--out-dir` | Path | `{srt_dir}` | ❌ | 出力先（デフォルトは上書き） |
| `--engine` | str | - | ✅ | TTS エンジン（google/polly/voicevox） |
| `--marks-dir` | Path | `null` | ❌ | タイムスタンプディレクトリ |
| `--min-seconds` | float | `1.2` | ❌ | 最小行表示時間 |
| `--gap-seconds` | float | `0.1` | ❌ | 行間ギャップ |

#### 設定ファイル（config.yaml）

```yaml
timing:
  mode: "auto"          # auto|marks|proportional
  min_seconds: 1.2
  max_seconds: 10.0
  gap_seconds: 0.1
  cps: 6.5
  padding_start: 0.0
  padding_end: 0.5

  adjustment:
    enable: true
    offset: 0.0
    stretch: 1.0
```

### 4.3 出力

#### ファイル出力

| ファイル | パス | 形式 | 説明 |
|---------|------|------|------|
| SRT 字幕（確定） | `{out_dir}/slide_{num:03d}.srt` | SRT | 正確な時刻が設定された字幕 |

**出力例（slide_001.srt）:**

**Google/Polly（marks ベース）:**
```srt
1
00:00:00,000 --> 00:00:03,400
今日のプレゼンテーションでは

2
00:00:03,500 --> 00:00:08,100
新製品の概要をご紹介します

3
00:00:08,200 --> 00:00:15,300
まず機能面から説明いたします
```

**VOICEVOX（文字数按分）:**
```srt
1
00:00:00,000 --> 00:00:03,200
今日のプレゼンテーションでは

2
00:00:03,300 --> 00:00:06,800
新製品の概要をご紹介します

3
00:00:06,900 --> 00:00:16,100
まず機能面から説明いたします
```

### 4.4 動作フロー

```
1. srt.parse() で SRT ファイルを解析して srt.Subtitle リスト取得
2. 対応する音声ファイルを読み込み、ffprobe で音声長を取得
3. タイミング解決戦略を選択:
   a. marks ベース（Google/Polly + marks あり）
      - timepoints から各行の開始時刻取得
      - subtitle.start = timedelta(seconds=tp['time_sec'])
      - 終了時刻は「次行開始 - gap」または「音声全長」
      - subtitle.end = timedelta(seconds=end_sec)
   b. 文字数按分（VOICEVOX or marks なし）
      - 各行の文字数から時間配分計算
      - subtitle.start, subtitle.end に timedelta で時刻設定
      - min_seconds/max_seconds で調整
4. 時刻調整（adjustment.offset/stretch）
   - timedelta.total_seconds() で秒数変換、計算後 timedelta() で再設定
5. srt.compose() で SRT フォーマットに変換して上書き保存
```

### 4.5 エラーケース

| エラー | 原因 | 解決策 |
|-------|------|--------|
| `FileNotFoundError: audio/slide_001.mp3` | 音声ファイル未生成 | `synth-audio` を先に実行 |
| `FileNotFoundError: audio/slide_002.*` | スライド番号に欠損 | 全スライドの音声を生成 |
| `ValueError: No marks found` | marks モード指定だが JSON なし | mode を `auto` or `proportional` に |
| `FFprobeError` | ffprobe 実行失敗 | ffmpeg インストール確認 |
| `FormatMismatchError` | mp3 と wav が混在 | `engine.common.format` で形式を統一 |

### 4.6 実行例

```bash
# 基本（自動判定）
pptxflow resolve-srt \
    --srt-dir out/srt \
    --audio-dir out/audio \
    --engine google \
    --marks-dir out/marks

# 強制的に文字数按分
pptxflow resolve-srt \
    --srt-dir out/srt \
    --audio-dir out/audio \
    --engine voicevox \
    --min-seconds 1.5 \
    --gap-seconds 0.2

# 出力先を別ディレクトリに
pptxflow resolve-srt \
    --srt-dir out/srt \
    --audio-dir out/audio \
    --out-dir out/srt_resolved \
    --engine google \
    --marks-dir out/marks
```

---

## 5. build-slide

### 5.1 概要

静止画（PNG）、音声（MP3）、字幕（SRT）から 1 つのスライド動画を生成します。
FFmpeg を使用し、字幕はソフト埋め込みまたは焼き込みを選択できます。

### 5.2 入力

#### ファイル入力

| ファイル | パス | 必須 | 説明 |
|---------|------|------|------|
| PNG 画像 | `--image` で指定 | ✅ | スライドの静止画 |
| 音声ファイル | `--audio` で指定 | ✅ | TTS で生成した音声（MP3/WAV 対応） |
| SRT 字幕 | `--srt` で指定 | ✅ | 時刻確定済み字幕 |

#### CLI パラメータ

| パラメータ | 型 | デフォルト | 必須 | 説明 |
|-----------|----|-----------|----|------|
| `--image` | Path | - | ✅ | 入力 PNG ファイル |
| `--audio` | Path | - | ✅ | 入力音声ファイル |
| `--srt` | Path | - | ✅ | 入力 SRT ファイル |
| `--out` | Path | - | ✅ | 出力動画ファイル |
| `--sub` | str | `"soft"` | ❌ | 字幕モード（soft/burn） |
| `--font` | Path | `null` | ❌* | フォントパス（burn 時必須） |

#### 設定ファイル（config.yaml）

```yaml
subtitle:
  mode: "soft"  # soft|burn|both

  soft:
    codec: "mov_text"
    language: "jpn"
    title: "Japanese"
    default: true

  burn:
    font: "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
    font_size: 24
    font_color: "&HFFFFFF"
    outline_color: "&H000000"
    back_color: "&H80000000"
    bold: false
    italic: false
    outline: 2
    shadow: 1
    alignment: 2
    margin_v: 30
    margin_l: 50
    margin_r: 50

video:
  fps: 30
  resolution: null
  pixel_format: "yuv420p"
  video_codec: "libx264"
  video_bitrate: "2M"
  preset: "medium"
  crf: 23
  tune: null
  profile: "high"
  level: "4.0"
  audio_codec: "aac"
  audio_bitrate: "192k"
  audio_sample_rate: 44100
  audio_channels: 2
  gop_size: 30
  bf: 2
  max_muxing_queue_size: 1024
  movflags: "+faststart"
  threads: 0
  timeout: 600
```

### 5.3 出力

#### ファイル出力

| ファイル | パス | 形式 | 説明 |
|---------|------|------|------|
| 動画ファイル | `--out` で指定 | MP4 | 字幕付きスライド動画 |

**出力仕様:**
- 解像度: PNG と同じ（または `video.resolution` で指定）
- 長さ: 音声ファイルの長さ
- 字幕: ソフト埋め込み（mov_text）or 焼き込み

### 5.4 動作フロー

**ソフト字幕モード:**
```
1. ffmpeg コマンド構築:
   ffmpeg -loop 1 -i slide_001.png \
          -i slide_001.mp3 \
          -i slide_001.srt \
          -map 0:v -map 1:a -map 2:s \
          -c:v libx264 -c:a aac -c:s mov_text \
          -shortest slide_001.mp4

2. ffmpeg 実行（タイムアウト付き）
3. 出力ファイル確認
```

**焼き込み字幕モード:**
```
1. SRT ファイルパスをエスケープ
2. ffmpeg コマンド構築:
   ffmpeg -loop 1 -i slide_001.png \
          -i slide_001.mp3 \
          -vf "subtitles=slide_001.srt:force_style='FontName=Noto Sans CJK JP,FontSize=24'" \
          -c:v libx264 -c:a aac \
          -shortest slide_001.mp4

3. ffmpeg 実行
4. 出力ファイル確認
```

### 5.5 エラーケース

| エラー | 原因 | 解決策 |
|-------|------|--------|
| `FileNotFoundError: slide_001.png` | PNG 未生成 | `export-png` を先に実行 |
| `FFmpegError: Unknown encoder 'libx264'` | FFmpeg フルビルド版でない | ppa から再インストール |
| `SubtitleError: Font not found` | フォント不在（burn モード） | フォントパス確認 |
| `TimeoutError` | エンコード時間超過 | `video.timeout` を増やす |

### 5.6 実行例

```bash
# ソフト字幕
pptxflow build-slide \
    --image out/slides_png/slide_001.png \
    --audio out/audio/slide_001.mp3 \
    --srt out/srt/slide_001.srt \
    --out out/video/slide_001.mp4 \
    --sub soft

# 焼き込み字幕
pptxflow build-slide \
    --image out/slides_png/slide_001.png \
    --audio out/audio/slide_001.mp3 \
    --srt out/srt/slide_001.srt \
    --out out/video/slide_001.mp4 \
    --sub burn \
    --font /usr/share/fonts/truetype/noto/NotoSansJP-Regular.ttf

# 高品質設定（設定ファイル）
# config.yaml で video.preset="slow", video.crf=18 を指定
pptxflow build-slide \
    --image out/slides_png/slide_001.png \
    --audio out/audio/slide_001.mp3 \
    --srt out/srt/slide_001.srt \
    --out out/video/slide_001.mp4
```

---

## 6. concat

### 6.1 概要

複数のスライド動画を 1 つの動画ファイルに連結します。FFmpeg の concat demuxer を使用します。

### 6.2 入力

#### ファイル入力

| ファイル | パス | 必須 | 説明 |
|---------|------|------|------|
| スライド動画 | `{video_dir}/slide_*.mp4` | ✅ | build-slide で生成した動画群 |

#### CLI パラメータ

| パラメータ | 型 | デフォルト | 必須 | 説明 |
|-----------|----|-----------|----|------|
| `--video-dir` | Path | - | ✅ | 動画ファイルディレクトリ |
| `--out` | Path | - | ✅ | 出力動画ファイル |
| `--pattern` | str | `"slide_*.mp4"` | ❌ | ファイル名パターン（glob） |
| `--sort` | str | `"natural"` | ❌ | ソート方法（natural/alphabetical/mtime） |

#### 設定ファイル（config.yaml）

```yaml
concat:
  method: "demuxer"          # demuxer|filter|protocol
  pattern: "slide_*.mp4"
  sort: "natural"            # natural|alphabetical|mtime
  transition: null           # null|fade|xfade
  transition_duration: 0.5
  filter_complex: null
```

### 6.3 出力

#### ファイル出力

| ファイル | パス | 形式 | 説明 |
|---------|------|------|------|
| 最終動画 | `--out` で指定 | MP4 | 連結された完全な動画 |

### 6.4 動作フロー

**demuxer 方式（デフォルト・高速）:**
```
1. video-dir 内の動画ファイルを取得
2. パターンマッチ・ソート
3. ファイルリスト生成（filelist.txt）:
   file 'slide_001.mp4'
   file 'slide_002.mp4'
   file 'slide_003.mp4'
4. ffmpeg concat demuxer 実行:
   ffmpeg -f concat -safe 0 -i filelist.txt -c copy final.mp4
5. 一時ファイル削除
```

**filter 方式（トランジション付き）:**
```
1. 動画ファイル取得・ソート
2. ffmpeg filter_complex 構築:
   -filter_complex "[0:v][1:v]xfade=transition=fade:duration=0.5[v01];..."
3. ffmpeg 実行（再エンコード）
```

### 6.5 エラーケース

| エラー | 原因 | 解決策 |
|-------|------|--------|
| `FileNotFoundError: No videos found` | 動画ファイルなし | `build-slide` を先に実行 |
| `IncompleteSlideError` | スライド番号に欠損（例: 1,3,4 のみ） | 全スライドの動画を生成 |
| `FFmpegError: Invalid data found` | 動画フォーマット不一致 | 全動画を同じ設定で生成 |
| `PermissionError` | ファイルリスト書き込み不可 | 出力先の権限確認 |

### 6.6 実行例

```bash
# 基本
pptxflow concat \
    --video-dir out/video \
    --out out/video/final.mp4

# パターン指定
pptxflow concat \
    --video-dir out/video \
    --out out/video/complete.mp4 \
    --pattern "slide_0[0-9][0-9].mp4"

# 更新日時順でソート
pptxflow concat \
    --video-dir out/video \
    --out out/video/final.mp4 \
    --sort mtime
```

---

## 7. pipeline

### 7.1 概要

上記 6 つのステージを順番に実行する一括処理コマンド。
設定ファイルベースで動作し、中間ファイルの受け渡しを自動化します。

### 7.2 入力

#### ファイル入力

| ファイル | パス | 必須 | 説明 |
|---------|------|------|------|
| PPTX ファイル | `--pptx` または config.yaml | ✅ | PowerPoint プレゼンテーション |
| 設定ファイル | `--config` | ❌ | config.yaml（デフォルト: ./config.yaml） |

#### CLI パラメータ

| パラメータ | 型 | デフォルト | 必須 | 説明 |
|-----------|----|-----------|----|------|
| `--pptx` | Path | config.yaml | ❌* | 入力 PPTX ファイル |
| `--out-dir` | Path | config.yaml | ❌ | 出力ディレクトリ |
| `--engine` | str | config.yaml | ❌* | TTS エンジン |
| `--voice` | str | config.yaml | ❌ | 音声名 |
| `--config` | Path | `"config.yaml"` | ❌ | 設定ファイルパス |
| `--skip-stages` | list | `[]` | ❌ | スキップするステージ |
| `--profile` | str | `null` | ❌ | プロファイル名 |

#### 設定ファイル（config.yaml）

**必須:**
```yaml
pptx: "slides.pptx"
out_dir: "out"

engine:
  type: "google"
  google:
    voice: "ja-JP-Standard-A"
```

**完全な設定例は [config-spec.md](config-spec.md) を参照**

### 7.3 出力

#### ファイル出力（全ステージの出力）

```
out/
├── slides_png/
│   ├── slide_001.png
│   └── slide_002.png
├── srt/
│   ├── slide_001.srt
│   └── slide_002.srt
├── audio/
│   ├── slide_001.mp3
│   └── slide_002.mp3
├── marks/                 # Google/Polly のみ
│   ├── slide_001.timepoints.json
│   └── slide_002.timepoints.json
├── video/
│   ├── slide_001.mp4
│   ├── slide_002.mp4
│   └── final.mp4          # 最終成果物
└── logs/
    └── pptxflow.log
```

### 7.4 動作フロー

```
1. 設定ファイル読み込み・バリデーション
2. 出力ディレクトリ作成（slides_png, srt, audio, marks, video, logs）
3. ステージ実行（順次）:
   a. export-png → out/slides_png/slide_*.png
   b. extract-srt → out/srt/slide_*.srt（仮時刻）
   c. synth-audio → out/audio/slide_*.{format}, out/marks/slide_*.timepoints.json
   d. resolve-srt → out/srt/slide_*.srt（確定時刻、上書き）
   e. build-slide（全スライド並列処理）:
      - 入力ファイル自動マッピング:
        * PNG: out/slides_png/slide_{num}.png
        * 音声: out/audio/slide_{num}.{format}
        * SRT: out/srt/slide_{num}.srt
      - 出力: out/video/slide_{num}.mp4
      - スライド番号の一致確認（PNG/音声/SRT）
   f. concat → out/video/final.mp4
4. エラーサマリー表示
5. 最終動画パス表示
```

**ステージ依存関係:**
```
export-png ─┬─→ build-slide ─→ concat
            │
extract-srt ─┴─→ synth-audio ─→ resolve-srt ─┘
```

**ファイル自動マッピングのロジック:**
1. 各ディレクトリから `slide_*.{ext}` でファイル取得
2. ファイル名から番号抽出（slide_001 → 1）
3. 番号順にソート
4. 同一番号のファイル（PNG/音声/SRT）をセットで処理
5. ファイル欠損時はエラー（例: slide_002 が存在しない）

### 7.5 エラーケース

| エラー | 原因 | 解決策 |
|-------|------|--------|
| `ConfigError` | config.yaml 不正 | バリデーションエラー確認 |
| `StageError: export-png` | PNG 生成失敗 | LibreOffice 確認 |
| `StageError: synth-audio` | TTS 失敗 | 認証情報・エンジン起動確認 |
| `FileMappingError: slide_002 missing` | スライド番号に欠損 | 全ステージで同じ slide-range を使用 |
| `PipelineError: Too many errors` | 複数ステージ失敗 | `advanced.max_errors` 調整 |

### 7.6 実行例

```bash
# 最小構成（設定ファイル使用）
pptxflow pipeline --config config.yaml

# CLI 引数で一部上書き
pptxflow pipeline \
    --pptx presentation.pptx \
    --engine google \
    --voice ja-JP-Neural2-B

# プロファイル指定
pptxflow pipeline --profile youtube

# ステージスキップ（デバッグ用）
pptxflow pipeline --skip-stages export-png,extract-srt

# 詳細ログ
pptxflow --verbose pipeline --config config.yaml
```

---

## 8. ステージ間の依存関係

### 8.1 依存関係グラフ

```
┌──────────────┐
│ export-png   │ (独立)
└──────┬───────┘
       │
┌──────┴───────┐
│ extract-srt  │ (PPTX のみ依存)
└──────┬───────┘
       │
┌──────┴───────┐
│ synth-audio  │ (PPTX のみ依存)
└──────┬───────┘
       │
┌──────┴────────┐
│ resolve-srt   │ (SRT + 音声 + marks)
└──────┬────────┘
       │
┌──────┴────────┐
│ build-slide   │ (PNG + 音声 + SRT)
└──────┬────────┘
       │
┌──────┴────────┐
│ concat        │ (スライド動画群)
└───────────────┘
```

### 8.2 並列実行可能な組み合わせ

**並列可能:**
- `export-png` と `extract-srt` は並列実行可能
- `extract-srt` と `synth-audio` は並列実行可能（両方 PPTX のみ依存）

**順次実行必須:**
- `synth-audio` → `resolve-srt`（音声とタイムスタンプが必要）
- `resolve-srt` → `build-slide`（確定 SRT が必要）
- `build-slide` → `concat`（全動画が必要）

---

## 9. ファイル命名規則

### 9.1 入力ファイル

| ファイル | パターン | 例 |
|---------|---------|-----|
| PPTX | 任意 | `slides.pptx`, `presentation_20250116.pptx` |

### 9.2 出力ファイル

| ファイル | パターン | 例 |
|---------|---------|-----|
| PNG | `slide_{num:03d}.png` | `slide_001.png`, `slide_042.png` |
| SRT | `slide_{num:03d}.srt` | `slide_001.srt` |
| 音声 | `slide_{num:03d}.{format}` | `slide_001.mp3`, `slide_001.wav` |
| タイムスタンプ | `slide_{num:03d}.timepoints.json` | `slide_001.timepoints.json` |
| 動画 | `slide_{num:03d}.mp4` | `slide_001.mp4` |
| 最終動画 | 任意（通常 `final.mp4`） | `final.mp4`, `output.mp4` |

**連番ルール:**
- ゼロパディング 3 桁（001-999）
- 1000 スライド以上は自動的に桁数調整（`slide_1000.png`）
- 自然順ソート対応

---

## 10. パフォーマンス・ベストプラクティス

### 10.1 並列処理の推奨設定

| ステージ | 推奨並列数 | 理由 |
|---------|----------|------|
| export-png | 1 | LibreOffice は複数プロセス起動できない |
| extract-srt | 1 | I/O 軽量・並列化不要 |
| synth-audio | 4-8 | ネットワーク I/O バウンド |
| resolve-srt | 1 | CPU 軽量・並列化不要 |
| build-slide | 2-4 | CPU バウンド（ffmpeg） |
| concat | 1 | 逐次処理のみ |

### 10.2 キャッシュ活用

```yaml
cache:
  enable: true
  cache_png: true      # export-png の結果をキャッシュ
  cache_audio: true    # synth-audio の結果をキャッシュ
  cache_video: false   # build-slide は通常キャッシュ不要
```

### 10.3 ボトルネック

| ステージ | ボトルネック要因 | 対策 |
|---------|---------------|------|
| export-png | LibreOffice 起動コスト | キャッシュ活用 |
| synth-audio | TTS API レイテンシ | 並列数増加（レート制限注意） |
| build-slide | ffmpeg エンコード | preset を fast に変更 |

---

**ドキュメントバージョン:** 1.0
**最終更新日:** 2025-10-16
**関連ドキュメント:** [design.md](design.md), [config-spec.md](config-spec.md)
