# config.yaml 設定仕様書

## 目次

1. [概要](#1-概要)
2. [設定ファイル構造](#2-設定ファイル構造)
3. [パラメータ詳細](#3-パラメータ詳細)
4. [エンジン別設定](#4-エンジン別設定)
5. [設定例](#5-設定例)
6. [バリデーションルール](#6-バリデーションルール)

---

## 1. 概要

`config.yaml` は pptxflow の動作を制御する中心的な設定ファイルです。
すべてのパラメータはコマンドライン引数で上書き可能です（CLI 優先）。

**設定の優先順位:**
```
コマンドライン引数 > config.yaml > デフォルト値
```

---

## 2. 設定ファイル構造

```yaml
# ===== 基本設定 =====
pptx: "slides.pptx"                    # 入力 PPTX ファイルパス
out_dir: "out"                          # 出力ディレクトリ
slide_range: "1-"                       # スライド範囲（例: "1-10", "5,7,9", "1-"）

# ===== エンジン設定 =====
engine:
  type: "google"                        # google|polly|voicevox

  # Google Cloud TTS 設定
  google:
    voice: "ja-JP-Standard-A"
    language_code: "ja-JP"
    speaking_rate: 1.0                  # 0.25 - 4.0
    pitch: 0.0                          # -20.0 - 20.0
    volume_gain_db: 0.0                 # -96.0 - 16.0
    audio_encoding: "MP3"               # LINEAR16|MP3|OGG_OPUS
    sample_rate_hertz: null             # null = auto
    effects_profile_id: []              # 例: ["telephony-class-application"]

  # Amazon Polly 設定
  polly:
    voice_id: "Mizuki"                  # Mizuki|Takumi|Kazuha|Tomoko
    engine: "neural"                    # standard|neural
    language_code: "ja-JP"
    speaking_rate: "100%"               # 20% - 200%
    pitch: "0%"                         # -50% - +50%
    volume: "0dB"                       # -60dB - +6dB
    output_format: "mp3"                # mp3|ogg_vorbis|pcm
    sample_rate: "24000"                # 8000|16000|22050|24000
    text_type: "text"                   # text|ssml
    lexicon_names: []                   # 発音辞書
    speech_mark_types: ["sentence"]     # sentence|word|viseme|ssml

  # VOICEVOX 設定
  voicevox:
    base_url: "http://127.0.0.1:50021"
    speaker_id: 2                       # 話者 ID（エンジン依存）
    speed_scale: 1.0                    # 0.5 - 2.0
    pitch_scale: 0.0                    # -0.15 - 0.15
    intonation_scale: 1.0               # 0.0 - 2.0
    volume_scale: 1.0                   # 0.0 - 2.0
    pre_phoneme_length: 0.1             # 無音の長さ（前）
    post_phoneme_length: 0.1            # 無音の長さ（後）
    output_sampling_rate: 24000         # サンプリングレート
    output_format: "mp3"                # mp3|wav
    timeout: 300                        # タイムアウト（秒）

  # 共通エンジン設定
  common:
    format: "mp3"                       # 出力形式（mp3|wav|ogg）
    parallel: 4                         # 並列処理数
    retry: 3                            # リトライ回数
    retry_delay: 1.0                    # リトライ待機時間（秒）
    retry_backoff: 2.0                  # バックオフ倍率
    rate_limit: 10                      # 1秒あたりのリクエスト数制限
    cache_audio: false                  # 音声キャッシュを有効化
    cache_dir: "out/cache"              # キャッシュディレクトリ

# ===== タイミング設定 =====
timing:
  mode: "auto"                          # auto|marks|proportional
  min_seconds: 1.2                      # 最小行表示時間（秒）
  max_seconds: 10.0                     # 最大行表示時間（秒）
  gap_seconds: 0.1                      # 行間ギャップ（秒）
  cps: 6.5                              # Characters Per Second（按分モード用）
  padding_start: 0.0                    # スライド開始前の無音（秒）
  padding_end: 0.5                      # スライド終了後の無音（秒）

  # タイムスタンプ調整
  adjustment:
    enable: true                        # 微調整を有効化
    offset: 0.0                         # 全体オフセット（秒）
    stretch: 1.0                        # 時間軸スケール（1.0 = 等倍）

# ===== PNG エクスポート設定 =====
export:
  dpi: 192                              # 解像度（96|144|192|288）
  format: "png"                         # 出力形式（png|jpg）
  quality: 95                           # JPG 品質（1-100）
  background: "white"                   # 背景色（transparent|white|black）
  overwrite: false                      # 既存ファイル上書き
  soffice_path: "soffice"               # LibreOffice バイナリパス
  soffice_timeout: 60                   # soffice タイムアウト（秒）
  temp_dir: null                        # 一時ディレクトリ（null = システムデフォルト）

# ===== SRT 抽出設定 =====
srt:
  encoding: "utf-8"                     # 文字エンコーディング
  timing_placeholder: "00:00:00,000"    # プレースホルダー時刻
  line_separator: "\n"                  # 行区切り文字
  ignore_empty_lines: true              # 空行を無視
  ignore_whitespace_only: true          # 空白のみ行を無視
  trim_lines: true                      # 行の前後空白を削除
  max_line_length: 42                   # 1行の最大文字数（改行挿入）
  max_lines_per_subtitle: 2             # 1字幕あたりの最大行数

  # 特殊文字処理
  escape_html: true                     # HTML 特殊文字をエスケープ
  escape_ssml: true                     # SSML 特殊文字をエスケープ
  normalize_newlines: true              # 改行を正規化（\r\n → \n）
  remove_control_chars: true            # 制御文字を削除

# ===== 字幕設定 =====
subtitle:
  mode: "soft"                          # soft|burn|both

  # ソフト字幕設定（mov_text）
  soft:
    codec: "mov_text"                   # mov_text|srt|ass
    language: "jpn"                     # ISO 639-2 言語コード
    title: "Japanese"                   # 字幕トラック名
    default: true                       # デフォルト字幕として設定

  # 焼き込み字幕設定
  burn:
    font: "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
    font_size: 24                       # フォントサイズ
    font_color: "&HFFFFFF"              # 色（ASS形式: &HBBGGRR）
    outline_color: "&H000000"           # アウトライン色
    back_color: "&H80000000"            # 背景色（透過度付き）
    bold: false                         # 太字
    italic: false                       # 斜体
    outline: 2                          # アウトライン幅
    shadow: 1                           # 影の深さ
    alignment: 2                        # 配置（1-9: 左下=1, 中央下=2, ...）
    margin_v: 30                        # 垂直マージン（ピクセル）
    margin_l: 50                        # 左マージン（ピクセル）
    margin_r: 50                        # 右マージン（ピクセル）

  # ASS スタイル詳細設定
  ass_style:
    name: "Default"
    fontname: "Noto Sans CJK JP"
    fontsize: 24
    primary_color: "&H00FFFFFF"
    secondary_color: "&H00FFFF00"
    outline_color: "&H00000000"
    back_color: "&H80000000"
    bold: 0
    italic: 0
    underline: 0
    strike_out: 0
    scale_x: 100
    scale_y: 100
    spacing: 0
    angle: 0
    border_style: 1                     # 1=アウトライン+影, 3=不透明ボックス
    outline: 2
    shadow: 1
    alignment: 2
    margin_l: 50
    margin_r: 50
    margin_v: 30
    encoding: 1                         # 1=UTF-8

# ===== 動画設定 =====
video:
  # 基本設定
  fps: 30                               # フレームレート
  resolution: null                      # 解像度（null = PNG サイズ維持）
  pixel_format: "yuv420p"               # ピクセルフォーマット

  # 動画コーデック
  video_codec: "libx264"                # libx264|libx265|libvpx-vp9
  video_bitrate: "2M"                   # ビットレート（例: "2M", "5000k"）
  preset: "medium"                      # ultrafast|fast|medium|slow|veryslow
  crf: 23                               # 品質（0-51, 低いほど高品質）
  tune: null                            # film|animation|grain|stillimage
  profile: "high"                       # baseline|main|high
  level: "4.0"                          # H.264 レベル

  # 音声コーデック
  audio_codec: "aac"                    # aac|libmp3lame|libopus
  audio_bitrate: "192k"                 # 音声ビットレート
  audio_sample_rate: 44100              # サンプリングレート
  audio_channels: 2                     # チャンネル数（1=モノラル, 2=ステレオ）

  # 詳細オプション
  gop_size: 30                          # GOP サイズ（keyframe 間隔）
  bf: 2                                 # B-frame 数
  max_muxing_queue_size: 1024           # muxing キューサイズ
  movflags: "+faststart"                # MP4 最適化フラグ

  # エンコード設定
  threads: 0                            # スレッド数（0=自動）
  timeout: 600                          # エンコードタイムアウト（秒）

# ===== 連結設定 =====
concat:
  method: "demuxer"                     # demuxer|filter|protocol
  pattern: "slide_*.mp4"                # ファイル名パターン
  sort: "natural"                       # natural|alphabetical|mtime
  transition: null                      # トランジション効果（null|fade|xfade）
  transition_duration: 0.5              # トランジション時間（秒）

  # フィルター連結用（transition 使用時）
  filter_complex: null                  # カスタムフィルター（上級者向け）

# ===== ロギング設定 =====
logging:
  level: "INFO"                         # DEBUG|INFO|WARNING|ERROR|CRITICAL
  format: "text"                        # text|json|logfmt
  output: "both"                        # stdout|file|both
  file: "out/logs/pptxflow.log"         # ログファイルパス
  rotation: "10MB"                      # ローテーション（10MB|daily|weekly）
  retention: "30 days"                  # 保持期間

  # ログ内容制御
  include_timestamp: true               # タイムスタンプ
  include_level: true                   # ログレベル
  include_module: true                  # モジュール名
  include_function: false               # 関数名
  include_line_number: false            # 行番号

  # 構造化ログ（format=json 時）
  structured:
    pretty: false                       # JSON 整形
    indent: 2                           # インデント幅
    sort_keys: false                    # キーをソート

# ===== パイプライン設定 =====
pipeline:
  stages: ["export-png", "extract-srt", "synth-audio", "resolve-srt", "build-slide", "concat"]
  skip_stages: []                       # スキップするステージ
  stop_on_error: true                   # エラー時に中断
  cleanup_temp: true                    # 一時ファイルを削除
  save_intermediate: true               # 中間ファイルを保持

  # ステージ別設定上書き
  stage_overrides:
    synth-audio:
      parallel: 8                       # このステージのみ並列数変更
    build-slide:
      parallel: 2

# ===== キャッシュ設定 =====
cache:
  enable: true                          # キャッシュを有効化
  dir: "out/cache"                      # キャッシュディレクトリ
  ttl: "7 days"                         # キャッシュ有効期間
  max_size: "1GB"                       # 最大キャッシュサイズ

  # キャッシュ対象
  cache_png: true                       # PNG エクスポート結果
  cache_audio: true                     # TTS 音声
  cache_video: false                    # 動画（通常は false）

  # キャッシュキー生成
  hash_algorithm: "sha256"              # md5|sha1|sha256
  include_config: true                  # 設定もハッシュに含める

# ===== 高度な設定 =====
advanced:
  # ffmpeg パス設定
  ffmpeg_path: "ffmpeg"
  ffprobe_path: "ffprobe"

  # デバッグ設定
  debug_mode: false                     # デバッグモード
  save_commands: false                  # 実行コマンドを保存
  dry_run: false                        # 実行せずコマンド表示のみ

  # パフォーマンス
  buffer_size: 8192                     # バッファサイズ（バイト）
  io_threads: 4                         # I/O スレッド数

  # エラーハンドリング
  continue_on_slide_error: true         # スライド単位エラー時は継続
  error_recovery: "skip"                # skip|retry|abort
  max_errors: 10                        # 最大エラー数

# ===== 通知設定（将来拡張） =====
notification:
  enable: false
  on_complete: false                    # 完了時に通知
  on_error: true                        # エラー時に通知
  method: "webhook"                     # webhook|email|slack
  webhook_url: null
  email: null
  slack_webhook: null

# ===== プロファイル機能（将来拡張） =====
profiles:
  # 事前定義プロファイル（--profile youtube で切り替え）
  youtube:
    video:
      resolution: "1920x1080"
      video_bitrate: "8M"
      audio_bitrate: "192k"
    subtitle:
      mode: "soft"

  draft:
    export:
      dpi: 96
    video:
      preset: "ultrafast"
      crf: 28
    engine:
      common:
        parallel: 8
```

---

## 3. パラメータ詳細

### 3.1 基本設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `pptx` | string | 必須 | 入力 PPTX ファイルパス（絶対/相対） |
| `out_dir` | string | `"out"` | 出力ディレクトリ |
| `slide_range` | string | `"1-"` | 処理対象スライド範囲（例: `"1-10"`, `"1,3,5"`, `"5-"`） |

**slide_range 形式:**
- `"1-10"`: 1～10 スライド
- `"1,3,5"`: 1, 3, 5 スライドのみ
- `"5-"`: 5 スライド以降すべて
- `"-5"`: 1～5 スライド
- `"1-5,10,15-20"`: 複合指定

### 3.2 エンジン設定

#### 3.2.1 Google Cloud TTS

| パラメータ | 型 | デフォルト | 範囲/選択肢 | 説明 |
|-----------|-------|-----------|------------|------|
| `voice` | string | `"ja-JP-Standard-A"` | - | 音声名（[一覧](https://cloud.google.com/text-to-speech/docs/voices)） |
| `language_code` | string | `"ja-JP"` | - | 言語コード（BCP-47） |
| `speaking_rate` | float | `1.0` | 0.25 - 4.0 | 話速（1.0 = 等速） |
| `pitch` | float | `0.0` | -20.0 - 20.0 | ピッチ（0 = 標準） |
| `volume_gain_db` | float | `0.0` | -96.0 - 16.0 | 音量ゲイン（dB） |
| `audio_encoding` | string | `"MP3"` | LINEAR16/MP3/OGG_OPUS | 音声エンコーディング |
| `sample_rate_hertz` | int/null | `null` | - | サンプリングレート（null=自動） |
| `effects_profile_id` | list | `[]` | - | 音響効果プロファイル |

**推奨音声:**
- `ja-JP-Standard-A`: 女性（標準品質）
- `ja-JP-Wavenet-A`: 女性（高品質・WaveNet）
- `ja-JP-Neural2-B`: 男性（最高品質・Neural2）

#### 3.2.2 Amazon Polly

| パラメータ | 型 | デフォルト | 範囲/選択肢 | 説明 |
|-----------|-------|-----------|------------|------|
| `voice_id` | string | `"Mizuki"` | Mizuki/Takumi/Kazuha/Tomoko | 音声 ID |
| `engine` | string | `"neural"` | standard/neural | 音声エンジン（neural推奨） |
| `language_code` | string | `"ja-JP"` | - | 言語コード |
| `speaking_rate` | string | `"100%"` | 20% - 200% | 話速 |
| `pitch` | string | `"0%"` | -50% - +50% | ピッチ |
| `volume` | string | `"0dB"` | -60dB - +6dB | 音量 |
| `output_format` | string | `"mp3"` | mp3/ogg_vorbis/pcm | 出力形式 |
| `sample_rate` | string | `"24000"` | 8000/16000/22050/24000 | サンプリングレート |
| `text_type` | string | `"text"` | text/ssml | テキストタイプ |
| `lexicon_names` | list | `[]` | - | 発音辞書名リスト |
| `speech_mark_types` | list | `["sentence"]` | sentence/word/viseme/ssml | スピーチマークタイプ |

**音声選択:**
- `Mizuki`: 女性（標準・推奨）
- `Takumi`: 男性
- `Kazuha`: 女性（neural のみ）
- `Tomoko`: 女性（neural のみ）

#### 3.2.3 VOICEVOX

| パラメータ | 型 | デフォルト | 範囲 | 説明 |
|-----------|-------|-----------|------|------|
| `base_url` | string | `"http://127.0.0.1:50021"` | - | VOICEVOX Engine URL |
| `speaker_id` | int | `2` | 0-100+ | 話者 ID（エンジン依存） |
| `speed_scale` | float | `1.0` | 0.5 - 2.0 | 話速スケール |
| `pitch_scale` | float | `0.0` | -0.15 - 0.15 | ピッチスケール |
| `intonation_scale` | float | `1.0` | 0.0 - 2.0 | イントネーションスケール |
| `volume_scale` | float | `1.0` | 0.0 - 2.0 | 音量スケール |
| `pre_phoneme_length` | float | `0.1` | 0.0 - 1.0 | 開始無音長さ（秒） |
| `post_phoneme_length` | float | `0.1` | 0.0 - 1.0 | 終了無音長さ（秒） |
| `output_sampling_rate` | int | `24000` | - | サンプリングレート |
| `output_format` | string | `"mp3"` | mp3/wav | 出力形式 |
| `timeout` | int | `300` | - | タイムアウト（秒） |

**話者 ID 例（標準 VOICEVOX）:**
- `0`: 四国めたん（ノーマル）
- `2`: 四国めたん（あまあま）
- `8`: 春日部つむぎ
- `10`: 雨晴はう

#### 3.2.4 共通エンジン設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `format` | string | `"mp3"` | 出力音声形式（mp3/wav/ogg） |
| `parallel` | int | `4` | 並列処理数（1-16 推奨） |
| `retry` | int | `3` | API エラー時のリトライ回数 |
| `retry_delay` | float | `1.0` | 初回リトライ待機時間（秒） |
| `retry_backoff` | float | `2.0` | リトライ待機時間の倍率 |
| `rate_limit` | int | `10` | 1秒あたりの最大リクエスト数 |
| `cache_audio` | bool | `false` | 音声ファイルをキャッシュ |
| `cache_dir` | string | `"out/cache"` | キャッシュディレクトリ |

### 3.3 タイミング設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `mode` | string | `"auto"` | タイミング解決モード（auto/marks/proportional） |
| `min_seconds` | float | `1.2` | 最小字幕表示時間（秒） |
| `max_seconds` | float | `10.0` | 最大字幕表示時間（秒） |
| `gap_seconds` | float | `0.1` | 字幕間のギャップ（秒） |
| `cps` | float | `6.5` | 文字/秒（按分モード用の基準速度） |
| `padding_start` | float | `0.0` | スライド開始前の無音（秒） |
| `padding_end` | float | `0.5` | スライド終了後の無音（秒） |

**mode の動作:**
- `auto`: marks があれば使用、なければ proportional
- `marks`: タイムスタンプ必須（Google/Polly）
- `proportional`: 文字数按分（VOICEVOX など）

**adjustment サブセクション:**

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `enable` | bool | `true` | 微調整を有効化 |
| `offset` | float | `0.0` | 全体時刻オフセット（秒） |
| `stretch` | float | `1.0` | 時間軸伸縮（1.0 = 等倍） |

### 3.4 PNG エクスポート設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `dpi` | int | `192` | 解像度（96/144/192/288 推奨） |
| `format` | string | `"png"` | 出力形式（png/jpg） |
| `quality` | int | `95` | JPG 品質（1-100） |
| `background` | string | `"white"` | 背景色（transparent/white/black） |
| `overwrite` | bool | `false` | 既存ファイル上書き |
| `soffice_path` | string | `"soffice"` | LibreOffice バイナリパス |
| `soffice_timeout` | int | `60` | タイムアウト（秒） |
| `temp_dir` | string/null | `null` | 一時ディレクトリ（null=システムデフォルト） |

### 3.5 SRT 抽出設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `encoding` | string | `"utf-8"` | 文字エンコーディング |
| `timing_placeholder` | string | `"00:00:00,000"` | プレースホルダー時刻 |
| `line_separator` | string | `"\n"` | 行区切り文字 |
| `ignore_empty_lines` | bool | `true` | 空行を無視 |
| `ignore_whitespace_only` | bool | `true` | 空白のみ行を無視 |
| `trim_lines` | bool | `true` | 行の前後空白を削除 |
| `max_line_length` | int | `42` | 1行の最大文字数（超過時改行挿入） |
| `max_lines_per_subtitle` | int | `2` | 1字幕あたりの最大行数 |
| `escape_html` | bool | `true` | HTML 特殊文字エスケープ |
| `escape_ssml` | bool | `true` | SSML 特殊文字エスケープ |
| `normalize_newlines` | bool | `true` | 改行正規化（\r\n → \n） |
| `remove_control_chars` | bool | `true` | 制御文字削除 |

### 3.6 字幕設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `mode` | string | `"soft"` | 字幕モード（soft/burn/both） |

**soft サブセクション（ソフト字幕）:**

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `codec` | string | `"mov_text"` | 字幕コーデック（mov_text/srt/ass） |
| `language` | string | `"jpn"` | ISO 639-2 言語コード |
| `title` | string | `"Japanese"` | 字幕トラック名 |
| `default` | bool | `true` | デフォルト字幕として設定 |

**burn サブセクション（焼き込み字幕）:**

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `font` | string | 必須 | フォントファイルパス（.ttf/.ttc/.otf） |
| `font_size` | int | `24` | フォントサイズ（ピクセル） |
| `font_color` | string | `"&HFFFFFF"` | フォント色（ASS形式: &HBBGGRR） |
| `outline_color` | string | `"&H000000"` | アウトライン色 |
| `back_color` | string | `"&H80000000"` | 背景色（透過度含む） |
| `bold` | bool | `false` | 太字 |
| `italic` | bool | `false` | 斜体 |
| `outline` | int | `2` | アウトライン幅（ピクセル） |
| `shadow` | int | `1` | 影の深さ（ピクセル） |
| `alignment` | int | `2` | 配置（1-9: 左下=1, 中央下=2, 右下=3, ...） |
| `margin_v` | int | `30` | 垂直マージン（ピクセル） |
| `margin_l` | int | `50` | 左マージン（ピクセル） |
| `margin_r` | int | `50` | 右マージン（ピクセル） |

**配置（alignment）番号:**
```
7  8  9     (上段: 左・中央・右)
4  5  6     (中段)
1  2  3     (下段)
```

### 3.7 動画設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `fps` | int | `30` | フレームレート |
| `resolution` | string/null | `null` | 解像度（例: "1920x1080", null=PNG維持） |
| `pixel_format` | string | `"yuv420p"` | ピクセルフォーマット |
| `video_codec` | string | `"libx264"` | 動画コーデック |
| `video_bitrate` | string | `"2M"` | 動画ビットレート |
| `preset` | string | `"medium"` | エンコードプリセット |
| `crf` | int | `23` | 品質（0-51, 低=高品質） |
| `tune` | string/null | `null` | チューニング（film/animation/...） |
| `profile` | string | `"high"` | H.264 プロファイル |
| `level` | string | `"4.0"` | H.264 レベル |
| `audio_codec` | string | `"aac"` | 音声コーデック |
| `audio_bitrate` | string | `"192k"` | 音声ビットレート |
| `audio_sample_rate` | int | `44100` | サンプリングレート（Hz） |
| `audio_channels` | int | `2` | チャンネル数（1=モノラル, 2=ステレオ） |
| `gop_size` | int | `30` | GOP サイズ（keyframe 間隔） |
| `bf` | int | `2` | B-frame 数 |
| `max_muxing_queue_size` | int | `1024` | muxing キューサイズ |
| `movflags` | string | `"+faststart"` | MP4 最適化フラグ |
| `threads` | int | `0` | エンコードスレッド数（0=自動） |
| `timeout` | int | `600` | タイムアウト（秒） |

**プリセット比較:**

| プリセット | 速度 | ファイルサイズ | 品質 | 用途 |
|-----------|------|--------------|------|------|
| ultrafast | 最速 | 大 | 低 | プレビュー・Draft |
| fast | 速い | やや大 | 中 | テスト用 |
| medium | 標準 | 標準 | 高 | 推奨（デフォルト） |
| slow | 遅い | 小 | 高 | 最終出力 |
| veryslow | 最遅 | 最小 | 最高 | アーカイブ用 |

### 3.8 連結設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `method` | string | `"demuxer"` | 連結方法（demuxer/filter/protocol） |
| `pattern` | string | `"slide_*.mp4"` | ファイル名パターン |
| `sort` | string | `"natural"` | ソート方法（natural/alphabetical/mtime） |
| `transition` | string/null | `null` | トランジション効果（null/fade/xfade） |
| `transition_duration` | float | `0.5` | トランジション時間（秒） |
| `filter_complex` | string/null | `null` | カスタムフィルター（上級者向け） |

**method 比較:**

| Method | 速度 | 品質 | トランジション | 説明 |
|--------|------|------|--------------|------|
| demuxer | 最速 | ロスレス | 不可 | 再エンコードなし（推奨） |
| filter | 遅い | ロスレス | 可能 | フィルター経由 |
| protocol | 速い | ロスレス | 不可 | concat プロトコル |

### 3.9 ロギング設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `level` | string | `"INFO"` | ログレベル（DEBUG/INFO/WARNING/ERROR/CRITICAL） |
| `format` | string | `"text"` | 出力形式（text/json/logfmt） |
| `output` | string | `"both"` | 出力先（stdout/file/both） |
| `file` | string | `"out/logs/pptxflow.log"` | ログファイルパス |
| `rotation` | string | `"10MB"` | ローテーション（10MB/daily/weekly） |
| `retention` | string | `"30 days"` | 保持期間 |

### 3.10 パイプライン設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `stages` | list | 全ステージ | 実行ステージリスト |
| `skip_stages` | list | `[]` | スキップするステージ |
| `stop_on_error` | bool | `true` | エラー時に中断 |
| `cleanup_temp` | bool | `true` | 一時ファイル削除 |
| `save_intermediate` | bool | `true` | 中間ファイル保持 |

### 3.11 キャッシュ設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `enable` | bool | `true` | キャッシュ有効化 |
| `dir` | string | `"out/cache"` | キャッシュディレクトリ |
| `ttl` | string | `"7 days"` | 有効期間（例: "7 days", "24h"） |
| `max_size` | string | `"1GB"` | 最大サイズ（例: "1GB", "500MB"） |
| `cache_png` | bool | `true` | PNG キャッシュ |
| `cache_audio` | bool | `true` | 音声キャッシュ |
| `cache_video` | bool | `false` | 動画キャッシュ（非推奨） |
| `hash_algorithm` | string | `"sha256"` | ハッシュアルゴリズム |
| `include_config` | bool | `true` | 設定もハッシュに含める |

### 3.12 高度な設定

| パラメータ | 型 | デフォルト | 説明 |
|-----------|-------|-----------|------|
| `ffmpeg_path` | string | `"ffmpeg"` | FFmpeg バイナリパス |
| `ffprobe_path` | string | `"ffprobe"` | FFprobe バイナリパス |
| `debug_mode` | bool | `false` | デバッグモード |
| `save_commands` | bool | `false` | 実行コマンドを保存 |
| `dry_run` | bool | `false` | コマンド表示のみ（実行しない） |
| `buffer_size` | int | `8192` | バッファサイズ（バイト） |
| `io_threads` | int | `4` | I/O スレッド数 |
| `continue_on_slide_error` | bool | `true` | スライドエラー時も継続 |
| `error_recovery` | string | `"skip"` | エラー回復戦略（skip/retry/abort） |
| `max_errors` | int | `10` | 最大エラー数 |

---

## 4. エンジン別設定

### 4.1 Google Cloud TTS 推奨設定

**高品質（Neural2）:**
```yaml
engine:
  type: google
  google:
    voice: "ja-JP-Neural2-B"
    speaking_rate: 1.0
    pitch: 0.0
    audio_encoding: "MP3"
```

**標準品質（Standard）:**
```yaml
engine:
  type: google
  google:
    voice: "ja-JP-Standard-A"
    speaking_rate: 1.1        # やや速め
    pitch: -2.0               # やや低め
    volume_gain_db: 2.0       # やや大きめ
    audio_encoding: "MP3"
```

**プレゼンテーション向け:**
```yaml
engine:
  type: google
  google:
    voice: "ja-JP-Wavenet-D"
    speaking_rate: 0.95       # ゆっくり
    pitch: -1.0
    effects_profile_id: ["large-home-entertainment-class-device"]
```

### 4.2 Amazon Polly 推奨設定

**Neural エンジン（高品質）:**
```yaml
engine:
  type: polly
  polly:
    voice_id: "Kazuha"
    engine: "neural"
    speaking_rate: "100%"
    output_format: "mp3"
    sample_rate: "24000"
    speech_mark_types: ["sentence", "word"]
```

**Standard エンジン（コスト重視）:**
```yaml
engine:
  type: polly
  polly:
    voice_id: "Mizuki"
    engine: "standard"
    speaking_rate: "110%"
    pitch: "+5%"
    output_format: "mp3"
    sample_rate: "22050"
```

### 4.3 VOICEVOX 推奨設定

**標準設定:**
```yaml
engine:
  type: voicevox
  voicevox:
    base_url: "http://127.0.0.1:50021"
    speaker_id: 8             # 春日部つむぎ
    speed_scale: 1.0
    pitch_scale: 0.0
    intonation_scale: 1.0
    volume_scale: 1.0
    output_format: "mp3"
```

**プレゼンテーション向け（落ち着いた声）:**
```yaml
engine:
  type: voicevox
  voicevox:
    speaker_id: 2             # 四国めたん（あまあま）
    speed_scale: 0.9          # やや遅め
    pitch_scale: -0.05        # やや低め
    intonation_scale: 0.8     # 抑揚控えめ
    volume_scale: 1.1         # やや大きめ
```

---

## 5. 設定例

### 5.1 最小設定（デフォルト重視）

```yaml
pptx: "slides.pptx"
out_dir: "out"

engine:
  type: "google"
  google:
    voice: "ja-JP-Standard-A"
```

### 5.2 YouTube アップロード向け

```yaml
pptx: "presentation.pptx"
out_dir: "output"

engine:
  type: "google"
  google:
    voice: "ja-JP-Neural2-B"
    speaking_rate: 1.05

export:
  dpi: 192

video:
  resolution: "1920x1080"
  video_codec: "libx264"
  video_bitrate: "8M"
  audio_bitrate: "192k"
  preset: "slow"
  crf: 20
  movflags: "+faststart"

subtitle:
  mode: "soft"
  soft:
    codec: "mov_text"
    language: "jpn"

timing:
  mode: "auto"
  min_seconds: 1.5
  gap_seconds: 0.15
```

### 5.3 Draft モード（高速生成）

```yaml
pptx: "draft.pptx"
out_dir: "draft_output"

engine:
  type: "voicevox"
  voicevox:
    speaker_id: 0
    speed_scale: 1.2
  common:
    parallel: 8

export:
  dpi: 96

video:
  preset: "ultrafast"
  crf: 28
  video_bitrate: "1M"

timing:
  mode: "proportional"
  min_seconds: 1.0

pipeline:
  cleanup_temp: false
  save_intermediate: true
```

### 5.4 高品質アーカイブ向け

```yaml
pptx: "archive.pptx"
out_dir: "archive_output"

engine:
  type: "google"
  google:
    voice: "ja-JP-Neural2-C"
    speaking_rate: 0.95
    audio_encoding: "LINEAR16"
    sample_rate_hertz: 48000
  common:
    parallel: 2
    retry: 5

export:
  dpi: 288
  format: "png"

video:
  resolution: "3840x2160"  # 4K
  video_codec: "libx265"
  video_bitrate: "20M"
  audio_codec: "aac"
  audio_bitrate: "320k"
  audio_sample_rate: 48000
  preset: "veryslow"
  crf: 18
  profile: "main10"

subtitle:
  mode: "both"
  burn:
    font: "/usr/share/fonts/truetype/noto/NotoSansJP-Bold.ttf"
    font_size: 48
    outline: 3
    shadow: 2

timing:
  mode: "marks"
  min_seconds: 2.0
  gap_seconds: 0.2

cache:
  enable: true
  ttl: "30 days"
  max_size: "5GB"
```

### 5.5 焼き込み字幕（カスタムスタイル）

```yaml
pptx: "styled.pptx"
out_dir: "styled_output"

engine:
  type: "polly"
  polly:
    voice_id: "Tomoko"
    engine: "neural"

subtitle:
  mode: "burn"
  burn:
    font: "/path/to/custom/font.ttf"
    font_size: 28
    font_color: "&HFFFF00"      # 黄色
    outline_color: "&H000000"   # 黒アウトライン
    back_color: "&H80000000"    # 半透明黒背景
    bold: true
    outline: 3
    shadow: 2
    alignment: 8                # 中央上
    margin_v: 50
```

### 5.6 プロファイル利用

```yaml
pptx: "multi_profile.pptx"

# デフォルトプロファイル
engine:
  type: "google"

# プロファイル定義
profiles:
  youtube:
    video:
      resolution: "1920x1080"
      video_bitrate: "8M"
      preset: "slow"
    subtitle:
      mode: "soft"

  twitter:
    video:
      resolution: "1280x720"
      video_bitrate: "3M"
      preset: "medium"
    subtitle:
      mode: "burn"
      burn:
        font_size: 32

  # 実行時: pptxflow pipeline --profile youtube
```

---

## 6. バリデーションルール

### 6.1 必須パラメータ

- `pptx`: ファイルが存在すること
- `engine.type`: "google", "polly", "voicevox" のいずれか
- `subtitle.mode == "burn"` の場合: `subtitle.burn.font` が必須

### 6.2 範囲チェック

| パラメータ | 最小値 | 最大値 | デフォルト |
|-----------|-------|-------|-----------|
| `engine.google.speaking_rate` | 0.25 | 4.0 | 1.0 |
| `engine.google.pitch` | -20.0 | 20.0 | 0.0 |
| `engine.voicevox.speed_scale` | 0.5 | 2.0 | 1.0 |
| `timing.min_seconds` | 0.5 | 60.0 | 1.2 |
| `timing.gap_seconds` | 0.0 | 2.0 | 0.1 |
| `export.dpi` | 72 | 600 | 192 |
| `video.fps` | 1 | 120 | 30 |
| `video.crf` | 0 | 51 | 23 |

### 6.3 相互依存チェック

1. **字幕モード:**
   - `subtitle.mode == "burn"` → `subtitle.burn.font` が存在すること
   - `subtitle.mode == "both"` → `subtitle.soft` と `subtitle.burn` 両方が有効

2. **タイミングモード:**
   - `timing.mode == "marks"` → エンジンが Google または Polly であること
   - `timing.mode == "proportional"` → `timing.cps` が設定されていること

3. **キャッシュ:**
   - `engine.common.cache_audio == true` → `cache.enable == true`
   - `cache.enable == true` → `cache.dir` が書き込み可能

4. **解像度:**
   - `video.resolution != null` → 形式が "WIDTHxHEIGHT" （例: "1920x1080"）

### 6.4 ファイルパス検証

- `pptx`: 存在確認 + 拡張子 `.pptx`
- `subtitle.burn.font`: 存在確認 + 拡張子 `.ttf|.ttc|.otf`
- `out_dir`: 親ディレクトリが存在すること
- `advanced.ffmpeg_path`: 実行可能ファイルであること

### 6.5 エラーメッセージ例

```
ValidationError: engine.google.speaking_rate must be between 0.25 and 4.0 (got 5.0)
ValidationError: subtitle.burn.font is required when subtitle.mode is "burn"
ValidationError: File not found: slides.pptx
ValidationError: Invalid resolution format "1920-1080" (expected "WIDTHxHEIGHT")
ValidationError: timing.mode "marks" requires engine.type to be "google" or "polly" (got "voicevox")
```

### 6.6 警告（Warning）

以下の場合は警告を出すが、実行は継続:

- `video.preset == "veryslow"` かつ `slides > 50`: "処理時間が非常に長くなる可能性があります"
- `export.dpi > 300`: "高解像度により処理時間とファイルサイズが増大します"
- `cache.max_size > "10GB"`: "大量のディスク容量を消費します"
- `engine.common.parallel > 16`: "並列数が多すぎるとAPI制限に達する可能性があります"

---

## 7. 設定ファイルのデバッグ

### 7.1 設定値の確認

```bash
pptxflow config --show
```

出力例:
```yaml
Loaded configuration:
  pptx: slides.pptx
  engine.type: google
  engine.google.voice: ja-JP-Standard-A
  ...
```

### 7.2 バリデーション実行

```bash
pptxflow config --validate
```

出力例:
```
✓ Configuration valid
✓ All file paths exist
✓ FFmpeg found: /usr/bin/ffmpeg (version 4.4.2)
✓ LibreOffice found: /usr/bin/soffice (version 7.3.2)
✓ Google Cloud credentials: OK
```

### 7.3 Dry Run（実行シミュレーション）

```yaml
advanced:
  dry_run: true
  save_commands: true
```

実行:
```bash
pptxflow pipeline
```

出力:
```
[DRY RUN] Would execute:
  1. soffice --headless --convert-to png slides.pptx
  2. Extract SRT from 10 slides
  3. Synthesize audio for 10 slides (parallel=4)
  4. ...

Commands saved to: out/logs/commands.sh
```

---

**ドキュメントバージョン:** 1.0
**最終更新日:** 2025-10-16
