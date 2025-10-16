# list-stage-tasks

ステージごとのタスク一覧を詳細に表示します。GitHub issue作成前のレビューに使用します。

## 使用方法

```bash
/list-stage-tasks              # 全ステージのタスク表示
/list-stage-tasks 1            # Stage 1のみ
/list-stage-tasks 3            # Stage 3のみ
/list-stage-tasks phase-0      # Phase 0のみ
/list-stage-tasks phase-2      # Phase 2のみ
```

---

# 指示内容

あなたは pptxflow プロジェクトのタスクを整理して表示する専門家です。以下の手順で作業してください。

## 📋 前提情報

以下のドキュメントを参照してタスクを抽出してください：
- `docs/stage-processing.md` - 各ステージの詳細処理フロー
- `docs/architecture.md` - システムアーキテクチャ
- `docs/technical-stack.md` - 技術スタック

## 🎯 タスク一覧の構造

### Phase 0: 基盤レイヤー
- 依存関係: なし
- 並行開発: Stage 1, 2と並行可能
- 推定工数: 2-3日
- 優先度: 最高（すべてのステージの基盤）

**タスク:**
1. Pydantic設定モデルの実装
2. YAML設定ファイル読み込み
3. CLI引数オーバーライド機能
4. 設定バリデーション
5. プロファイル機能
6. ユーティリティ関数
   - ファイル名パース（`extract_slide_number`）
   - 自然順ソート
   - timedelta ↔ seconds 変換
   - 文字数カウント
7. カスタム例外クラス
   - ExternalToolError
   - TTSEngineError
   - FFmpegError
   - ConfigError

### Stage 1: export-png
- 依存関係: Phase 0
- 並行開発: Stage 2と並行可能
- 推定工数: 3-4日
- 優先度: 高

**タスク:**
1. 入力検証機能
2. LibreOfficeコマンド構築
3. LibreOffice実行とエラーハンドリング
4. ファイル名正規化
5. スライド範囲フィルタリング
6. キャッシュ機能（diskcache）
7. 進捗表示（tqdm）
8. 統合テスト

### Stage 2: extract-srt
- 依存関係: Phase 0
- 並行開発: Stage 1と並行可能
- 推定工数: 2-3日
- 優先度: 高

**タスク:**
1. Speaker Notes読み取り（python-pptx）
2. テキスト前処理
3. 行分割
4. Subtitleオブジェクト生成（srt）
5. タイミング設定
6. SRTファイル書き込み
7. エラーハンドリング

### Stage 3: synth-audio（MVP核心）
- 依存関係: Stage 2
- 並行開発: 不可
- 推定工数: 4-5日
- 優先度: 最高（MVP核心）

**タスク:**
1. TTSEngine抽象基底クラス設計
2. TTSEngineFactory実装
3. NijiVoiceEngine - API認証
4. NijiVoiceEngine - 音声合成
5. NijiVoiceEngine - タイムスタンプ取得
6. NijiVoiceEngine - エラーハンドリング
7. リトライ機能（tenacity）
8. 並列処理（ThreadPoolExecutor）
9. 進捗表示（tqdm）
10. タイムスタンプファイル保存
11. 単体テスト（APIモック）
12. 統合テスト（実際のAPI）

### Stage 4: resolve-srt
- 依存関係: Stage 2, 3
- 並行開発: 不可
- 推定工数: 3-4日
- 優先度: 高

**タスク:**
1. ファイルペア検出
2. SRTパース（srt.parse）
3. 音声長取得（ffmpeg-python）
4. MarksBasedResolver実装
5. ProportionalResolver実装
6. タイミング解決戦略の選択
7. 時刻調整
8. SRT上書き
9. 進捗表示（tqdm）
10. エラーハンドリング

### Stage 5: build-slide
- 依存関係: Stage 1, 3, 4
- 並行開発: Stage 6と並行可能
- 推定工数: 3-4日
- 優先度: 中

**タスク:**
1. 入力検証
2. FFmpegコマンド構築（ソフト字幕）
3. FFmpegコマンド構築（焼き込み字幕）
4. FFmpeg実行
5. 出力検証（ffmpeg-python）
6. 並列処理
7. 進捗表示（tqdm）
8. 統合テスト

### Stage 6: concat
- 依存関係: Stage 5
- 並行開発: Stage 5完了後は不可
- 推定工数: 2-3日
- 優先度: 中

**タスク:**
1. 動画ファイル収集・ソート
2. ファイルリスト生成
3. concat demuxer実行
4. バッチ連結（more-itertools）
5. トランジション付き連結（オプション）
6. エラーハンドリング
7. 統合テスト

### Pipeline: 全体統合
- 依存関係: 全ステージ
- 並行開発: 不可
- 推定工数: 3-4日
- 優先度: 高

**タスク:**
1. 設定読み込みとバリデーション
2. ディレクトリ準備
3. ステージ順次実行ロジック
4. エラーハンドリング
5. スキップ機能
6. ログとメタデータ保存
7. build-slide一括実行
8. ファイルペア検出
9. E2Eテスト

## 📊 出力フォーマット

以下の形式でタスクを表示してください：

