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
