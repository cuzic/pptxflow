# ステージ間 入出力整合性チェック

## 検証結果サマリー

| 接続 | 状態 | 問題 |
|------|------|------|
| export-png → build-slide | ✅ 整合 | - |
| extract-srt → resolve-srt | ✅ 整合 | - |
| synth-audio → resolve-srt | ⚠️ 注意 | 音声形式が固定的に記載されている |
| synth-audio → build-slide | ⚠️ 注意 | 音声形式の柔軟性が不明確 |
| resolve-srt → build-slide | ✅ 整合 | - |
| build-slide → concat | ✅ 整合 | - |
| pipeline 自動マッピング | ⚠️ 要明確化 | ディレクトリベース処理のロジック未記載 |

---

## 1. 詳細検証

### 1.1 export-png → build-slide

**export-png 出力:**
```
{out_dir}/slide_{num:03d}.png
例: out/slides_png/slide_001.png
```

**build-slide 入力:**
```
--image で個別ファイル指定
例: --image out/slides_png/slide_001.png
```

**判定:** ✅ **整合性あり**

**備考:**
- ファイル命名規則が一致
- build-slide は個別ファイル処理
- pipeline では全スライドを自動マッピングする必要あり

---

### 1.2 extract-srt → resolve-srt

**extract-srt 出力:**
```
{out_dir}/slide_{num:03d}.srt
例: out/srt/slide_001.srt
```

**resolve-srt 入力:**
```
{srt_dir}/slide_*.srt (ディレクトリ指定)
例: --srt-dir out/srt
```

**判定:** ✅ **整合性あり**

**備考:**
- resolve-srt はディレクトリベースで全SRTを処理
- ファイル命名規則が一致（glob パターンで取得可能）

---

### 1.3 synth-audio → resolve-srt

**synth-audio 出力:**
```
{out_dir}/slide_{num:03d}.{format}
例: out/audio/slide_001.mp3 または slide_001.wav
```

**resolve-srt 入力（stages-spec.md の記載）:**
```
{audio_dir}/slide_*.mp3
```

**判定:** ⚠️ **記載に不整合あり**

**問題点:**
1. stages-spec.md では「`slide_*.mp3`」と `.mp3` 固定で記載
2. しかし synth-audio は `--format mp3|wav` で形式を選択可能
3. wav で生成した場合、resolve-srt が読み込めないように見える

**実装上の対応が必要:**
- resolve-srt は音声形式を自動判定するか、設定ファイルから取得すべき
- または `{audio_dir}/slide_*.{format}` と記載すべき

---

### 1.4 synth-audio（marks）→ resolve-srt

**synth-audio 出力（タイムスタンプ）:**
```
{marks_out}/slide_{num:03d}.timepoints.json
例: out/marks/slide_001.timepoints.json
```

**resolve-srt 入力:**
```
{marks_dir}/slide_*.timepoints.json
例: --marks-dir out/marks
```

**判定:** ✅ **整合性あり**

**備考:**
- ファイル命名規則が一致
- Google/Polly のみ出力、VOICEVOX は null

---

### 1.5 synth-audio → build-slide

**synth-audio 出力:**
```
{out_dir}/slide_{num:03d}.{format}
```

**build-slide 入力:**
```
--audio で個別ファイル指定
```

**判定:** ⚠️ **形式の柔軟性が不明確**

**問題点:**
- build-slide が mp3/wav どちらでも受け入れるかが stages-spec.md に明記されていない
- ffmpeg は両方対応しているはずだが、ドキュメント上は不明

**推奨修正:**
- build-slide の入力仕様に「MP3/WAV 対応」を明記

---

### 1.6 resolve-srt → build-slide

**resolve-srt 出力:**
```
{out_dir}/slide_{num:03d}.srt (確定時刻)
例: out/srt/slide_001.srt
```

**build-slide 入力:**
```
--srt で個別ファイル指定
例: --srt out/srt/slide_001.srt
```

**判定:** ✅ **整合性あり**

---

### 1.7 build-slide → concat

**build-slide 出力:**
```
--out で指定（通常 {video_dir}/slide_{num:03d}.mp4）
例: out/video/slide_001.mp4
```

**concat 入力:**
```
{video_dir}/slide_*.mp4
例: --video-dir out/video --pattern "slide_*.mp4"
```

**判定:** ✅ **整合性あり**

**備考:**
- concat はディレクトリベースで全動画を処理
- ファイル命名規則が一致

---

## 2. ファイル命名規則の一貫性

### 2.1 全ステージ共通

| ファイル種別 | パターン | 一貫性 |
|------------|---------|--------|
| PNG | `slide_{num:03d}.png` | ✅ |
| SRT | `slide_{num:03d}.srt` | ✅ |
| 音声 | `slide_{num:03d}.{format}` | ✅ (format は mp3/wav) |
| タイムスタンプ | `slide_{num:03d}.timepoints.json` | ✅ |
| 動画 | `slide_{num:03d}.mp4` | ✅ |

**判定:** ✅ **一貫性あり**

**備考:**
- すべて `slide_{num:03d}` の形式
- ゼロパディング 3 桁統一
- 自然順ソート対応

---

## 3. pipeline での自動マッピング

### 3.1 現状の記載

