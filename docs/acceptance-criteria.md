# pptxflow 受入条件（Gherkin）

各ステージの受入条件を Gherkin 方式で記載します。

---

## 目次

1. [export-png](#1-export-png)
2. [extract-srt](#2-extract-srt)
3. [synth-audio](#3-synth-audio)
4. [resolve-srt](#4-resolve-srt)
5. [build-slide](#5-build-slide)
6. [concat](#6-concat)
7. [pipeline](#7-pipeline)

---

## 1. export-png

### Feature: PPTX → PNG 変換

#### Scenario: 正常に PPTX ファイルを PNG に変換できる

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And PPTX ファイルには 10 スライドが含まれている
  And 出力ディレクトリ "out/slides_png" が存在しない
When export-png コマンドを実行する
  And パラメータ --pptx="slides.pptx" を指定する
  And パラメータ --out-dir="out/slides_png" を指定する
  And パラメータ --dpi=192 を指定する
Then 出力ディレクトリ "out/slides_png" が作成される
  And 10 個の PNG ファイルが生成される
  And ファイル名が "slide_001.png" から "slide_010.png" までである
  And 各ファイルのサイズが 0 バイトより大きい
  And 各ファイルが PNG 形式である（MIME タイプ: image/png）
  And メタデータファイル "out/logs/export_png.json" が作成される
  And メタデータにスライド数=10、dpi=192 が記録される
  And 終了コードが 0 である
```

#### Scenario: 既存のファイルが存在する場合、overwrite なしでエラー

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And 出力ディレクトリ "out/slides_png" が存在する
  And "out/slides_png/slide_001.png" が既に存在する
When export-png コマンドを実行する
  And パラメータ --pptx="slides.pptx" を指定する
  And パラメータ --out-dir="out/slides_png" を指定する
  And --overwrite フラグを指定しない
Then エラー "FileExistsError" が発生する
  And エラーメッセージに "Use --overwrite to replace them" が含まれる
  And 既存ファイルは変更されない
  And 終了コードが 1 である
```

#### Scenario: overwrite フラグで既存ファイルを上書き

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And 出力ディレクトリ "out/slides_png" が存在する
  And "out/slides_png/slide_001.png" が既に存在する
When export-png コマンドを実行する
  And パラメータ --pptx="slides.pptx" を指定する
  And パラメータ --out-dir="out/slides_png" を指定する
  And --overwrite フラグを指定する
Then 出力ディレクトリ内の既存ファイルが削除される
  And 新しい PNG ファイルが生成される
  And 終了コードが 0 である
```

#### Scenario: PPTX ファイルが存在しない場合エラー

```gherkin
Given PPTX ファイル "nonexistent.pptx" が存在しない
When export-png コマンドを実行する
  And パラメータ --pptx="nonexistent.pptx" を指定する
  And パラメータ --out-dir="out/slides_png" を指定する
Then エラー "FileNotFoundError" が発生する
  And エラーメッセージに "PPTX file not found: nonexistent.pptx" が含まれる
  And 終了コードが 1 である
```

#### Scenario: LibreOffice が未インストールの場合エラー

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And LibreOffice（soffice）がシステムにインストールされていない
When export-png コマンドを実行する
  And パラメータ --pptx="slides.pptx" を指定する
  And パラメータ --out-dir="out/slides_png" を指定する
Then エラー "ExternalToolError" が発生する
  And エラーメッセージに "soffice not found" が含まれる
  And エラーメッセージに "sudo apt-get install libreoffice" が含まれる
  And 終了コードが 1 である
```

#### Scenario: スライド範囲を指定して一部のスライドのみエクスポート

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And PPTX ファイルには 10 スライドが含まれている
When export-png コマンドを実行する
  And パラメータ --pptx="slides.pptx" を指定する
  And パラメータ --out-dir="out/slides_png" を指定する
  And パラメータ --slide-range="1-3,5" を指定する
Then 4 個の PNG ファイルが生成される
  And ファイル名が "slide_001.png", "slide_002.png", "slide_003.png", "slide_005.png" である
  And "slide_004.png" は存在しない
  And 終了コードが 0 である
```

---

## 2. extract-srt

### Feature: Speaker Notes → SRT 抽出

#### Scenario: Speaker Notes から SRT ファイルを抽出できる

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes に以下のテキストがある:
    """
    今日のプレゼンテーションでは
    新製品の概要をご紹介します
    まず機能面から説明いたします
    """
  And スライド 2 の Speaker Notes に以下のテキストがある:
    """
    次に価格について
    お話しいたします
    """
When extract-srt コマンドを実行する
  And パラメータ --pptx="slides.pptx" を指定する
  And パラメータ --out-dir="out/srt" を指定する
  And パラメータ --timing="placeholder" を指定する
Then 出力ディレクトリ "out/srt" が作成される
  And 2 個の SRT ファイルが生成される
  And "out/srt/slide_001.srt" が存在する
  And "out/srt/slide_001.srt" に 3 つの字幕エントリが含まれる
  And "out/srt/slide_002.srt" に 2 つの字幕エントリが含まれる
  And 各字幕エントリのタイムスタンプが "00:00:00,000 --> 00:00:01,000" である（placeholder モード）
  And 終了コードが 0 である
```

#### Scenario: placeholder モードで仮時刻を設定

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes に 3 行のテキストがある
When extract-srt コマンドを実行する
  And パラメータ --timing="placeholder" を指定する
Then "out/srt/slide_001.srt" の 1 番目の字幕エントリは:
    """
    1
    00:00:00,000 --> 00:00:01,000
    [テキスト内容]
    """
  And すべての字幕エントリが同じタイムスタンプである
```

#### Scenario: estimated モードで文字数按分の暫定時刻を設定

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes に 3 行のテキストがある:
    """
    短い行
    これは長い行でもっと多くの文字が含まれています
    中程度の行です
    """
When extract-srt コマンドを実行する
  And パラメータ --timing="estimated" を指定する
  And パラメータ --cps=6.5 を指定する
  And パラメータ --min-seconds=1.2 を指定する
Then "out/srt/slide_001.srt" の 1 番目の字幕エントリの開始時刻は "00:00:00,000" である
  And 1 番目の字幕エントリの終了時刻は "00:00:01,200" 以上である（最小時間保証）
  And 2 番目の字幕エントリの開始時刻は 1 番目の終了時刻より大きい
  And 2 番目の字幕エントリの長さは 1 番目より長い（文字数が多いため）
  And 終了コードが 0 である
```

#### Scenario: Speaker Notes が空の場合エラー

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And すべてのスライドの Speaker Notes が空である
When extract-srt コマンドを実行する
  And パラメータ --pptx="slides.pptx" を指定する
  And パラメータ --out-dir="out/srt" を指定する
Then エラー "NoNotesFoundError" が発生する
  And エラーメッセージに "No Speaker Notes found" が含まれる
  And エラーメッセージに "Add notes to slides before extracting" が含まれる
  And 終了コードが 1 である
```

#### Scenario: 空行と空白のみの行をフィルタリング

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes に以下のテキストがある:
    """
    有効な行1


    有効な行2
    """
  And 設定 srt.ignore_empty_lines=true
  And 設定 srt.ignore_whitespace_only=true
When extract-srt コマンドを実行する
Then "out/srt/slide_001.srt" に 2 つの字幕エントリのみが含まれる
  And 空行と空白のみの行は含まれない
```

#### Scenario: SSML 特殊文字をエスケープ

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes に "<break time='1s'> & \"test\"" というテキストがある
  And 設定 srt.escape_ssml=true
When extract-srt コマンドを実行する
Then "out/srt/slide_001.srt" のテキストが "&lt;break time='1s'&gt; &amp; &quot;test&quot;" である
  And SSML 特殊文字が正しくエスケープされている
```

---

## 3. synth-audio

### Feature: TTS 音声合成

#### Scenario: Google TTS で音声ファイルとタイムスタンプを生成できる

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes に 3 行のテキストがある
  And Google Cloud TTS の認証情報が設定されている
  And 設定 engine.type="google"
  And 設定 engine.google.voice="ja-JP-Neural2-B"
When synth-audio コマンドを実行する
  And パラメータ --pptx="slides.pptx" を指定する
  And パラメータ --out-dir="out/audio" を指定する
  And パラメータ --engine="google" を指定する
  And パラメータ --marks-out="out/marks" を指定する
Then "out/audio/slide_001.mp3" が生成される
  And ファイルサイズが 0 バイトより大きい
  And ファイルが有効な MP3 形式である
  And "out/marks/slide_001.timepoints.json" が生成される
  And timepoints.json に "engine": "google" が含まれる
  And timepoints.json に "duration_sec" フィールドが含まれる
  And timepoints.json に "timepoints" 配列が含まれる
  And timepoints 配列に 3 つの要素が含まれる（行数と一致）
  And 各 timepoint に "mark": "LINE_000", "LINE_001", "LINE_002" が含まれる
  And 各 timepoint に "time_sec" フィールドが含まれる
  And 終了コードが 0 である
```

#### Scenario: Amazon Polly で音声ファイルと SpeechMarks を生成できる

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes に 2 行のテキストがある
  And AWS 認証情報が設定されている
  And 設定 engine.type="polly"
  And 設定 engine.polly.voice_id="Mizuki"
When synth-audio コマンドを実行する
  And パラメータ --engine="polly" を指定する
  And パラメータ --marks-out="out/marks" を指定する
Then "out/audio/slide_001.mp3" が生成される
  And "out/marks/slide_001.timepoints.json" が生成される
  And timepoints.json に "engine": "polly" が含まれる
  And timepoints.json に "speech_marks" 配列が含まれる
  And speech_marks 配列に "type": "sentence" の要素が含まれる
  And 各 speech_mark に "time", "start", "end", "value" フィールドが含まれる
  And 終了コードが 0 である
```

#### Scenario: VOICEVOX で音声ファイルを生成できる（タイムスタンプなし）

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes にテキストがある
  And VOICEVOX Engine が http://127.0.0.1:50021 で起動している
  And 設定 engine.type="voicevox"
  And 設定 engine.voicevox.speaker_id=2
When synth-audio コマンドを実行する
  And パラメータ --engine="voicevox" を指定する
  And パラメータ --marks-out="out/marks" を指定する
Then "out/audio/slide_001.mp3" が生成される
  And ファイルが有効な MP3 形式である
  And "out/marks/slide_001.timepoints.json" が生成される
  And timepoints.json に "engine": "voicevox" が含まれる
  And timepoints.json に "timepoints": null が含まれる（タイムスタンプなし）
  And 終了コードが 0 である
```

#### Scenario: 並列処理で複数スライドを同時に音声合成

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And PPTX ファイルには 10 スライドが含まれている
  And 各スライドに Speaker Notes がある
  And 設定 engine.common.parallel=4
When synth-audio コマンドを実行する
  And パラメータ --parallel=4 を指定する
Then 10 個の音声ファイルが生成される
  And 処理時間が逐次実行より短い
  And すべてのファイルが正常に生成される
  And 終了コードが 0 である
```

#### Scenario: API エラー時にリトライして成功

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes にテキストがある
  And Google TTS API が一時的に利用不可能である
  And 2 回目の試行で API が正常に応答する
  And 設定 engine.common.retry=3
  And 設定 engine.common.retry_delay=1.0
  And 設定 engine.common.retry_backoff=2.0
When synth-audio コマンドを実行する
  And パラメータ --retry=3 を指定する
Then 1 回目の API 呼び出しが失敗する
  And 警告ログに "retrying in 1.0s" が含まれる
  And 2 回目の API 呼び出しが成功する
  And "out/audio/slide_001.mp3" が生成される
  And 終了コードが 0 である
```

#### Scenario: Google TTS 認証エラー

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And 環境変数 GOOGLE_APPLICATION_CREDENTIALS が設定されていない
  And 設定 engine.type="google"
When synth-audio コマンドを実行する
  And パラメータ --engine="google" を指定する
Then エラー "GoogleAuthError" が発生する
  And エラーメッセージに "Google TTS authentication failed" が含まれる
  And エラーメッセージに "Set GOOGLE_APPLICATION_CREDENTIALS" が含まれる
  And 終了コードが 1 である
```

#### Scenario: VOICEVOX 接続エラー

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And VOICEVOX Engine が起動していない
  And 設定 engine.type="voicevox"
  And 設定 engine.voicevox.base_url="http://127.0.0.1:50021"
When synth-audio コマンドを実行する
  And パラメータ --engine="voicevox" を指定する
Then エラー "VoicevoxConnectionError" が発生する
  And エラーメッセージに "Cannot connect to VOICEVOX" が含まれる
  And エラーメッセージに "docker run -p 50021:50021 voicevox/voicevox_engine" が含まれる
  And 終了コードが 1 である
```

#### Scenario: リトライ上限に達して失敗

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 1 の Speaker Notes にテキストがある
  And Google TTS API が常に利用不可能である
  And 設定 engine.common.retry=3
When synth-audio コマンドを実行する
Then 4 回の API 呼び出しが実行される（初回 + 3 回リトライ）
  And エラー "TTSEngineError" が発生する
  And エラーメッセージに "failed after 4 attempts" が含まれる
  And 終了コードが 1 である
```

---

## 4. resolve-srt

### Feature: SRT タイミング確定

#### Scenario: Google TTS のタイムスタンプから SRT の時刻を確定できる（marks モード）

```gherkin
Given SRT ファイル "out/srt/slide_001.srt" が存在する
  And slide_001.srt に 3 つの字幕エントリがある（仮時刻）
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And 音声の長さが 15.3 秒である
  And タイムスタンプファイル "out/marks/slide_001.timepoints.json" が存在する
  And timepoints.json に以下のタイムスタンプがある:
    """
    [
      {"mark": "LINE_000", "time_sec": 0.0},
      {"mark": "LINE_001", "time_sec": 3.5},
      {"mark": "LINE_002", "time_sec": 8.2}
    ]
    """
  And 設定 timing.mode="auto"
  And 設定 timing.gap_seconds=0.1
When resolve-srt コマンドを実行する
  And パラメータ --srt-dir="out/srt" を指定する
  And パラメータ --audio-dir="out/audio" を指定する
  And パラメータ --engine="google" を指定する
  And パラメータ --marks-dir="out/marks" を指定する
Then "out/srt/slide_001.srt" が更新される
  And 1 番目の字幕エントリの開始時刻が "00:00:00,000" である
  And 1 番目の字幕エントリの終了時刻が "00:00:03,400" である（3.5 - 0.1）
  And 2 番目の字幕エントリの開始時刻が "00:00:03,500" である
  And 2 番目の字幕エントリの終了時刻が "00:00:08,100" である（8.2 - 0.1）
  And 3 番目の字幕エントリの開始時刻が "00:00:08,200" である
  And 3 番目の字幕エントリの終了時刻が "00:00:15,300" である（音声の終わり）
  And 終了コードが 0 である
```

#### Scenario: VOICEVOX で文字数按分により SRT の時刻を確定できる（proportional モード）

```gherkin
Given SRT ファイル "out/srt/slide_001.srt" が存在する
  And slide_001.srt に以下の 3 つの字幕エントリがある:
    """
    1: "短い" (2 文字)
    2: "これは長いテキストです" (11 文字)
    3: "中程度" (4 文字)
    """
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And 音声の長さが 17.0 秒である
  And タイムスタンプファイルが存在しない（VOICEVOX）
  And 設定 timing.mode="auto"
  And 設定 timing.min_seconds=1.2
  And 設定 timing.gap_seconds=0.1
When resolve-srt コマンドを実行する
  And パラメータ --engine="voicevox" を指定する
Then "out/srt/slide_001.srt" が更新される
  And 1 番目の字幕エントリの長さが (17 * 2/17) ≈ 2.0 秒である
  And 2 番目の字幕エントリの長さが (17 * 11/17) ≈ 11.0 秒である（最も長い）
  And 3 番目の字幕エントリの長さが (17 * 4/17) ≈ 4.0 秒である
  And 3 番目の字幕エントリの終了時刻が 17.0 秒である（音声の終わり）
  And 各字幕エントリの間に 0.1 秒のギャップがある
  And 終了コードが 0 である
```

#### Scenario: 最小時間制約が適用される

```gherkin
Given SRT ファイル "out/srt/slide_001.srt" が存在する
  And slide_001.srt に "短" (1 文字) という字幕エントリがある
  And 音声の長さが 10.0 秒である
  And 設定 timing.min_seconds=1.5
When resolve-srt コマンドを実行する（proportional モード）
Then 字幕エントリの長さが 1.5 秒以上である
  And 最小時間制約が適用される
```

#### Scenario: 音声ファイルが存在しない場合エラー

```gherkin
Given SRT ファイル "out/srt/slide_001.srt" が存在する
  And 音声ファイル "out/audio/slide_001.mp3" が存在しない
When resolve-srt コマンドを実行する
  And パラメータ --srt-dir="out/srt" を指定する
  And パラメータ --audio-dir="out/audio" を指定する
Then エラー "FileNotFoundError" が発生する
  And エラーメッセージに "audio/slide_001" が含まれる
  And エラーメッセージに "synth-audio を先に実行" が含まれる（日本語メッセージの場合）
  And 終了コードが 1 である
```

#### Scenario: スライド番号に欠損がある場合の警告

```gherkin
Given SRT ファイル "out/srt/slide_001.srt" が存在する
  And SRT ファイル "out/srt/slide_003.srt" が存在する
  And SRT ファイル "out/srt/slide_002.srt" が存在しない
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And 音声ファイル "out/audio/slide_003.mp3" が存在する
  And 音声ファイル "out/audio/slide_002.mp3" が存在しない
When resolve-srt コマンドを実行する
Then slide_001.srt と slide_003.srt のみが処理される
  And 警告ログに "Slide 2: Audio file not found" が含まれる
  And 終了コードが 0 である（一部成功）
```

#### Scenario: 時刻調整（offset/stretch）を適用

```gherkin
Given SRT ファイル "out/srt/slide_001.srt" が存在する（確定時刻）
  And 1 番目の字幕エントリの時刻が 0.0 - 3.0 秒である
  And 2 番目の字幕エントリの時刻が 3.1 - 6.0 秒である
  And 設定 timing.adjustment.enable=true
  And 設定 timing.adjustment.offset=0.5
  And 設定 timing.adjustment.stretch=1.2
When resolve-srt コマンドを実行する
Then 1 番目の字幕エントリの時刻が (0.0 * 1.2 + 0.5) - (3.0 * 1.2 + 0.5) = 0.5 - 4.1 秒である
  And 2 番目の字幕エントリの時刻が (3.1 * 1.2 + 0.5) - (6.0 * 1.2 + 0.5) = 4.22 - 7.7 秒である
  And offset と stretch が正しく適用される
```

---

## 5. build-slide

### Feature: スライド動画生成

#### Scenario: ソフト字幕モードでスライド動画を生成できる

```gherkin
Given PNG ファイル "out/slides_png/slide_001.png" が存在する
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And 音声の長さが 15.0 秒である
  And SRT ファイル "out/srt/slide_001.srt" が存在する（確定時刻）
  And 設定 subtitle.mode="soft"
  And 設定 video.video_codec="libx264"
  And 設定 video.preset="medium"
  And 設定 video.crf=23
When build-slide コマンドを実行する
  And パラメータ --image="out/slides_png/slide_001.png" を指定する
  And パラメータ --audio="out/audio/slide_001.mp3" を指定する
  And パラメータ --srt="out/srt/slide_001.srt" を指定する
  And パラメータ --out="out/video/slide_001.mp4" を指定する
  And パラメータ --sub="soft" を指定する
Then "out/video/slide_001.mp4" が生成される
  And ファイルサイズが 0 バイトより大きい
  And ffprobe で動画情報を確認できる
  And 動画ストリームが 1 つ存在する
  And 音声ストリームが 1 つ存在する
  And 字幕ストリームが 1 つ存在する
  And 字幕コーデックが "mov_text" である
  And 動画の長さが 15.0 秒である（音声と一致）
  And 動画コーデックが "h264" である
  And 終了コードが 0 である
```

#### Scenario: 焼き込み字幕モードでスライド動画を生成できる

```gherkin
Given PNG ファイル "out/slides_png/slide_001.png" が存在する
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And SRT ファイル "out/srt/slide_001.srt" が存在する
  And フォントファイル "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc" が存在する
  And 設定 subtitle.mode="burn"
  And 設定 subtitle.burn.font="/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
  And 設定 subtitle.burn.font_size=24
When build-slide コマンドを実行する
  And パラメータ --sub="burn" を指定する
  And パラメータ --font="/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc" を指定する
Then "out/video/slide_001.mp4" が生成される
  And 動画ストリームが 1 つ存在する
  And 音声ストリームが 1 つ存在する
  And 字幕ストリームが 0 個である（焼き込みのため）
  And 動画を再生すると字幕が映像に焼き込まれている
  And 終了コードが 0 である
```

#### Scenario: PNG ファイルが存在しない場合エラー

```gherkin
Given PNG ファイル "out/slides_png/slide_001.png" が存在しない
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And SRT ファイル "out/srt/slide_001.srt" が存在する
When build-slide コマンドを実行する
  And パラメータ --image="out/slides_png/slide_001.png" を指定する
  And パラメータ --audio="out/audio/slide_001.mp3" を指定する
  And パラメータ --srt="out/srt/slide_001.srt" を指定する
  And パラメータ --out="out/video/slide_001.mp4" を指定する
Then エラー "FileNotFoundError" が発生する
  And エラーメッセージに "Image not found: out/slides_png/slide_001.png" が含まれる
  And 終了コードが 1 である
```

#### Scenario: FFmpeg が libx264 をサポートしていない場合エラー

```gherkin
Given PNG ファイル "out/slides_png/slide_001.png" が存在する
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And SRT ファイル "out/srt/slide_001.srt" が存在する
  And FFmpeg が libx264 をサポートしていない
  And 設定 video.video_codec="libx264"
When build-slide コマンドを実行する
Then エラー "FFmpegError" が発生する
  And エラーメッセージに "Unknown encoder 'libx264'" が含まれる
  And エラーメッセージに "ppa から再インストール" が推奨される（日本語メッセージの場合）
  And 終了コードが 1 である
```

#### Scenario: 焼き込みモードでフォントが見つからない場合エラー

```gherkin
Given PNG ファイル "out/slides_png/slide_001.png" が存在する
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And SRT ファイル "out/srt/slide_001.srt" が存在する
  And フォントファイル "/path/to/nonexistent.ttf" が存在しない
When build-slide コマンドを実行する
  And パラメータ --sub="burn" を指定する
  And パラメータ --font="/path/to/nonexistent.ttf" を指定する
Then エラー "SubtitleError" が発生する
  And エラーメッセージに "Font not found" が含まれる
  And 終了コードが 1 である
```

#### Scenario: 出力ファイルの検証で異常を検出

```gherkin
Given PNG ファイル "out/slides_png/slide_001.png" が存在する
  And 音声ファイル "out/audio/slide_001.mp3" が存在する
  And SRT ファイル "out/srt/slide_001.srt" が存在する
When build-slide コマンドを実行する
  And FFmpeg がエラーなく終了する
  And 出力ファイルのサイズが 512 バイトである（異常に小さい）
Then エラー "ValueError" が発生する
  And エラーメッセージに "Output video too small" が含まれる
  And エラーメッセージに "Encoding may have failed" が含まれる
  And 終了コードが 1 である
```

---

## 6. concat

### Feature: 動画連結

#### Scenario: 複数のスライド動画を連結して最終動画を生成できる

```gherkin
Given 動画ファイル "out/video/slide_001.mp4" が存在する（長さ: 10.0 秒）
  And 動画ファイル "out/video/slide_002.mp4" が存在する（長さ: 15.0 秒）
  And 動画ファイル "out/video/slide_003.mp4" が存在する（長さ: 12.0 秒）
  And すべての動画が同じコーデック・解像度・フレームレートである
  And 設定 concat.method="demuxer"
  And 設定 concat.sort="natural"
When concat コマンドを実行する
  And パラメータ --video-dir="out/video" を指定する
  And パラメータ --out="out/video/final.mp4" を指定する
Then "out/video/final.mp4" が生成される
  And ファイルサイズが 0 バイトより大きい
  And 動画の長さが 37.0 秒である（10.0 + 15.0 + 12.0）
  And 動画を再生すると 3 つのスライドが順番に表示される
  And 再エンコードされていない（ストリームコピー）
  And 終了コードが 0 である
```

#### Scenario: 自然順ソートで正しい順番に連結

```gherkin
Given 動画ファイル "out/video/slide_001.mp4" が存在する
  And 動画ファイル "out/video/slide_002.mp4" が存在する
  And 動画ファイル "out/video/slide_010.mp4" が存在する
  And ファイルが作成順序では slide_010, slide_001, slide_002 である
  And 設定 concat.sort="natural"
When concat コマンドを実行する
Then 連結順序が slide_001, slide_002, slide_010 である（自然順）
  And アルファベット順（slide_001, slide_002, slide_010）と一致する
  And 終了コードが 0 である
```

#### Scenario: パターンマッチングで一部のファイルのみを連結

```gherkin
Given 動画ファイル "out/video/slide_001.mp4" が存在する
  And 動画ファイル "out/video/slide_002.mp4" が存在する
  And 動画ファイル "out/video/slide_003.mp4" が存在する
  And 動画ファイル "out/video/other.mp4" が存在する
When concat コマンドを実行する
  And パラメータ --video-dir="out/video" を指定する
  And パラメータ --out="out/video/final.mp4" を指定する
  And パラメータ --pattern="slide_*.mp4" を指定する
Then "slide_001.mp4", "slide_002.mp4", "slide_003.mp4" のみが連結される
  And "other.mp4" は含まれない
  And 終了コードが 0 である
```

#### Scenario: 動画ファイルが存在しない場合エラー

```gherkin
Given 出力ディレクトリ "out/video" が存在する
  And ディレクトリ内に動画ファイルが 1 つも存在しない
When concat コマンドを実行する
  And パラメータ --video-dir="out/video" を指定する
  And パラメータ --out="out/video/final.mp4" を指定する
Then エラー "FileNotFoundError" が発生する
  And エラーメッセージに "No video files found" が含まれる
  And 終了コードが 1 である
```

#### Scenario: スライド番号に欠損がある場合の警告

```gherkin
Given 動画ファイル "out/video/slide_001.mp4" が存在する
  And 動画ファイル "out/video/slide_003.mp4" が存在する
  And 動画ファイル "out/video/slide_002.mp4" が存在しない
When concat コマンドを実行する
Then 警告ログに "IncompleteSlideError" または "スライド番号に欠損" が含まれる
  And 存在するファイル（slide_001, slide_003）のみで連結が試行される
  And ユーザーに欠損の確認を促す
```

#### Scenario: 動画フォーマットが不一致の場合エラー

```gherkin
Given 動画ファイル "out/video/slide_001.mp4" が存在する（解像度: 1920x1080）
  And 動画ファイル "out/video/slide_002.mp4" が存在する（解像度: 1280x720）
  And 設定 concat.method="demuxer"（ストリームコピー）
When concat コマンドを実行する
Then エラー "FFmpegError" が発生する
  And エラーメッセージに "Invalid data found" または "フォーマット不一致" が含まれる
  And エラーメッセージに "全動画を同じ設定で生成" が推奨される
  And 終了コードが 1 である
```

#### Scenario: 更新日時順でソート

```gherkin
Given 動画ファイル "out/video/slide_001.mp4" が存在する（作成: 10:00）
  And 動画ファイル "out/video/slide_002.mp4" が存在する（作成: 9:00）
  And 動画ファイル "out/video/slide_003.mp4" が存在する（作成: 11:00）
  And 設定 concat.sort="mtime"
When concat コマンドを実行する
  And パラメータ --sort="mtime" を指定する
Then 連結順序が slide_002, slide_001, slide_003 である（時刻順）
  And 終了コードが 0 である
```

---

## 7. pipeline

### Feature: パイプライン一括実行

#### Scenario: PPTX から最終動画まで一括で生成できる

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And PPTX ファイルには 3 スライドが含まれている
  And 各スライドに Speaker Notes がある
  And 設定ファイル "config.yaml" が存在する
  And config.yaml に以下の設定がある:
    """
    pptx: "slides.pptx"
    out_dir: "out"
    engine:
      type: "google"
      google:
        voice: "ja-JP-Neural2-B"
    """
  And Google Cloud TTS の認証情報が設定されている
When pipeline コマンドを実行する
  And パラメータ --config="config.yaml" を指定する
Then 以下のディレクトリが作成される:
    """
    out/slides_png/
    out/srt/
    out/audio/
    out/marks/
    out/video/
    out/logs/
    """
  And Stage 1: export-png が実行される
  And "out/slides_png/slide_001.png" から "slide_003.png" が生成される
  And Stage 2: extract-srt が実行される
  And "out/srt/slide_001.srt" から "slide_003.srt" が生成される
  And Stage 3: synth-audio が実行される
  And "out/audio/slide_001.mp3" から "slide_003.mp3" が生成される
  And "out/marks/slide_001.timepoints.json" から "slide_003.timepoints.json" が生成される
  And Stage 4: resolve-srt が実行される
  And "out/srt/slide_001.srt" から "slide_003.srt" の時刻が確定される
  And Stage 5: build-slide が実行される
  And "out/video/slide_001.mp4" から "slide_003.mp4" が生成される
  And Stage 6: concat が実行される
  And "out/video/final.mp4" が生成される
  And 最終動画の長さが 3 スライド分の合計である
  And ログに "Pipeline completed successfully!" が含まれる
  And ログに "Final video: out/video/final.mp4" が含まれる
  And 終了コードが 0 である
```

#### Scenario: CLI 引数で設定をオーバーライド

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And 設定ファイル "config.yaml" に以下の設定がある:
    """
    pptx: "default.pptx"
    engine:
      type: "voicevox"
    """
When pipeline コマンドを実行する
  And パラメータ --config="config.yaml" を指定する
  And パラメータ --pptx="slides.pptx" を指定する（オーバーライド）
  And パラメータ --engine="google" を指定する（オーバーライド）
Then 実際の入力ファイルは "slides.pptx" である
  And 実際の TTS エンジンは "google" である
  And 設定ファイルの値が CLI 引数でオーバーライドされる
  And 終了コードが 0 である
```

#### Scenario: プロファイルを適用して高品質モードで実行

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And 設定ファイル "config.yaml" に以下のプロファイルがある:
    """
    profiles:
      youtube:
        export:
          dpi: 192
        video:
          preset: "slow"
          crf: 18
    """
When pipeline コマンドを実行する
  And パラメータ --config="config.yaml" を指定する
  And パラメータ --profile="youtube" を指定する
Then export-png が dpi=192 で実行される
  And build-slide が preset="slow", crf=18 で実行される
  And 高品質な動画が生成される
  And 終了コードが 0 である
```

#### Scenario: 特定のステージをスキップ

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And "out/slides_png/slide_001.png" が既に存在する（前回実行済み）
  And "out/srt/slide_001.srt" が既に存在する（前回実行済み）
When pipeline コマンドを実行する
  And パラメータ --skip-stages="export-png,extract-srt" を指定する
Then Stage 1 (export-png) がスキップされる
  And Stage 2 (extract-srt) がスキップされる
  And Stage 3 (synth-audio) から実行が開始される
  And 既存の PNG と SRT が使用される
  And 終了コードが 0 である
```

#### Scenario: 途中のステージでエラーが発生した場合、後続をスキップ

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And Google TTS の認証情報が設定されていない
  And 設定 advanced.stop_on_error=true
When pipeline コマンドを実行する
Then Stage 1 (export-png) が成功する
  And Stage 2 (extract-srt) が成功する
  And Stage 3 (synth-audio) で GoogleAuthError が発生する
  And パイプラインが停止する
  And Stage 4-6 は実行されない
  And エラーログに "Pipeline failed" が含まれる
  And 終了コードが 1 である
```

#### Scenario: エラーが発生しても続行する（stop_on_error=false）

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And スライド 2 の音声合成が失敗する（一時的なエラー）
  And 設定 advanced.stop_on_error=false
  And 設定 advanced.max_errors=5
When pipeline コマンドを実行する
Then Stage 3 (synth-audio) でスライド 2 がエラーになる
  And 警告ログに "Slide 2 failed" が含まれる
  And Stage 4-6 は続行される
  And スライド 1 と 3 のみで動画が生成される
  And 最終動画にはスライド 1 と 3 のみが含まれる
  And 終了コードが 0 である（一部成功）
```

#### Scenario: ファイルマッピングエラー（PNG/音声/SRT の番号不一致）

```gherkin
Given "out/slides_png/slide_001.png" が存在する
  And "out/slides_png/slide_002.png" が存在する
  And "out/audio/slide_001.mp3" が存在する
  And "out/audio/slide_002.mp3" が存在しない（欠損）
  And "out/srt/slide_001.srt" が存在する
  And "out/srt/slide_002.srt" が存在する
When pipeline コマンドを実行する
  And Stage 5 (build-slide) に到達する
Then ファイルマッピング時に slide_002 の音声ファイルが見つからない
  And 警告ログに "Slide 2: Audio file not found" が含まれる
  And スライド 1 のみで動画が生成される
  And スライド 2 はスキップされる
```

#### Scenario: 設定ファイルのバリデーションエラー

```gherkin
Given 設定ファイル "config.yaml" が存在する
  And config.yaml に以下の不正な設定がある:
    """
    pptx: ""
    engine:
      type: "unknown_engine"
    """
When pipeline コマンドを実行する
  And パラメータ --config="config.yaml" を指定する
Then 設定ファイルのバリデーションが失敗する
  And エラー "ConfigError" が発生する
  And エラーメッセージに "pptx is required" が含まれる
  And エラーメッセージに "Unknown engine type: unknown_engine" が含まれる
  And どのステージも実行されない
  And 終了コードが 1 である
```

#### Scenario: 並列処理でビルド時間を短縮

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And PPTX ファイルには 10 スライドが含まれている
  And 設定 engine.common.parallel=4
  And 設定 pipeline.stage_overrides.build-slide.parallel=4
When pipeline コマンドを実行する
Then Stage 3 (synth-audio) が並列処理（4 並列）で実行される
  And Stage 5 (build-slide) が並列処理（4 並列）で実行される
  And 処理時間が逐次実行より短い
  And すべてのスライドが正常に処理される
  And 終了コードが 0 である
```

---

## 8. 共通の非機能要件

### Feature: ロギング

#### Scenario: 詳細ログを出力できる

```gherkin
Given 任意のステージを実行する
When --verbose フラグを指定する
Then ログレベルが DEBUG になる
  And 詳細なデバッグ情報が標準出力に表示される
  And 実行した外部コマンドが表示される
  And 処理中のファイル名が表示される
```

#### Scenario: ログをファイルに保存

```gherkin
Given 任意のステージを実行する
  And 設定 logging.file.enable=true
  And 設定 logging.file.path="out/logs/pptxflow.log"
When ステージを実行する
Then ログファイル "out/logs/pptxflow.log" が作成される
  And ログファイルに実行履歴が記録される
  And ログファイルが JSON Lines 形式である（structlog）
```

### Feature: エラーメッセージ

#### Scenario: エラーメッセージが分かりやすい

```gherkin
Given 任意のステージでエラーが発生する
When エラーが発生する
Then エラーメッセージに原因が明記される
  And エラーメッセージに解決策が提示される
  And スタックトレースが適切に表示される（--verbose 時）
```

### Feature: パフォーマンス

#### Scenario: キャッシュで処理を高速化

```gherkin
Given PPTX ファイル "slides.pptx" が存在する
  And 設定 cache.enable=true
  And 設定 cache.cache_png=true
  And 設定 cache.cache_audio=true
When 1 回目の pipeline を実行する
Then すべてのステージが実行される
  And PNG と音声がキャッシュに保存される
When 2 回目の pipeline を実行する
  And PPTX ファイルが変更されていない
Then キャッシュが使用される
  And export-png と synth-audio が高速化される
```

---

**ドキュメントバージョン:** 1.0
**最終更新日:** 2025-10-16
**関連ドキュメント:** [stages-spec.md](stages-spec.md), [stage-processing.md](stage-processing.md)
