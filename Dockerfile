# Etapa 0: Binario oficial de Bun
FROM oven/bun:1-slim AS bun-bin

# Etapa 1: Construcción de dependencias (Bun + Python 3.11 CPU)
FROM python:3.11-slim AS builder

COPY --from=bun-bin /usr/local/bin/bun /usr/local/bin/bun

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Dependencias de Bun (solo producción)
COPY package.json bun.lock ./
RUN bun install --frozen-lockfile --production

# Entorno virtual de Python con PyTorch solo CPU (sin librerías CUDA/NVIDIA)
RUN python3 -m venv /app/venv && \
    /app/venv/bin/pip install --no-cache-dir --upgrade pip "setuptools<81" wheel && \
    /app/venv/bin/pip install --no-cache-dir torch==2.4.1 --index-url https://download.pytorch.org/whl/cpu && \
    /app/venv/bin/pip install --no-cache-dir --no-build-isolation openai-whisper && \
    /app/venv/bin/pip install --no-cache-dir useful-moonshine keras einops soundfile librosa && \
    find /app/venv -type d -name "__pycache__" -exec rm -rf {} +

# Etapa 2: Imagen final liviana solo con runtime
FROM python:3.11-slim

COPY --from=bun-bin /usr/local/bin/bun /usr/local/bin/bun

RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Usuario bun (UID 1000 para coincidir con compose.yml) y directorios con permisos correctos
RUN useradd -m -u 1000 bun && \
    mkdir -p /home/bun/.cache /app/tmp_uploads /app/storage && \
    chown -R bun:bun /app /home/bun

COPY --from=builder --chown=bun:bun /app/node_modules ./node_modules
COPY --from=builder --chown=bun:bun /app/venv ./venv
COPY --chown=bun:bun . .

USER bun

EXPOSE 3000

CMD ["bun", "server.js"]
