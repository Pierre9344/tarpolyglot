# Structural tests for the Julia binding helpers. None of these start Julia:
# they cover juliaup path resolution and the JULIA_PROJECT handling, which run
# before JuliaCall is touched. Live binding is covered by
# test-integration-julia.R.

# Build a fake juliaup depot containing the given build directory names.
#
# The user home is pointed at an empty directory for the duration, and
# JULIAUP_DEPOT_PATH unset, because .tp_juliaup_roots() searches both in
# addition to JULIA_DEPOT_PATH. Without that, whichever Julia versions the
# machine running the tests happens to have under ~/.julia/juliaup could satisfy
# a lookup these tests expect to fail, or appear in the "Installed:" list.
fake_depot <- function(builds) {
  env <- parent.frame()
  home <- withr::local_tempdir(.local_envir = env)
  withr::local_envvar(
    USERPROFILE = home,
    HOME = home,
    JULIAUP_DEPOT_PATH = NA,
    .local_envir = env
  )
  depot <- withr::local_tempdir(.local_envir = env)
  for (b in builds) {
    dir.create(file.path(depot, "juliaup", b, "bin"), recursive = TRUE)
  }
  depot
}

test_that(".tp_juliaup_home resolves a version to its bin directory", {
  depot <- fake_depot("julia-1.11.2+0.x64.w64.mingw32")
  withr::local_envvar(JULIA_DEPOT_PATH = depot)
  home <- .tp_juliaup_home("1.11")
  expect_true(dir.exists(home))
  expect_identical(basename(home), "bin")
  expect_match(home, "julia-1.11.2", fixed = TRUE)
})

test_that(".tp_juliaup_home picks the highest version numerically, not lexicographically", {
  # A lexicographic sort ranks "julia-1.9" above "julia-1.12"; the numeric
  # ordering this helper uses must prefer 1.12.
  depot <- fake_depot(c("julia-1.9.4+0.x64", "julia-1.12.6+0.x64"))
  withr::local_envvar(JULIA_DEPOT_PATH = depot)
  expect_match(.tp_juliaup_home("1."), "julia-1.12.6", fixed = TRUE)
})

test_that(".tp_juliaup_home errors when no matching version is installed", {
  depot <- fake_depot(character(0))
  withr::local_envvar(JULIA_DEPOT_PATH = depot)
  expect_error(
    .tp_juliaup_home("1.11"),
    "No juliaup Julia matching version '1.11'"
  )
})

test_that(".tp_juliaup_home lists what is installed when the requested version is missing", {
  depot <- fake_depot("julia-1.10.11+0.x64")
  withr::local_envvar(JULIA_DEPOT_PATH = depot)
  expect_error(.tp_juliaup_home("1.99"), "Installed: julia-1.10.11")
})

test_that(".tp_juliaup_home uses only the first entry of a multi-value JULIA_DEPOT_PATH", {
  depot <- fake_depot("julia-1.11.2+0.x64")
  withr::local_envvar(
    JULIA_DEPOT_PATH = paste(
      depot,
      file.path(tempdir(), "tp-second-depot"),
      sep = .Platform$path.sep
    )
  )
  expect_match(.tp_juliaup_home("1.11"), "julia-1.11.2", fixed = TRUE)
})

test_that(".tp_juliaup_home finds the user-home juliaup when JULIA_DEPOT_PATH points elsewhere", {
  # Regression test. Pointing JULIA_DEPOT_PATH at a project-local package depot
  # is ordinary Julia practice, and is what CI caching does, but it does not
  # move juliaup's installs: those stay under ~/.julia/juliaup. Resolving only
  # against JULIA_DEPOT_PATH therefore failed with "No juliaup Julia matching
  # version" on a machine where `juliaup add` had installed that very version.
  home <- withr::local_tempdir()
  dir.create(
    file.path(home, ".julia", "juliaup", "julia-1.10.11+0.x64", "bin"),
    recursive = TRUE
  )
  project_depot <- withr::local_tempdir() # packages only, no juliaup/ inside
  withr::local_envvar(
    USERPROFILE = home,
    HOME = home,
    JULIAUP_DEPOT_PATH = NA,
    JULIA_DEPOT_PATH = project_depot
  )
  expect_match(.tp_juliaup_home("1.10"), "julia-1.10.11", fixed = TRUE)
})

test_that(".tp_juliaup_home prefers JULIAUP_DEPOT_PATH over the other roots", {
  # juliaup's own variable is authoritative when set, so a build found there
  # wins even though JULIA_DEPOT_PATH also has a juliaup/ folder.
  depot <- fake_depot("julia-1.10.11+0.x64")
  juliaup <- withr::local_tempdir()
  dir.create(file.path(juliaup, "julia-1.10.99+0.x64", "bin"), recursive = TRUE)
  withr::local_envvar(
    JULIA_DEPOT_PATH = depot,
    JULIAUP_DEPOT_PATH = juliaup
  )
  expect_match(.tp_juliaup_home("1.10"), "julia-1.10.99", fixed = TRUE)
})

