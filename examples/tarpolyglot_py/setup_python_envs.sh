#!/usr/bin/env bash
# Recreate the three Python environments the env_venv / env_uv / env_poetry targets
# point at. Run it once from this folder before targets::tar_make(). Each environment
# is deleted and rebuilt, so running it again is always safe.
#
# The environments are not committed (see .gitignore); the files that describe them
# are: python/requirements.txt for venv_env and uv_env, and poetry's pyproject.toml
# plus poetry.lock for poetry_env. All three therefore install the same pandas.
#
# The three managers are here to be compared: venv takes whatever python is first on
# PATH, uv pins an exact version and fetches that interpreter if it is missing, and
# poetry resolves from a lock file. See QMD/installation.qmd for the longer version.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

# Windows keeps a virtualenv's interpreter in Scripts/python.exe, macOS and Linux in bin/python.
case "$OSTYPE" in
  msys* | cygwin* | win*) BIN="Scripts/python.exe" ;;
  *) BIN="bin/python" ;;
esac

# venv: the system default Python, whichever one is first on PATH.
rm -rf python/envs/venv_env
python -m venv python/envs/venv_env
"python/envs/venv_env/$BIN" -m pip install --quiet --upgrade pip
"python/envs/venv_env/$BIN" -m pip install --quiet -r python/requirements.txt

# uv: pinned to 3.12, downloading that interpreter if it is not already present.
rm -rf python/envs/uv_env
uv venv --python 3.12 python/envs/uv_env
uv pip install --quiet --python "python/envs/uv_env/$BIN" -r python/requirements.txt

# poetry: pinned to the same 3.12 by reusing the interpreter uv just installed, so
# Python is not downloaded twice. Paths are relative to poetry_env, which is where
# `poetry env use` has to run. The venv itself lands in poetry's own cache, not here.
cd python/envs/poetry_env
poetry env remove --all >/dev/null 2>&1 || true
poetry env use "../uv_env/$BIN"
poetry install --no-root
cd ../../..

# What each target will resolve to. env_pin_version needs nothing: it asks reticulate
# for an ephemeral uv-managed 3.12, so having uv installed is enough.
echo
echo "venv_env   $("python/envs/venv_env/$BIN" -c 'import sys, pandas; print(sys.version.split()[0], "pandas", pandas.__version__)')"
echo "uv_env     $("python/envs/uv_env/$BIN" -c 'import sys, pandas; print(sys.version.split()[0], "pandas", pandas.__version__)')"
echo "poetry_env $("$(cd python/envs/poetry_env && poetry env info --executable)" -c 'import sys, pandas; print(sys.version.split()[0], "pandas", pandas.__version__)')"
