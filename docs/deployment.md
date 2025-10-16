# pptxflow 運用・デプロイガイド

## 1. インストール手順

### 1.1 Ubuntu/Debian

```bash
# 1. システムアップデート
sudo apt-get update
sudo apt-get upgrade -y

# 2. 必須ツールインストール
sudo apt-get install -y \
    libreoffice \
    ffmpeg \
    python3.10 \
    python3-pip \
    python3-venv

# 3. プロジェクトクローン
git clone https://github.com/yourorg/pptxflow.git
cd pptxflow

# 4. Poetry インストール
curl -sSL https://install.python-poetry.org | python3 -

# 5. 依存関係インストール
poetry install

# Google TTS を使う場合
poetry install --extras google

# Amazon Polly を使う場合
poetry install --extras polly

# 全エンジンインストール
poetry install --extras all

# 6. 設定ファイル作成
cp config.yaml.example config.yaml
vim config.yaml  # 必要に応じて編集

# 7. 動作確認
poetry run pptxflow --help
```

### 1.2 macOS

```bash
# 1. Homebrew インストール（未インストールの場合）
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 2. 必須ツールインストール
brew install libreoffice ffmpeg python@3.10

# 3. 以降は Ubuntu と同じ
git clone https://github.com/yourorg/pptxflow.git
cd pptxflow
curl -sSL https://install.python-poetry.org | python3 -
poetry install --extras all
```

### 1.3 Windows (WSL2)

```powershell
# WSL2 (Ubuntu) を有効化
wsl --install

# WSL2 に入って Ubuntu と同じ手順
wsl
# ... Ubuntu の手順を実行
```

---

## 2. 認証情報設定

### 2.1 Google Cloud TTS

**手順:**

1. Google Cloud Console でプロジェクト作成
2. Text-to-Speech API を有効化
3. サービスアカウント作成
4. JSON キーをダウンロード

**環境変数設定:**
```bash
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account.json"

# 永続化（~/.bashrc または ~/.zshrc）
echo 'export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account.json"' >> ~/.bashrc
source ~/.bashrc
```

**検証:**
```bash
poetry run python -c "from google.cloud import texttospeech; client = texttospeech.TextToSpeechClient(); print('OK')"
```

### 2.2 Amazon Polly

**手順:**

1. AWS アカウント作成
2. IAM ユーザー作成（Polly 権限付与）
3. アクセスキー発行

**AWS CLI 設定:**
```bash
pip install awscli
aws configure
# AWS Access Key ID: <YOUR_KEY>
# AWS Secret Access Key: <YOUR_SECRET>
# Default region name: us-east-1
# Default output format: json
```

**検証:**
```bash
aws polly describe-voices --language-code ja-JP
```

### 2.3 VOICEVOX Engine

**Docker で起動:**
```bash
# CPU版
docker run --rm -d -p 50021:50021 \
    --name voicevox \
    voicevox/voicevox_engine:cpu-ubuntu20.04-latest

# GPU版（CUDA 11.8）
docker run --rm -d -p 50021:50021 \
    --gpus all \
    --name voicevox \
    voicevox/voicevox_engine:nvidia-ubuntu20.04-latest

# 起動確認
curl http://localhost:50021/speakers
```

**ローカルビルド:**
```bash
git clone https://github.com/VOICEVOX/voicevox_engine.git
cd voicevox_engine
python -m pip install -r requirements.txt
python run.py
```

---

## 3. 基本的な使い方

### 3.1 最小構成での実行

```bash
# 1. サンプル設定ファイル作成
cat <<EOF > config.yaml
pptx: "slides.pptx"
out_dir: "out"

engine:
  type: "voicevox"  # 認証不要
  voicevox:
    speaker_id: 2
EOF

# 2. pipeline 実行
poetry run pptxflow pipeline \
    --config config.yaml
```

### 3.2 ステップごとの実行

```bash
# 1. PNG エクスポート
poetry run pptxflow export-png \
    --pptx slides.pptx \
    --out-dir out/slides_png \
    --dpi 192

# 2. SRT 抽出
poetry run pptxflow extract-srt \
    --pptx slides.pptx \
    --out-dir out/srt \
    --timing placeholder

# 3. TTS 音声生成
poetry run pptxflow synth-audio \
    --pptx slides.pptx \
    --out-dir out/audio \
    --engine google \
    --voice ja-JP-Neural2-B \
    --marks-out out/marks

# 4. SRT 時刻確定
poetry run pptxflow resolve-srt \
    --srt-dir out/srt \
    --audio-dir out/audio \
    --engine google \
    --marks-dir out/marks

# 5. スライド動画生成
for i in out/slides_png/slide_*.png; do
    num=$(basename "$i" .png | sed 's/slide_//')
    poetry run pptxflow build-slide \
        --image "out/slides_png/slide_$num.png" \
        --audio "out/audio/slide_$num.mp3" \
        --srt "out/srt/slide_$num.srt" \
        --out "out/video/slide_$num.mp4" \
        --sub soft
done

# 6. 動画連結
poetry run pptxflow concat \
    --video-dir out/video \
    --out out/video/final.mp4
```