```markdown
# pptxflow タスク一覧

## 📈 全体サマリー
- **総タスク数**: X個
- **推定総工数**: X-Y週間
- **優先フェーズ**: Phase 0 → Phase 1 → Phase 2（MVP核心）

## 🔄 依存関係グラフ
```
Phase 0 (基盤)
  ├─→ Stage 1 (export-png) ─┐
  └─→ Stage 2 (extract-srt) ├─→ Stage 3 (synth-audio) → Stage 4 (resolve-srt) ─┐
                              └────────────────────────────────────────────────┘
                                                                                ├─→ Stage 5 (build-slide)
                                                                                │
                                                                                └─→ Stage 6 (concat) → Pipeline
```

## 📋 Phase 0: 基盤レイヤー

**期間**: 2-3日 | **優先度**: 🔴 最高 | **並行開発**: ✅ 可能

### タスク一覧
1. **Pydantic設定モデルの実装**
   - 説明: [詳細]
   - テスト: 単体テスト、カバレッジ95%
   - 工数: 4-6時間

2. **YAML設定ファイル読み込み**
   - 説明: [詳細]
   - テスト: 単体テスト
   - 工数: 2-3時間

[... 続く ...]

## 📋 Stage 1: export-png

**期間**: 3-4日 | **優先度**: 🟡 高 | **依存**: Phase 0 | **並行開発**: ✅ Stage 2と可能

### タスク一覧
[...]

---

## 🏷️ ラベルとマイルストーン

### ラベル定義
- `phase-0` - 基盤レイヤー
- `phase-1` - Stage 1,2
- `phase-2` - Stage 3（にじボイス）
- `phase-3` - Stage 4
- `phase-4` - Stage 5,6
- `phase-5` - Pipeline統合
- `priority-critical` - MVP核心タスク
- `priority-high` - 重要タスク
- `priority-medium` - 通常タスク
- `tdd` - TDD対象タスク
- `mvp` - MVP必須機能

### マイルストーン定義
1. **Milestone 1: 基盤完成** (1週目終了)
   - Phase 0完了
   - カバレッジ90%

2. **Milestone 2: 基本ステージ** (2週目終了)
   - Stage 1, 2完了
   - カバレッジ85%

3. **Milestone 3: TTS統合** (3-4週目終了)
   - Stage 3, 4完了（にじボイス統合）
   - カバレッジ90%

4. **Milestone 4: 動画生成** (5週目終了)
   - Stage 5, 6完了
   - カバレッジ85%

5. **Milestone 5: MVP完成** (6週目終了)
   - Pipeline統合
   - E2Eテスト
   - ドキュメント更新

---

## 📅 推奨スケジュール

### Week 1: 基盤構築
- [ ] Phase 0完了（2-3日）
- [ ] Stage 1開始（並行）
- [ ] Stage 2開始（並行）

### Week 2: 基本ステージ
- [ ] Stage 1完了
- [ ] Stage 2完了

### Week 3-4: TTS統合（MVP核心）
- [ ] Stage 3完了（にじボイス）
- [ ] Stage 4完了

### Week 5: 動画生成
- [ ] Stage 5完了
- [ ] Stage 6完了

### Week 6: 統合とリリース
- [ ] Pipeline統合
- [ ] E2Eテスト
- [ ] ドキュメント整備
- [ ] MVP v0.1.0リリース

---

## 💡 開発のコツ

1. **Phase 0を最優先**: すべての基盤となるため、最初に完成させる
2. **並行開発を活用**: Stage 1と2は並行開発可能
3. **MVP核心に注力**: Stage 3（にじボイス）に十分な時間を確保
4. **TDD徹底**: 各タスクで先にテストを書く
5. **小さくコミット**: タスク単位で頻繁にコミット
```

## 🔍 詳細表示オプション

ユーザーが特定のステージを指定した場合は、そのステージのタスクのみを詳細に表示してください。

例: `/list-stage-tasks 3`
```markdown
# Stage 3: synth-audio - 詳細タスク

**期間**: 4-5日 | **優先度**: 🔴 最高（MVP核心）| **依存**: Stage 2

## タスク詳細

### 1. TTSEngine抽象基底クラス設計
**目的**: TTS エンジンの共通インターフェースを定義

**実装内容**:
```python
from abc import ABC, abstractmethod
from pathlib import Path

class TTSEngine(ABC):
    @abstractmethod
    def synthesize(self, text: str, voice_id: str, output_path: Path, **kwargs) -> dict:
        """音声合成を実行"""
        pass

    @abstractmethod
    def get_available_voices(self) -> list[str]:
        """利用可能な音声IDを取得"""
        pass

    @abstractmethod
    def validate_config(self, config: dict) -> bool:
        """設定の妥当性を検証"""
        pass
```

**テスト要件**:
- 抽象基底クラスのインターフェース確認
- サブクラスの実装チェック

**完了条件**:
- [ ] TTSEngine クラス定義
- [ ] docstring完備
- [ ] テスト作成

**推定工数**: 2-3時間

---

### 2. TTSEngineFactory実装
[詳細...]

[以下、各タスクを同様に詳細化]
```

## 📊 統計情報も含める

以下の統計情報も表示してください：
- 総タスク数
- フェーズ別タスク数
- 優先度別タスク数
- 推定総工数
- 並行開発可能なタスク数

---

ユーザーの入力に応じて、適切な範囲のタスクを上記のフォーマットで表示してください。
