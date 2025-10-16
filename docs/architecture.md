# pptxflow アーキテクチャ設計

## 1. アーキテクチャパターン

### 1.1 全体アーキテクチャ

**パイプライン型アーキテクチャ + プラグイン方式**

```
┌─────────────┐   ┌──────────────┐   ┌──────────────┐   ┌──────────────┐
│ PPTX Input  │ → │ PNG Export   │ → │ SRT Extract  │ → │ TTS Synth    │
└─────────────┘   └──────────────┘   └──────────────┘   └──────────────┘
                                                               ↓
┌─────────────┐   ┌──────────────┐   ┌──────────────┐   ┌──────────────┐
│ Final Video │ ← │ Concat Video │ ← │ Build Slide  │ ← │ Resolve SRT  │
└─────────────┘   └──────────────┘   └──────────────┘   └──────────────┘
```

### 1.2 設計原則

#### 疎結合（Loose Coupling）
- 各ステップは独立したサブコマンドとして実行可能
- ステップ間のデータはファイルシステムを介して受け渡し
- インターフェースによる依存性の注入

#### 単一責任原則（Single Responsibility）
- 各ステージは 1 つの責務のみを持つ
- Stage, Engine, Resolver は抽象基底クラスで統一

#### オープン・クローズド原則（Open-Closed）
- TTS エンジンはプラグイン方式で拡張可能
- 新規エンジン追加時は既存コードを変更しない

#### 冪等性（Idempotency）
- 失敗時の再実行を容易にするため、各ステップは冪等性を保つ
- 同じ入力で何度実行しても同じ結果

---

## 2. レイヤー構造

### 2.1 4 層アーキテクチャ

```
┌─────────────────────────────────────────┐
│         Presentation Layer              │  CLI コマンド、引数パース
│  (cli.py, __main__.py)                  │
├─────────────────────────────────────────┤
│         Application Layer               │  ビジネスロジック、ステージ制御
│  (stages/, pipeline.py)                 │
├─────────────────────────────────────────┤
│         Domain Layer                    │  エンジン、タイミング解決、SRT処理
│  (engines/, timing/, srt/)              │
├─────────────────────────────────────────┤
│         Infrastructure Layer            │  外部ツール、ファイルI/O、ログ
│  (utils/, config.py, exceptions.py)     │
└─────────────────────────────────────────┘
```

### 2.2 レイヤー間の依存関係

- **Presentation → Application**: CLI がステージを呼び出し
- **Application → Domain**: ステージがエンジン・Resolver を使用
- **Application → Infrastructure**: ステージが設定・ログを使用
- **Domain → Infrastructure**: エンジンが外部ツールを実行

**禁止事項:**
- Infrastructure → Domain/Application (逆方向の依存)
- Presentation → Domain（Application 層をスキップ）

---

## 3. デザインパターン

### 3.1 Strategy パターン（TTS エンジン）

```python
# 抽象基底クラス
class TTSEngine(ABC):
    @abstractmethod
    def synthesize(self, text, output_path, voice, ...):
        pass

# 具象クラス（戦略）
class GoogleTTSEngine(TTSEngine): ...
class PollyTTSEngine(TTSEngine): ...
class VoicevoxTTSEngine(TTSEngine): ...

# コンテキスト（ステージ）
class SynthAudioStage(Stage):
    def __init__(self, engine: TTSEngine):
        self.engine = engine

    def execute(self):
        result = self.engine.synthesize(...)
```

**利点:**
- エンジン切り替えが容易
- 新規エンジン追加時に既存コード不変
- テスト時にモックエンジンを注入可能

### 3.2 Template Method パターン（Stage）

```python
class Stage(ABC):
    # テンプレートメソッド
    def run(self, **kwargs):
        self.logger.info('stage_start')
        self.validate_inputs(**kwargs)  # サブクラスで実装
        result = self.execute(**kwargs)  # サブクラスで実装
        self.logger.info('stage_complete')
        return result

    @abstractmethod
    def validate_inputs(self, **kwargs):
        pass

    @abstractmethod
    def execute(self, **kwargs):
        pass
```

**利点:**
- ログ・エラーハンドリングを共通化
- サブクラスは核心ロジックのみに集中

### 3.3 Factory パターン（エンジン生成）

```python
class TTSEngineFactory:
    @staticmethod
    def create(engine_type: str, config: EngineConfig) -> TTSEngine:
        if engine_type == 'google':
            return GoogleTTSEngine(config.google)
        elif engine_type == 'polly':
            return PollyTTSEngine(config.polly)
        elif engine_type == 'voicevox':
            return VoicevoxTTSEngine(config.voicevox)
        else:
            raise ValueError(f'Unknown engine: {engine_type}')
```

### 3.4 Command パターン（ステージ実行）

