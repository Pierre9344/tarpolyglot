# .Rprofile is sourced with the working directory already set to the project
# root: RStudio does this when opening the .Rproj, and Quarto does the same
# for every *.qmd rendered as part of this project (regardless of which
# subfolder the file lives in), because `execute-dir: project` is set in
# _quarto.yml -- verified empirically: even `quarto render` invoked from
# inside QMD/ starts R with getwd() == the project root. So plain getwd()
# here is always the project root; no need for the "here" package.
#
# Writing an explicit _targets.yaml (with absolute paths) means tar_make() /
# tar_read() / tar_visnetwork() etc. resolve the store and script correctly
# from any of those contexts, with no per-file copying required: a plain
# targets::tar_config_get() lookup of "_targets.yaml" (relative to the
# working directory) already finds this one, because the working directory
# is always the project root.
library(targets)
library(tarpolyglot)

proj_dir <- getwd()
targets::tar_config_set(
  store = file.path(proj_dir, "_targets"),
  script = file.path(proj_dir, "_targets.R")
)

# Julia packages are installed inside the project, in julia/depot, instead of the
# shared depot in ~/.julia, so this example is self-contained: delete the folder
# and nothing of it is left on the machine. The location is given relative to the
# project and made absolute here, for the same reason _targets.yaml holds absolute
# paths: Julia resolves a relative DEPOT_PATH entry against the working directory
# of the Julia process, and JuliaCall does not promise what that is.
#
# The depot is replaced rather than prepended to. Prepending would leave ~/.julia
# in DEPOT_PATH, and a package already present there would satisfy the project, so
# the first run would install nothing locally and the folder would not be portable.
# The cost of replacing it is a one-off precompile of Pkg, about a minute, cached
# in julia/depot/compiled afterwards; later runs start in about a second.
#
# crew workers are launched from this process and inherit its environment, so
# setting it here reaches every Julia step wherever it runs.
Sys.setenv(JULIA_DEPOT_PATH = file.path(proj_dir, "julia", "depot"))