stages-spec.md では各ステージが**個別ファイル指定**を前提としている：
- `build-slide --image ... --audio ... --srt ...`

しかし pipeline は**ディレクトリベース**で全スライドを自動処理する必要がある。

### 3.2 必要なロジック

**pipeline 内部で実装すべき処理:**

```python
# 疑似コード
def pipeline_build_slide():
    png_files = glob("out/slides_png/slide_*.png")
    audio_files = glob("out/audio/slide_*.*")  # mp3/wav 両対応
    srt_files = glob("out/srt/slide_*.srt")

    for png, audio, srt in zip(sorted(png_files), sorted(audio_files), sorted(srt_files)):
        # スライド番号の一致確認
        assert extract_num(png) == extract_num(audio) == extract_num(srt)

        # build-slide 呼び出し
        build_slide(image=png, audio=audio, srt=srt, out=...)
```

### 3.3 問題点

stages-spec.md には**この自動マッピングロジックが記載されていない**。

**影響:**
- 開発者が実装時に迷う可能性
- スライド番号の不整合が発生した場合のエラーハンドリングが不明

**推奨:**
- pipeline の動作フローに自動マッピングの詳細を追記

---

## 4. 音声形式の扱い

### 4.1 現状の問題

| ステージ | 記載 | 問題 |
|---------|------|------|
| synth-audio 出力 | `slide_{num:03d}.{format}` | 形式可変（mp3/wav） |
| resolve-srt 入力 | `slide_*.mp3` | `.mp3` 固定に見える ⚠️ |
| build-slide 入力 | 「音声ファイル」のみ | 対応形式不明 ⚠️ |

### 4.2 推奨修正

**resolve-srt の入力仕様を修正:**
```markdown
| 音声ファイル | `{audio_dir}/slide_*.{format}` | ✅ | TTS で生成した音声（MP3/WAV） |
```

**build-slide の入力仕様を修正:**
```markdown
| 音声ファイル | `--audio` で指定 | ✅ | TTS で生成した音声（MP3/WAV 対応） |
```

**config.yaml での整合性確保:**
```yaml
engine:
  common:
    format: "mp3"  # または "wav"

# この設定が全ステージで一貫して使用される
```

---

## 5. エラーケースの網羅性

### 5.1 ファイル不整合エラー

現状、以下のエラーケースが**記載されていない**：

1. **スライド番号の欠落**
   - 例: slide_001.png, slide_003.png が存在するが slide_002.png がない
   - pipeline や concat での挙動が不明

2. **ファイル形式の不一致**
   - 例: slide_001.mp3 と slide_002.wav が混在
   - resolve-srt や concat での挙動が不明

3. **タイムスタンプ不整合**
   - 例: slide_001.timepoints.json が存在しない
   - resolve-srt が marks モードで実行された場合のエラー

### 5.2 推奨追加

各ステージのエラーケースに以下を追加：

**resolve-srt:**
```markdown
| エラー | 原因 | 解決策 |
|-------|------|--------|
| `FileNotFoundError: slide_002.mp3` | スライド番号が連続していない | 全スライドを生成 |
| `FormatMismatchError` | mp3 と wav が混在 | 形式を統一 |
```

**concat:**
```markdown
| エラー | 原因 | 解決策 |
|-------|------|--------|
| `IncompleteSlideError` | スライド番号に欠損 | 全スライドを生成 |
| `FormatMismatchError` | 動画フォーマット不一致 | build-slide を同じ設定で再実行 |
```

---

## 6. 修正推奨事項

### 6.1 高優先度（整合性に影響）

1. **resolve-srt の入力仕様を修正**
   - `slide_*.mp3` → `slide_*.{format}` （MP3/WAV 対応を明記）

2. **build-slide の入力仕様に対応形式を明記**
   - 「音声ファイル（MP3/WAV 対応）」と追記

3. **pipeline の自動マッピングロジックを記載**
   - 7.4 動作フローに詳細を追加

### 6.2 中優先度（運用性向上）

4. **エラーケースの追加**
   - スライド番号欠落時のエラー
   - ファイル形式不一致時のエラー

5. **config.yaml での形式統一を明記**
   - `engine.common.format` が全ステージで一貫して使用されることを明記

### 6.3 低優先度（ドキュメント改善）

6. **依存関係グラフの拡充**
   - ファイル形式の依存関係も図示

7. **トラブルシューティングセクション追加**
   - よくある入出力不整合とその解決方法

---

## 7. 結論

### 7.1 全体的な評価

✅ **基本的な整合性は確保されている**
- ファイル命名規則は一貫
- 主要なデータフローは正しい

⚠️ **細部に改善の余地あり**
- 音声形式の扱いが不明確
- pipeline の自動マッピングロジックが未記載
- エラーケースの網羅性が不足

### 7.2 即座に修正すべき箇所

1. **stages-spec.md の修正**
   - resolve-srt 入力: `slide_*.mp3` → `slide_*.{format}`
   - build-slide 入力: 対応形式を明記

2. **config-spec.md との整合性確認**
   - `engine.common.format` の説明を強化

3. **pipeline の動作詳細を追加**
   - 自動マッピングロジック
   - エラーハンドリング

---

**検証日:** 2025-10-16
**検証者:** Claude Code
**ステータス:** ⚠️ 軽微な修正推奨
