# Etapa 1: Construcción de dependencias (Node + Python CPU)
FROM node:22-slim AS builder

RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 \
    python3-pip \
    python3-venv \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Dependencias de Node.js (solo producción)
COPY package*.json ./
RUN npm ci --omit=dev

# Entorno virtual de Python con PyTorch solo CPU (sin librerías CUDA/NVIDIA)
RUN python3 -m venv /app/venv && \
    /app/venv/bin/pip install --no-cache-dir --upgrade pip setuptools wheel && \
    /app/venv/bin/pip install --no-cache-dir torch --index-url https://download.pytorch.org/whl/cpu && \
    /app/venv/bin/pip install --no-cache-dir openai-whisper useful-moonshine keras einops soundfile librosa && \
    find /app/venv -type d -name "__pycache__" -exec rm -rf {} +

# Etapa 2: Imagen final liviana solo con runtime
FROM node:22-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg \
    python3 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Crear directorios con permisos correctos antes de copiar (evita duplicar capas con chown -R)
RUN mkdir -p /home/node/.cache /app/tmp_uploads /app/storage && \
    chown -R node:node /app /home/node

COPY --from=builder --chown=node:node /app/node_modules ./node_modules
COPY --from=builder --chown=node:node /app/venv ./venv
COPY --chown=node:node . .

USER node

EXPOSE 3000

CMD ["node", "server.js"]