### 3.3 プロファイル切り替え

```yaml
# config.yaml
profiles:
  draft:
    export:
      dpi: 96
    video:
      preset: "ultrafast"
    engine:
      common:
        parallel: 8

  youtube:
    export:
      dpi: 192
    video:
      resolution: "1920x1080"
      preset: "slow"
      crf: 20
```

```bash
# Draft モード（高速）
poetry run pptxflow pipeline --profile draft

# YouTube 用（高品質）
poetry run pptxflow pipeline --profile youtube
```

---

## 4. Docker デプロイ

### 4.1 Dockerfile

```dockerfile
FROM python:3.11-slim

# システム依存関係
RUN apt-get update && apt-get install -y \
    libreoffice \
    ffmpeg \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Poetry インストール
RUN curl -sSL https://install.python-poetry.org | python3 -
ENV PATH="/root/.local/bin:$PATH"

# プロジェクト設定
WORKDIR /app
COPY pyproject.toml poetry.lock /app/
RUN poetry config virtualenvs.create false \
    && poetry install --no-dev --extras all

# ソースコードコピー
COPY src/ /app/src/
COPY config.yaml.example /app/config.yaml

# エントリポイント
ENTRYPOINT ["poetry", "run", "pptxflow"]
CMD ["--help"]
```

### 4.2 Docker Compose（VOICEVOX 連携）

```yaml
version: "3.8"

services:
  pptxflow:
    build: .
    volumes:
      - ./slides.pptx:/app/slides.pptx
      - ./config.yaml:/app/config.yaml
      - ./out:/app/out
      - ./credentials:/app/credentials:ro
    environment:
      - GOOGLE_APPLICATION_CREDENTIALS=/app/credentials/google-sa.json
    depends_on:
      - voicevox
    command: pipeline --config /app/config.yaml

  voicevox:
    image: voicevox/voicevox_engine:cpu-ubuntu20.04-latest
    ports:
      - "50021:50021"
```

**実行:**
```bash
docker-compose up
```

---

## 5. 本番環境デプロイ

### 5.1 systemd サービス化

**サービスファイル作成:** `/etc/systemd/system/pptxflow.service`

```ini
[Unit]
Description=pptxflow Video Generation Service
After=network.target

[Service]
Type=oneshot
User=pptxflow
WorkingDirectory=/opt/pptxflow
Environment="GOOGLE_APPLICATION_CREDENTIALS=/opt/pptxflow/credentials/google-sa.json"
ExecStart=/opt/pptxflow/.venv/bin/pptxflow pipeline --config /opt/pptxflow/config.yaml

[Install]
WantedBy=multi-user.target
```

**有効化:**
```bash
sudo systemctl daemon-reload
sudo systemctl enable pptxflow
sudo systemctl start pptxflow
sudo systemctl status pptxflow
```

### 5.2 cron 定期実行

```bash
# crontab 編集
crontab -e

# 毎日 2:00 AM に実行
0 2 * * * cd /opt/pptxflow && /opt/pptxflow/.venv/bin/pptxflow pipeline --config /opt/pptxflow/config.yaml >> /var/log/pptxflow/cron.log 2>&1
```

---

## 6. クラウドデプロイ

### 6.1 AWS Batch

**ジョブ定義:**
```json
{
  "jobDefinitionName": "pptxflow-job",
  "type": "container",
  "containerProperties": {
    "image": "yourregistry/pptxflow:latest",
    "vcpus": 4,
    "memory": 8192,
    "command": ["pipeline", "--config", "/app/config.yaml"],
    "environment": [
      {"name": "GOOGLE_APPLICATION_CREDENTIALS", "value": "/app/credentials/google-sa.json"}
    ],
    "mountPoints": [
      {
        "sourceVolume": "input",
        "containerPath": "/app/input",
        "readOnly": true
      },
      {
        "sourceVolume": "output",
        "containerPath": "/app/out",
        "readOnly": false
      }
    ]
  }
}
```

### 6.2 Google Cloud Run

**Dockerfile（Cloud Run 用）:**
```dockerfile
FROM python:3.11-slim

RUN apt-get update && apt-get install -y libreoffice ffmpeg
COPY . /app
WORKDIR /app
RUN pip install poetry && poetry install --no-dev

CMD ["poetry", "run", "pptxflow", "pipeline"]
```