test_that(".tp_juliaup_home accepts a JULIAUP_DEPOT_PATH that contains juliaup/", {
  # Both spellings are in use: the variable may name the juliaup folder itself
  # or a depot holding one, so each is tried.
  outer <- withr::local_tempdir()
  dir.create(
    file.path(outer, "juliaup", "julia-1.11.2+0.x64", "bin"),
    recursive = TRUE
  )
  withr::local_envvar(
    JULIA_DEPOT_PATH = NA,
    JULIAUP_DEPOT_PATH = outer
  )
  expect_match(.tp_juliaup_home("1.11"), "julia-1.11.2", fixed = TRUE)
})

test_that(".tp_juliaup_home names every root it searched when nothing matches", {
  # The error has to say where it looked, otherwise a project-local depot makes
  # the failure unreadable: the version is installed, just not where it looked.
  depot <- fake_depot(character(0))
  withr::local_envvar(JULIA_DEPOT_PATH = depot)
  err <- tryCatch(
    .tp_juliaup_home("1.11"),
    error = function(e) conditionMessage(e)
  )
  expect_match(err, depot, fixed = TRUE)
  expect_match(err, ".julia", fixed = TRUE)
})

test_that(".tp_juliaup_roots puts JULIAUP_DEPOT_PATH first and the user home last", {
  home <- withr::local_tempdir()
  withr::local_envvar(
    USERPROFILE = home,
    HOME = home,
    JULIA_DEPOT_PATH = "/tp/fake/depot",
    JULIAUP_DEPOT_PATH = "/tp/fake/juliaup"
  )
  roots <- .tp_juliaup_roots()
  expect_identical(roots[[1]], "/tp/fake/juliaup")
  expect_match(roots[[length(roots)]], ".julia", fixed = TRUE)
  expect_true(any(grepl("/tp/fake/depot", roots, fixed = TRUE)))
})

test_that(".tp_bind_julia clears an ambient JULIA_PROJECT while binding, then restores it", {
  withr::local_envvar(JULIA_PROJECT = "/tp/fake/project")
  seen <- "unset-marker"
  expect_error(
    .tp_bind_julia(function() {
      seen <<- Sys.getenv("JULIA_PROJECT", unset = NA_character_)
      stop("stopped before JuliaCall is reached")
    }),
    "stopped before JuliaCall"
  )
  expect_true(is.na(seen))
  expect_identical(Sys.getenv("JULIA_PROJECT"), "/tp/fake/project")
})

test_that(".tp_bind_julia leaves an unset JULIA_PROJECT alone and returns TRUE", {
  withr::local_envvar(JULIA_PROJECT = NA)
  expect_true(.tp_bind_julia(function() invisible(NULL)))
  expect_identical(
    Sys.getenv("JULIA_PROJECT", unset = NA_character_),
    NA_character_
  )
})

test_that(".tp_resolve_julia sets up Julia and activates a project and packages", {
  skip_if_not_installed("testthat", "3.2.0")
  setup_args <- NULL
  cmds <- character(0)
  local_mocked_bindings(
    julia_setup = function(...) {
      setup_args <<- list(...)
      invisible(NULL)
    },
    julia_command = function(cmd, ...) {
      cmds <<- c(cmds, cmd)
      invisible(NULL)
    },
    .package = "JuliaCall"
  )

  expect_true(.tp_resolve_julia(
    julia_home = "/tp/fake/julia/bin",
    julia_project = "/tp/proj",
    julia_packages = c("DataFrames", "Plots")
  ))

  expect_identical(setup_args$JULIA_HOME, "/tp/fake/julia/bin")
  expect_false(setup_args$installJulia)
  expect_match(cmds[[1L]], "Pkg.activate(raw\"/tp/proj\")", fixed = TRUE)
  expect_identical(cmds[-1L], c("using DataFrames", "using Plots"))
})

test_that(".tp_resolve_julia omits JULIA_HOME and Pkg calls when nothing is requested", {
  skip_if_not_installed("testthat", "3.2.0")
  setup_args <- NULL
  cmds <- character(0)
  local_mocked_bindings(
    julia_setup = function(...) {
      setup_args <<- list(...)
      invisible(NULL)
    },
    julia_command = function(cmd, ...) {
      cmds <<- c(cmds, cmd)
      invisible(NULL)
    },
    .package = "JuliaCall"
  )

  expect_true(.tp_resolve_julia(julia_home = NULL))
  expect_false("JULIA_HOME" %in% names(setup_args))
  expect_length(cmds, 0L)
})

test_that(".tp_resolve_julia resolves julia_version through juliaup before binding", {
  # With no julia_home, a julia_version must go through .tp_juliaup_home(),
  # which errors here because the depot is empty. That proves the resolution
  # branch ran without starting Julia.
  depot <- fake_depot(character(0))
  withr::local_envvar(JULIA_DEPOT_PATH = depot)
  expect_error(
    .tp_resolve_julia(julia_version = "1.11", julia_home = NULL),
    "No juliaup Julia matching version"
  )
})