```python
class StageCommand:
    def __init__(self, stage: Stage, **kwargs):
        self.stage = stage
        self.kwargs = kwargs

    def execute(self):
        return self.stage.run(**self.kwargs)

# パイプラインで使用
commands = [
    StageCommand(ExportPngStage(), pptx=..., out_dir=...),
    StageCommand(ExtractSrtStage(), pptx=..., out_dir=...),
    ...
]

for cmd in commands:
    cmd.execute()
```

---

## 4. データフロー設計

### 4.1 データの受け渡し方法

**ファイルベース（File-based）:**
- 各ステージの出力はファイルとして保存
- 次のステージはファイルパスを受け取って処理

**メリット:**
- ステージ間の疎結合
- 中間結果の検証が容易
- 失敗時に途中から再開可能

**デメリット:**
- ディスク I/O のオーバーヘッド
- 大量のファイル生成

### 4.2 データ永続化戦略

| データ種別 | 保存形式 | 保存先 | 永続化 |
|-----------|---------|-------|--------|
| PNG 画像 | .png | out/slides_png/ | 必須 |
| SRT 字幕 | .srt | out/srt/ | 必須 |
| TTS 音声 | .mp3/.wav | out/audio/ | 必須 |
| タイムスタンプ | .json | out/marks/ | オプション |
| スライド動画 | .mp4 | out/video/ | 必須 |
| 最終動画 | .mp4 | out/video/final.mp4 | 必須 |
| ログ | .log/.json | out/logs/ | 推奨 |
| キャッシュ | .cache | out/cache/ | オプション |

### 4.3 ファイル命名規則

**連番パターン:**
```
slide_001.png
slide_001.srt
slide_001.mp3
slide_001.timepoints.json
slide_001.mp4
```

**命名ルール:**
- ゼロパディング 3 桁（001-999）
- 1000 スライド以上は動的に桁数調整
- 自然順ソート対応（slide_1 ではなく slide_001）

---

## 5. エラーハンドリング設計

### 5.1 例外階層

```
PptxFlowError (基底例外)
├── ConfigError (設定エラー)
│   ├── ValidationError
│   └── FileNotFoundError
├── StageError (ステージ実行エラー)
│   ├── ExportPngError
│   ├── ExtractSrtError
│   └── ...
├── ExternalToolError (外部ツールエラー)
│   ├── SofficeError
│   └── FFmpegError
└── TTSEngineError (TTS エラー)
    ├── GoogleTTSError
    ├── PollyTTSError
    └── VoicevoxTTSError
```

### 5.2 エラー処理フロー

```
try:
    stage.run(**kwargs)
except ValidationError as e:
    # 入力検証エラー → 即座に中断
    logger.error(f"Invalid input: {e}")
    sys.exit(1)
except TTSEngineError as e:
    # TTS エラー → リトライ
    if retry_count < max_retries:
        retry_with_backoff()
    else:
        logger.error(f"TTS failed after {max_retries} retries")
        raise
except ExternalToolError as e:
    # 外部ツールエラー → 詳細ログ
    logger.error(f"External tool failed: {e}")
    logger.debug(f"stderr: {e.stderr}")
    raise
```

### 5.3 部分失敗処理

**synth-audio の例:**
```python
results = []
errors = []

with ThreadPoolExecutor(max_workers=parallel) as executor:
    futures = {executor.submit(synthesize_slide, i): i for i in slides}
    for future in as_completed(futures):
        try:
            result = future.result()
            results.append(result)
        except Exception as e:
            errors.append((futures[future], e))

if errors:
    logger.warning(f"{len(errors)} slides failed")
    for slide_num, error in errors:
        logger.error(f"Slide {slide_num}: {error}")

    if len(errors) > max_errors:
        raise StageError(f"Too many errors: {len(errors)}")
```

---

## 6. 並行処理設計

### 6.1 並列化戦略

**スライド単位並列化:**
- synth-audio: スライドごとに TTS 実行（I/O バウンド）
- build-slide: スライドごとに動画生成（CPU バウンド）

**Executor 選択:**
- **ThreadPoolExecutor**: TTS API 呼び出し（ネットワーク I/O）
- **ProcessPoolExecutor**: ffmpeg 実行（将来対応、CPU 集約）

### 6.2 リソース管理

**セマフォ制御:**
```python
# Google TTS は 1 秒あたり 10 リクエスト制限
rate_limiter = Semaphore(10)

def synthesize_with_limit(text, ...):
    with rate_limiter:
        return engine.synthesize(text, ...)
    time.sleep(0.1)  # レート制限回避
```

**タイムアウト:**
```python
future = executor.submit(synthesize_slide, slide)
try:
    result = future.result(timeout=300)  # 5 分タイムアウト
except TimeoutError:
    future.cancel()
    raise TTSEngineError("Synthesis timeout")
```

---

## 7. キャッシング設計

### 7.1 キャッシュキー生成

```python
def generate_cache_key(input_data: dict, config: Config) -> str:
    """入力データと設定からキャッシュキーを生成"""
    key_data = {
        'input': input_data,
        'config': config.dict() if config.cache.include_config else {}
    }
    serialized = json.dumps(key_data, sort_keys=True)
    return hashlib.sha256(serialized.encode()).hexdigest()
```

