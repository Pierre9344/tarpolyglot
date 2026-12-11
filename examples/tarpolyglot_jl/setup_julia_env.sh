#!/usr/bin/env bash
# Recreate the Julia environment the env_project target points at, and make sure the
# version env_version pins is installed. Run it once from this folder before
# targets::tar_make(). Both steps are idempotent, so running it again is safe.
#
# Project.toml and Manifest.toml are committed, so Pkg.instantiate() installs exactly
# the versions the manifest pins rather than resolving new ones. The packages land in
# julia/depot, inside the project, because .Rprofile points JULIA_DEPOT_PATH there;
# that folder is not committed. Delete it by hand for a genuinely clean rebuild, which
# costs about a minute of precompiling. See QMD/installation.qmd for the longer version.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

# Julia needs a native absolute path: from Git Bash `pwd` gives /d/..., which julia.exe
# cannot read, so ask for the Windows form where `pwd -W` exists.
export JULIA_DEPOT_PATH="$(pwd -W 2>/dev/null || pwd)/julia/depot"

# The project environment: install what Manifest.toml pins, into the project depot.
julia --project=julia/envs/example_project -e 'import Pkg; Pkg.instantiate(); Pkg.status()'

# The version env_version asks for. juliaup keeps its Julia installs in ~/.julia/juliaup,
# not in the project depot: one Julia is about 700 MB, so interpreters stay shared while
# packages do not. `juliaup add` says so and does nothing when it is already present.
juliaup add 1.10

# JuliaCall reaches R through the Julia package RCall, whose build step links against this
# R installation. That build lives in the depot and is per Julia version, so because the
# depot is project-local every version the pipeline uses needs RCall built here. Without
# this, the first Julia step fails with "RCall not properly installed. Please run
# Pkg.build("RCall")", even though nothing in the pipeline mentions RCall: release is what
# env_default and env_project use, 1.10 is what env_version pins. Repeating it is harmless.
for channel in release 1.10; do
  julia +$channel -e 'import Pkg; Pkg.add("RCall"); Pkg.build("RCall")'
done

# env_default needs nothing: JuliaCall uses whatever julia is on PATH.
echo
echo "julia  $(julia --version)"
echo "depot  $JULIA_DEPOT_PATH ($(du -sh julia/depot | cut -f1))"
