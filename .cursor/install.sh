#!/usr/bin/env bash
# Idempotent Cloud Agent setup for Project Lyra.
#
# Project Lyra (Lyra-1 and Lyra-2) is a GPU-only research codebase: the full
# generation/training pipelines require NVIDIA GPUs, a matching CUDA toolchain,
# and gated Hugging Face model weights. Cloud Agent VMs are CPU-only, so this
# script provisions the parts of the developer experience that are meaningful
# and runnable without a GPU:
#   * Miniforge (conda), the package manager both INSTALL.md guides rely on.
#   * A `lyra2` conda env (Python 3.10 + ffmpeg/cmake/ninja) matching Lyra-2/INSTALL.md step 1.
#   * The Lyra-2 GUI inference server + client API dependencies (gui/requirements.txt).
#   * pytest, so the repository's CPU-runnable tests can be executed.
#
# The GUI inference server can run its CPU-only DummyLyraModel (LYRA_GUI_DUMMY=1),
# which exercises the real HTTP API, message serialization, and ffmpeg video
# encoding end to end. Installing the GPU model stack (torch cu128,
# transformer-engine, flash-attn, apex/mamba, vipe, depth-anything-3) and
# downloading checkpoints must be done on a GPU host by following
# Lyra-1/INSTALL.md and Lyra-2/INSTALL.md.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONDA_ROOT="${CONDA_ROOT:-$HOME/miniforge3}"
ENV_NAME="lyra2"

echo "==> Lyra Cloud Agent setup (repo: $REPO_ROOT)"

# 1. Install Miniforge if it is not already present.
if [ ! -x "$CONDA_ROOT/bin/conda" ]; then
	echo "==> Installing Miniforge into $CONDA_ROOT"
	tmp_installer="$(mktemp --suffix=.sh)"
	curl -fsSL -o "$tmp_installer" \
		"https://github.com/conda-forge/miniforge/releases/latest/download/Miniforge3-Linux-x86_64.sh"
	bash "$tmp_installer" -b -p "$CONDA_ROOT"
	rm -f "$tmp_installer"
else
	echo "==> Miniforge already present at $CONDA_ROOT"
fi

# shellcheck disable=SC1091
source "$CONDA_ROOT/etc/profile.d/conda.sh"

# 2. Create the lyra2 conda environment if it does not exist (Lyra-2/INSTALL.md step 1,
#    minus the GPU-only compilers and CUDA toolkit that cannot be used on a CPU VM).
if ! conda env list | awk '{print $1}' | grep -qx "$ENV_NAME"; then
	echo "==> Creating conda env '$ENV_NAME'"
	conda create -n "$ENV_NAME" python=3.10 pip cmake ninja libgl ffmpeg packaging -c conda-forge -y
else
	echo "==> Conda env '$ENV_NAME' already exists"
fi

conda activate "$ENV_NAME"

# 3. Install the Lyra-2 GUI server + client API dependencies and pytest.
echo "==> Installing Lyra-2 GUI API/server dependencies"
python -m pip install --upgrade pip
python -m pip install -r "$REPO_ROOT/Lyra-2/gui/requirements.txt"
python -m pip install pytest

echo "==> Setup complete. Activate with: conda activate $ENV_NAME"