### 7.2 キャッシュストレージ

**ディレクトリ構造:**
```
out/cache/
├── png/
│   └── a3f2e1b9... .png
├── audio/
│   └── b4c3d2a1... .mp3
└── marks/
    └── c5d4e3b2... .json
```

### 7.3 キャッシュ有効期限管理

```python
class CacheManager:
    def is_valid(self, cache_path: Path, ttl: timedelta) -> bool:
        """キャッシュが有効期限内か確認"""
        if not cache_path.exists():
            return False
        mtime = datetime.fromtimestamp(cache_path.stat().st_mtime)
        return datetime.now() - mtime < ttl

    def cleanup_expired(self, cache_dir: Path, ttl: timedelta):
        """期限切れキャッシュを削除"""
        for file in cache_dir.rglob('*'):
            if file.is_file() and not self.is_valid(file, ttl):
                file.unlink()
```

---

## 8. ロギング設計

### 8.1 ログレベル戦略

| レベル | 用途 | 出力先 |
|-------|------|--------|
| DEBUG | 詳細デバッグ情報、API レスポンス | ファイル |
| INFO | 進捗情報、ステージ開始・完了 | stdout + ファイル |
| WARNING | 警告（処理は継続） | stdout + ファイル |
| ERROR | エラー（リトライ可能） | stderr + ファイル |
| CRITICAL | 致命的エラー（即座に終了） | stderr + ファイル |

### 8.2 構造化ログ形式

```python
import structlog

logger = structlog.get_logger()

# コンテキスト付きログ
logger.info(
    "stage_start",
    stage="synth-audio",
    engine="google",
    slides=10,
    parallel=4
)

# 出力例（JSON）
{
  "event": "stage_start",
  "stage": "synth-audio",
  "engine": "google",
  "slides": 10,
  "parallel": 4,
  "timestamp": "2025-10-16T10:30:45.123Z",
  "level": "info"
}
```

### 8.3 ログローテーション

```python
from logging.handlers import RotatingFileHandler

handler = RotatingFileHandler(
    'out/logs/pptxflow.log',
    maxBytes=10 * 1024 * 1024,  # 10MB
    backupCount=5
)
```

---

## 9. 設定管理設計

### 9.1 設定の優先順位

```
1. コマンドライン引数（最優先）
2. 環境変数
3. config.yaml
4. デフォルト値
```

### 9.2 設定のマージ

```python
def load_config(config_file: Path, cli_args: dict) -> Config:
    # 1. デフォルト値
    config = Config.get_default()

    # 2. YAML ファイル
    if config_file.exists():
        yaml_data = yaml.safe_load(config_file.read_text())
        config = config.merge(yaml_data)

    # 3. 環境変数
    env_overrides = extract_env_overrides()
    config = config.merge(env_overrides)

    # 4. CLI 引数
    config = config.merge(cli_args)

    # バリデーション
    config.validate()

    return config
```

---

## 10. セキュリティ設計

### 10.1 入力検証

**PPTX ファイル検証:**
```python
def validate_pptx(file_path: Path) -> bool:
    # 拡張子チェック
    if file_path.suffix.lower() != '.pptx':
        raise ValidationError("Invalid file extension")

    # MIME タイプチェック
    mime_type = magic.from_file(str(file_path), mime=True)
    if mime_type not in ['application/vnd.openxmlformats-officedocument.presentationml.presentation']:
        raise ValidationError("Invalid MIME type")

    # ZIP 構造チェック（PPTX は ZIP ベース）
    try:
        with zipfile.ZipFile(file_path) as zf:
            if '[Content_Types].xml' not in zf.namelist():
                raise ValidationError("Invalid PPTX structure")
    except zipfile.BadZipFile:
        raise ValidationError("Corrupted PPTX file")

    return True
```

**SSML インジェクション対策:**
```python
def escape_ssml(text: str) -> str:
    """SSML 特殊文字をエスケープ"""
    return (text
        .replace('&', '&amp;')
        .replace('<', '&lt;')
        .replace('>', '&gt;')
        .replace('"', '&quot;')
        .replace("'", '&apos;'))
```

### 10.2 認証情報管理

**環境変数優先:**
```python
# 設定ファイルに認証情報を含めない
# config.yaml
engine:
  type: google
  # credentials: "path/to/key.json"  ← NG

# 環境変数で指定
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/key.json"
```

**認証情報検証:**
```python
def validate_credentials(engine_type: str):
    if engine_type == 'google':
        creds_path = os.getenv('GOOGLE_APPLICATION_CREDENTIALS')
        if not creds_path or not Path(creds_path).exists():
            raise ConfigError("Google credentials not found")
```

---

**ドキュメントバージョン:** 1.0
**最終更新日:** 2025-10-16
**関連ドキュメント:** [design.md](design.md), [technical-stack.md](technical-stack.md)
