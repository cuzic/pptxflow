# 仕様書（改訂）：スライド単位TTS + 行ベースSRT

## 0. 目的

* `.pptx` の **Speaker Notes** を **行ごとにSRT化**
* **スライド単位**で1本の音声をTTS生成（行ごとの音声は作らない）
* エンジンの**タイムスタンプAPI**が使える場合は行ごとの**開始・終了時刻**を取得／近似。なければ**文字数比**で按分。
* **LibreOffice headless**でPNG化を必須とし、**ffmpeg**で字幕（ソフト埋め込み or 焼き込み）まで行う
* すべてを**サブコマンド**で分割（ステップ実行）

---

## 1. 依存関係 / 前提

* 必須ツール: `soffice`（LibreOffice）, `ffmpeg`, `ffprobe`
* Python 3.10+ / ライブラリ: `python-pptx`, `requests`, `boto3`（Polly時）, `google-cloud-texttospeech`（GCP時）, `PyYAML`
* 外部サービス資格情報

  * Google: サービスアカウントJSON（`GOOGLE_APPLICATION_CREDENTIALS`）
  * Amazon Polly: 認証情報（プロファイル or 環境変数）
  * VOICEVOX: ローカルエンジン（`http://127.0.0.1:50021`）

---

## 2. データ構成（ディレクトリ）

```
project/
  slides.pptx
  config.yaml               # エンジン選択や字幕設定
  out/
    slides_png/             # export-png
      slide_001.png ...
    srt/                    # extract-srt（時刻は未確定 or 近似）
      slide_001.srt ...
    audio/                  # synth-audio（スライド単位のみ）
      slide_001.mp3 ...
    video/
      slide_001.mp4 ...
      final.mp4
    marks/                  # （任意）エンジンのタイムスタンプ生データ(JSON)
      slide_001.timepoints.json
```

---

## 3. 時間割り当て戦略（行ベースSRTをスライド音声に同期）

### 優先順位

1. **Google Cloud TTS（SSML `<mark>` → timepoints）**

   * ノート行ごとに `<mark name="LINE_001"/>` を挟み、返ってくる `timepoints` から各行の開始時刻を取得。
   * 終了時刻は「次の行の開始-微小ギャップ」または「音声全長」で決定。

2. **Amazon Polly（SpeechMarks）**

   * `speechmarks`（`sentence` or `word`）JSONから行境界の最初/最後の時刻を推定。
   * 日本語話者での対応可否は環境によるため、取得できない場合は 3) にフォールバック。

3. **VOICEVOX（タイムスタンプなし）／タイムスタンプ不可**

   * **文字数比按分**：

     ```
     slide_total = 音声全長(sec)
     L_i = 行iの可視文字数
     sumL = Σ L_i
     行iの長さ = max(minSeconds, (L_i / sumL) * slide_total - gapSeconds)
     ```
   * `minSeconds`、`gapSeconds` は設定ファイルで調整（例：1.2s, 0.1s）。

---

## 4. CLI インターフェース（ステップ実行）

### 共通

```
pptxflow [--config config.yaml] [--verbose] <command> [options]
```

### 4.1 `export-png` — PPTX→PNG（LibreOffice必須）

```
pptxflow export-png \
  --pptx slides.pptx \
  --out-dir out/slides_png \
  [--dpi 192] [--overwrite]
```

* `soffice --headless --convert-to png ...`
* 出力名を `slide_001.png` 連番へ正規化

### 4.2 `extract-srt` — ノート行→SRT（仮時刻 or 近似）

```
pptxflow extract-srt \
  --pptx slides.pptx \
  --out-dir out/srt \
  [--slide-range 1-] \
  [--timing placeholder|estimated] \
  [--cps 6.5] [--min-seconds 1.2]
```

* `timing=placeholder`：時刻は 00:00～ のダミー範囲（後工程で確定）
* `timing=estimated`：**文字数比**で**暫定**のStart/End付与（`synth-audio`後に`resolve-srt`で上書き可）

### 4.3 `synth-audio` — スライド単位TTS（エンジン選択）

```
pptxflow synth-audio \
  --pptx slides.pptx \
  --out-dir out/audio \
  --engine google|polly|voicevox \
  [--voice <engine-specific>] \
  [--speed 1.0] [--format mp3|wav] \
  [--marks-out out/marks] \
  [--parallel 4] [--retry 3]
```

* **Google**：`--engine google`

  * `--voice ja-JP-Standard-A` など
  * SSMLモードで `<mark name="LINE_xxx"/>` を文頭や適切な境界に挿入して合成
  * `timepoints` を `marks-out/slide_001.timepoints.json` に保存
* **Polly**：`--engine polly`

  * `--voice Mizuki` など
  * `speechmarks`（sentence/word）を有効化して JSON を `marks-out/` に保存（取得不可なら空）
