# Configure the JuliaCall / Julia binding for the current R session. Like reticulate, JuliaCall binds a single Julia per session, so this runs once at the start of each Julia step worker (see run_jl_step()).

# Directories that may hold juliaup's Julia installs, in the order they are searched. juliaup keeps versions as <root>/julia-<version>+<build>/bin.
#
# Three roots, because the juliaup depot and the Julia *package* depot are not the same thing and are set by different variables:
#   JULIAUP_DEPOT_PATH  juliaup's own setting, so it wins when present. Accepted both as the juliaup folder itself and as a depot containing one, since both spellings are in use.
#   JULIA_DEPOT_PATH    kept for setups that do keep juliaup under the package depot. First entry only, matching how Julia itself treats the list's head as the writable depot.
#   <user home>/.julia  juliaup's actual default, and the reason this is not simply derived from JULIA_DEPOT_PATH: pointing that variable at a project-local depot (ordinary practice, and what CI caching does) does NOT move juliaup's installs, so a version would stop resolving even though `juliaup add` had installed it.
.tp_juliaup_roots <- function() {
  roots <- character(0)
  juliaup_depot <- Sys.getenv("JULIAUP_DEPOT_PATH", unset = "")
  if (nzchar(juliaup_depot)) {
    roots <- c(roots, juliaup_depot, file.path(juliaup_depot, "juliaup"))
  }
  depot <- Sys.getenv("JULIA_DEPOT_PATH", unset = "")
  if (nzchar(depot)) {
    entry <- strsplit(depot, .Platform$path.sep, fixed = TRUE)[[1]][1]
    if (!is.na(entry) && nzchar(entry)) {
      roots <- c(roots, file.path(entry, "juliaup"))
    }
  }
  unique(c(roots, file.path(.tp_user_home(), ".julia", "juliaup")))
}

# Resolve a Julia version (e.g. "1.11") to a juliaup install's bin directory. Searches the roots above in order and returns the highest match from the first root that has one.
.tp_juliaup_home <- function(version) {
  roots <- .tp_juliaup_roots()
  hits <- character(0)
  for (root in roots) {
    hits <- Sys.glob(file.path(root, paste0("julia-", version, "*"), "bin"))
    if (length(hits)) {
      break
    }
  }
  if (length(hits) == 0L) {
    installed <- unique(basename(dirname(Sys.glob(
      file.path(roots, "julia-*", "bin")
    ))))
    stop(
      "No juliaup Julia matching version '",
      version,
      "' under ",
      paste(roots, collapse = ", "),
      # One collapsed list, not one ". Installed: " per build: paste0() over a
      # vector returns a vector, which stop() would concatenate end to end.
      if (length(installed)) {
        paste0(". Installed: ", paste(installed, collapse = ", "))
      } else {
        ""
      },
      ". Install it with `juliaup add ",
      version,
      "`, or set `julia_home` explicitly.",
      call. = FALSE
    )
  }
  # Pick the highest matching version numerically (lexicographic sort would rank e.g. julia-1.9 above julia-1.12). Dir names look like "julia-1.12.6+0.x64.w64.mingw32"; extract the x.y.z part for ordering.
  vers <- sub("^julia-([0-9]+(\\.[0-9]+)*).*$", "\\1", basename(dirname(hits)))
  hits[[order(numeric_version(vers), decreasing = TRUE)[[1]]]]
}

# Bind Julia making the caller's environment selection win over an ambient JULIA_PROJECT. This is the JuliaCall analogue of .tp_bind() for reticulate: Julia reads the JULIA_PROJECT environment variable *at startup* to choose the initially-active project environment, so an ambient one (e.g. set by an RStudio project config, a shell, or inherited by a crew worker) would silently override the environment the caller asked for: both an explicit `julia_project` (before we get to Pkg.activate it) and, more importantly, the *global* environment the caller requests by giving no `julia_project` at all. We clear it for the duration of the bind (it must be gone before julia_setup() starts Julia) so the caller's selection, or the default global environment, wins; then we restore it. JULIA_HOME is deliberately NOT cleared: it is a supported way to point at the default Julia (see zzz.R and the julia_home docs), and for an explicit julia_version/julia_home we pass JULIA_HOME to julia_setup() as an argument, which already takes precedence over the env var.
.tp_bind_julia <- function(bind_fn) {
  old <- Sys.getenv("JULIA_PROJECT", unset = NA_character_)
  if (!is.na(old) && nzchar(old)) {
    Sys.unsetenv("JULIA_PROJECT")
    on.exit(Sys.setenv(JULIA_PROJECT = old), add = TRUE)
  }
  bind_fn()
  invisible(TRUE)
}

# julia_version  : e.g. "1.11"; resolved to a juliaup bin dir when `julia_home`
#                  is not given. Lets you pick among juliaup-managed versions.
# julia_home     : directory containing the julia executable. NULL means "not
#                  requested" and falls back to getOption("tarpolyglot.julia_home")
#                  below (settable per-project or via the JULIA_HOME env var; see
#                  zzz.R). When that is unset too (and no julia_version),
#                  JuliaCall's own discovery is used (Julia on PATH).
# julia_project  : path to a Julia project environment (folder with
#                  Project.toml / Manifest.toml) to Pkg.activate(). When NULL,
#                  Julia's default global environment (@v#.#) is used (an ambient
#                  JULIA_PROJECT is cleared first; see .tp_bind_julia).
# julia_packages : character vector of packages to `using` before the script.
.tp_resolve_julia <- function(
  julia_version = NULL,
  julia_home = NULL,
  julia_project = NULL,
  julia_packages = NULL
) {
  # The option is read here, at run time, and never by a constructor. Reading it
  # while *building* a target would splice a machine-specific Julia path into
  # the target's command, so the command hash would differ between machines and
  # a store moved to another computer would show every Julia step as outdated.
  # NULL therefore means "not requested", and only this function decides what
  # that falls back to.
  if (is.null(julia_home)) {
    julia_home <- getOption("tarpolyglot.julia_home")
  }
  if ((is.null(julia_home) || !nzchar(julia_home)) && !is.null(julia_version)) {
    julia_home <- .tp_juliaup_home(julia_version)
  }
  .tp_bind_julia(function() {
    setup_args <- list(installJulia = FALSE, verbose = FALSE)
    if (!is.null(julia_home) && nzchar(julia_home)) {
      setup_args$JULIA_HOME <- julia_home
    }
    do.call(JuliaCall::julia_setup, setup_args)

    if (!is.null(julia_project) && nzchar(julia_project)) {
      JuliaCall::julia_command(
        sprintf('import Pkg; Pkg.activate(raw"%s")', julia_project)
      )
    }
    if (!is.null(julia_packages)) {
      for (pkg in julia_packages) {
        JuliaCall::julia_command(sprintf("using %s", pkg))
      }
    }
  })
  invisible(TRUE)
}