**デプロイ:**
```bash
gcloud run deploy pptxflow \
    --source . \
    --platform managed \
    --region us-central1 \
    --memory 8Gi \
    --cpu 4 \
    --timeout 3600
```

---

## 7. モニタリング・ロギング

### 7.1 ログ設定

**structlog 設定例:**
```python
import structlog

structlog.configure(
    processors=[
        structlog.stdlib.add_log_level,
        structlog.stdlib.add_logger_name,
        structlog.processors.TimeStamper(fmt="iso"),
        structlog.processors.StackInfoRenderer(),
        structlog.processors.format_exc_info,
        structlog.processors.JSONRenderer()
    ],
    wrapper_class=structlog.stdlib.BoundLogger,
    logger_factory=structlog.stdlib.LoggerFactory(),
)
```

### 7.2 Prometheus メトリクス（将来拡張）

```python
from prometheus_client import Counter, Histogram, start_http_server

# メトリクス定義
slides_processed = Counter('pptxflow_slides_processed_total', 'Total slides processed')
tts_duration = Histogram('pptxflow_tts_duration_seconds', 'TTS synthesis duration')

# メトリクス送信
start_http_server(8000)  # :8000/metrics でエクスポート
```

### 7.3 Sentry エラートラッキング

```python
import sentry_sdk

sentry_sdk.init(
    dsn="https://...@sentry.io/...",
    traces_sample_rate=1.0
)
```

---

## 8. パフォーマンスチューニング

### 8.1 並列処理の最適化

**CPU コア数に応じた設定:**
```yaml
engine:
  common:
    parallel: 8  # CPU コア数に合わせる

pipeline:
  stage_overrides:
    synth-audio:
      parallel: 8   # I/O バウンド → 多め
    build-slide:
      parallel: 4   # CPU バウンド → コア数程度
```

### 8.2 キャッシュ活用

```yaml
cache:
  enable: true
  dir: "/fast/ssd/cache"  # SSD を指定
  ttl: "30 days"
  max_size: "10GB"
  cache_png: true
  cache_audio: true
```

### 8.3 FFmpeg 最適化

```yaml
video:
  preset: "fast"       # プレビューは fast
  threads: 0           # 自動（全コア使用）
  tune: "stillimage"   # 静止画最適化
```

---

## 9. トラブルシューティング

### 9.1 LibreOffice エラー

**症状:** `soffice: command not found`

**解決:**
```bash
# インストール確認
which soffice
# /usr/bin/soffice

# パス指定
export:
  soffice_path: "/usr/bin/soffice"
```

### 9.2 FFmpeg エラー

**症状:** `Unknown encoder 'libx264'`

**解決:**
```bash
# フルビルド版をインストール
sudo add-apt-repository ppa:savoury1/ffmpeg4
sudo apt-get update
sudo apt-get install ffmpeg
```

### 9.3 Google TTS 認証エラー

**症状:** `google.auth.exceptions.DefaultCredentialsError`

**解決:**
```bash
# 環境変数確認
echo $GOOGLE_APPLICATION_CREDENTIALS
# /path/to/key.json

# ファイル存在確認
ls -la $GOOGLE_APPLICATION_CREDENTIALS

# 権限確認
chmod 600 $GOOGLE_APPLICATION_CREDENTIALS
```

### 9.4 メモリ不足

**症状:** `MemoryError` または OOM Killer

**解決:**
```yaml
engine:
  common:
    parallel: 2  # 並列数を減らす

pipeline:
  stop_on_error: false
  stage_overrides:
    build-slide:
      parallel: 1  # 1つずつ処理
```

---

## 10. セキュリティベストプラクティス

### 10.1 認証情報管理

**DO:**
- 環境変数で認証情報を管理
- サービスアカウントは最小権限
- 定期的にキーローテーション

**DON'T:**
- 設定ファイルに認証情報を記載
- Git に認証情報をコミット
- root 権限で実行

### 10.2 ファイルアクセス制限

```bash
# pptxflow 専用ユーザー作成
sudo useradd -m -s /bin/bash pptxflow

# ディレクトリ権限設定
sudo chown -R pptxflow:pptxflow /opt/pptxflow
sudo chmod 700 /opt/pptxflow/credentials
```

### 10.3 ネットワーク制限

**Docker:**
```yaml
services:
  pptxflow:
    networks:
      - internal
    # インターネットアクセス不要なら
    network_mode: none
```

---

**ドキュメントバージョン:** 1.0
**最終更新日:** 2025-10-16
**関連ドキュメント:** [design.md](design.md), [technical-stack.md](technical-stack.md)
