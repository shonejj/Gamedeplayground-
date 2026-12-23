# Toolbox: Godot, Blender's Python module, sprite/sound generators, audio and docs tools.
#   docker compose -f tools/docker/compose.yaml run --rm toolbox tools/build_assets.sh
FROM node:22-slim AS node
FROM astral/uv:0.11 AS uv
FROM ubuntu:24.04

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl unzip git \
      libx11-6 libxxf86vm1 libxfixes3 libxi6 libxkbcommon0 libsm6 libice6 libgl1 libegl1 libgomp1 libfontconfig1 \
      ffmpeg sox fluidsynth fluid-soundfont-gm pngquant gifsicle imagemagick \
 && rm -rf /var/lib/apt/lists/*

COPY --from=uv /uv /usr/local/bin/uv
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm

WORKDIR /opt/tools
COPY tools/versions.env tools/install_godot.sh tools/requirements.txt ./
RUN ./install_godot.sh /usr/local/bin \
 && UV_PYTHON_INSTALL_DIR=/opt/python uv venv -q --python 3.13 /opt/venv \
 && uv pip install -q --no-cache --python /opt/venv/bin/python -r requirements.txt

ENV PATH=/opt/venv/bin:$PATH PYTHON=/opt/venv/bin/python HOME=/tmp
WORKDIR /work
CMD ["bash"]
