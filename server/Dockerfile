FROM node:20-slim

ARG GODOT_VERSION=4.3

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates wget unzip libfontconfig1 \
    && rm -rf /var/lib/apt/lists/*

# Install official open-source Godot 4.3 headless Linux binary (MIT)
RUN wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" -O /tmp/godot.zip \
    && unzip -q /tmp/godot.zip -d /tmp/godot \
    && mv /tmp/godot/Godot_v${GODOT_VERSION}-stable_linux.x86_64 /usr/local/bin/godot4 \
    && chmod +x /usr/local/bin/godot4 \
    && rm -rf /tmp/godot /tmp/godot.zip

WORKDIR /app
COPY project.godot /app/project.godot
COPY scripts /app/scripts
COPY scenes /app/scenes
COPY server/gateway.mjs /app/gateway.mjs
COPY server/start.sh /app/start.sh
RUN chmod +x /app/start.sh

ENV PORT=10000
ENV GODOT_PORT=9090
ENV STATUS_FILE=/app/status.json

# Pre-import script metadata for fast cold start on free sleeping containers
RUN godot4 --headless --path /app --import || true

EXPOSE 10000
CMD ["/app/start.sh"]