* **VOICEVOX**：`--engine voicevox`

  * ローカルエンジン `/audio_query`→`/synthesis` で生成（タイムスタンプなし）

### 4.4 `resolve-srt` — SRTに正確な時刻を反映（スライド単位音声を基準）

```
pptxflow resolve-srt \
  --srt-dir out/srt \
  --audio-dir out/audio \
  --out-dir out/srt \
  --engine google|polly|voicevox \
  [--marks-dir out/marks] \
  [--min-seconds 1.2] [--gap-seconds 0.1]
```

* **google**：`timepoints` に基づいて行境界時刻を確定
* **polly**：`speechmarks` から行境界時刻を推定（なければ按分）
* **voicevox**：**文字数比按分**
* 最終的な `slide_XXX.srt` を上書き更新

### 4.5 `build-slide` — 1枚のスライドを動画化（字幕埋め込み or 焼き込み）

```
pptxflow build-slide \
  --image out/slides_png/slide_001.png \
  --audio out/audio/slide_001.mp3 \
  --srt out/srt/slide_001.srt \
  --out out/video/slide_001.mp4 \
  [--sub soft|burn] \
  [--font "/path/to/NotoSansJP-Regular.otf"]  # burn時
```

* **soft**（mov_text）例：
  `-c:s mov_text`（再生側でON/OFF可能、YouTubeの互換良）
* **burn**（フィルタで焼き付け）例：
  `-vf subtitles=slide_001.srt:fontsdir=...`

### 4.6 `concat` — 全スライドを連結

```
pptxflow concat \
  --video-dir out/video \
  --out out/video/final.mp4 \
  [--pattern "slide_*.mp4"]
```

### 4.7 `pipeline` — 一括（簡易）

```
pptxflow pipeline \
  --pptx slides.pptx \
  --out-dir out \
  --engine google|polly|voicevox \
  --voice <...> \
  [--timing-mode auto]         # auto=marksがあれば優先、なければ按分
  [--sub soft] [--burn-font ...]
```

* 実行順：`export-png → extract-srt(placeholder) → synth-audio → resolve-srt → build-slide(*) → concat`

---

## 5. 設定ファイル（例：`config.yaml`）

```yaml
pptx: "slides.pptx"
out_dir: "out"

engine:
  type: "google"             # or "polly" or "voicevox"
  # Google
  google_voice: "ja-JP-Standard-A"
  google_speed: 1.0
  # Polly
  polly_voice: "Mizuki"
  polly_speed: "1.0"
  # VOICEVOX
  voicevox_base_url: "http://127.0.0.1:50021"
  voicevox_speaker_id: 2
  voicevox_params:
    speedScale: 1.05

timing:
  mode: "auto"               # auto|marks|proportional
  min_seconds: 1.2
  gap_seconds: 0.1

subtitle:
  mode: "soft"               # soft|burn
  burn_font: "/path/to/NotoSansJP-Regular.otf"
```

---

## 6. 実行例（最小一連の手順）

```bash
# 1) PNG化
pptxflow export-png --pptx slides.pptx --out-dir out/slides_png

# 2) ノート→SRT（仮）
pptxflow extract-srt --pptx slides.pptx --out-dir out/srt --timing placeholder

# 3) スライドごと音声を生成（ここではGoogle例）
pptxflow synth-audio --pptx slides.pptx --out-dir out/audio \
  --engine google --voice ja-JP-Standard-A --marks-out out/marks

# 4) SRTを確定（Google timepoints優先、無ければ按分）
pptxflow resolve-srt --srt-dir out/srt --audio-dir out/audio \
  --engine google --marks-dir out/marks --min-seconds 1.2

# 5) スライド動画化（字幕ソフト埋め込み）
pptxflow build-slide --image out/slides_png/slide_001.png \
  --audio out/audio/slide_001.mp3 \
  --srt out/srt/slide_001.srt \
  --out out/video/slide_001.mp4 --sub soft

# 6) 連結
pptxflow concat --video-dir out/video --out out/video/final.mp4
```

---

## 7. エッジケース／ルール

* **空行**は無視。スペースのみの行も無視
* **極端に短い行**は `min_seconds` を適用
* **エンジンが時間情報を返さない**場合は**自動按分**
* **焼き込み**はフォント指定必須（日本語）
* ノート内の`<mark>`など特殊文字は必要に応じエスケープ（Google SSML時）

---

## 8. 品質／運用

* 1スライド内で**行タイミング誤差**±300ms以内（marks利用時は±150ms目標）
* ログ（APIレスポンス・尺・按分比率）は `out/logs/` に保存
* 機微情報（認証）は環境変数や`gcloud auth`/`aws configure`推奨
