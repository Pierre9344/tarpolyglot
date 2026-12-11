# _targets.R -- tarpolyglot_rs: a worked example of tar_target_rs() using the
# palmerpenguins dataset. See QMD/ for a guided tour (run `quarto render`,
# or open QMD/index.qmd).
#
# Run with: targets::tar_make()   (from this project's root directory)
#
# NOTE: unlike tarpolyglot_py / tarpolyglot_jl, this pipeline compiles real
# Rust crates. The first tar_make() takes a couple of minutes (several
# targets each pay the extendr_api compile cost); re-runs are instant
# because targets skips anything unchanged.

library(targets)
library(tarpolyglot)
library(glue)

# A crew controller gives every Rust step its own worker process. Unlike
# Python/Julia there is no live interpreter to isolate (see
# QMD/pipeline.qmd, "No environment to choose"), so this is purely for
# parallel compilation, not correctness: several targets below compile
# independent crates and can do so at the same time. Ordinary R targets stay
# on the main process (deployment = "main"); each Rust target opts back into
# a worker (deployment = "worker").
tar_option_set(
  packages = character(0),
  controller = tarpolyglot::polyglot_controller(workers = 4L),
  deployment = "main"
)

# Anchor paths to the project root so they resolve the same way regardless of
# which worker process a step happens to run in.
proj <- normalizePath(getwd(), winslash = "/")
p <- function(...) file.path(proj, ...)

# rextendr requires the Rust GNU toolchain on Windows (to match R's mingw
# ABI); harmless to pass elsewhere. See QMD/installation.qmd.
tc <- "stable-x86_64-pc-windows-gnu"

list(
  # ======================= Load and clean the data ==========================

  # An ordinary R step builds the data frame instead of reading a CSV, so the project needs no data file of its own and the pipeline stores the result like any other target.
  tar_target(
    penguins_raw,
    {
      d <- as.data.frame(palmerpenguins::penguins)
      fac <- vapply(d, is.factor, logical(1))
      d[fac] <- lapply(d[fac], as.character)
      # palmerpenguins records 11 unknown sexes as NA. They become "" here, so complete.cases() below drops only the 2 rows whose measurements are missing.
      d$sex[is.na(d$sex)] <- ""
      d
    },
    description = "Raw palmerpenguins data (344 rows, 2 with missing measurements)"
  ),

  tar_target(
    penguins,
    {
      d <- penguins_raw[stats::complete.cases(penguins_raw), ]
      num_cols <- c("bill_length_mm", "bill_depth_mm", "flipper_length_mm", "body_mass_g")
      d[num_cols] <- lapply(d[num_cols], as.double)
      rownames(d) <- NULL
      d
    },
    description = "Cleaned penguins data: complete rows only, measurement columns cast to double"
  ),

  # extendr/rextendr converts basic R types (doubles, vectors, strings) to
  # and from Rust with real typed conversion, but not a whole data.frame the
  # way reticulate/JuliaCall do. So Rust steps below take the specific
  # numeric vector(s) they need -- extracted here in plain R -- rather than
  # the whole `penguins` table. See QMD/pipeline.qmd, "Moving data".
  tar_target(body_mass_g, penguins$body_mass_g,
    description = "All penguins' body_mass_g, as a plain numeric vector"),
  tar_target(bill_length_mm, penguins$bill_length_mm,
    description = "All penguins' bill_length_mm, as a plain numeric vector"),
  tar_target(body_mass_by_species, split(penguins$body_mass_g, penguins$species),
    iteration = "list",
    description = "body_mass_g split by species, for branching"),

  # =============== 1. No environment to choose (unlike Python/Julia) =========
  # There is no live interpreter for a Rust step, so there is nothing like
  # `env`/`env_manager`/`julia_project` to set: `toolchain` (below) is the
  # only environment-shaped argument, and it selects a rustup *toolchain*
  # for the build, not a per-step package set. See QMD/installation.qmd and
  # QMD/pipeline.qmd, "No environment to choose".

  # =========== 2. Crate dependencies and build options (features/profile) ===
  # `dependencies` adds crates to the compiled crate's Cargo.toml (here,
  # serde_json, to build a JSON string); `features` enables optional
  # extendr_api features (here, "serde"); `profile` selects the Cargo build
  # profile ("dev" here; "release"/"perf" trade slower compiles for faster
  # code). See QMD/pipeline.qmd, "Crate dependencies and build options".

  tar_target_rs(
    name = deps_features_demo,
    script = p("rust/scripts/summarize_json.rs"),
    inputs = c(body_mass_g = "body_mass_g"),
    post_script = p("R/post_summarize.R"),
    dependencies = list(serde_json = "1"),
    features = "serde",
    profile = "dev",
    toolchain = tc,
    description = "Crate dependencies (serde_json) + build options (features, profile)"
  ),

  # ====== 3. Dynamic branching: compile once with tarpolyglot_map() =========
  # Plain map() recompiles the crate in every branch (Rust has no live
  # interpreter to reuse). tarpolyglot_map() instead compiles it ONCE, in a
  # companion `rs_branch_rust_lib` target, and every branch just reloads
  # that compiled library. rs_branch_plain (same script, plain map()) is
  # kept alongside it purely to make the difference measurable -- see
  # QMD/pipeline.qmd, "Compile once across branches", for the timing
  # comparison via tar_meta().

  tar_target_rs(
    name = rs_branch,
    script = p("rust/scripts/mean_mass.rs"),
    inputs = c(x = "body_mass_by_species"),
    post_script = p("R/post_mean_mass.R"),
    pattern = tarpolyglot_map(body_mass_by_species),
    iteration = "list",
    toolchain = tc,
    description = "Branching, compile ONCE (tarpolyglot_map): one Rust call per species"
  ),

  tar_target_rs(
    name = rs_branch_plain,
    script = p("rust/scripts/mean_mass.rs"),
    inputs = c(x = "body_mass_by_species"),
    post_script = p("R/post_mean_mass.R"),
    pattern = map(body_mass_by_species),
    iteration = "list",
    toolchain = tc,
    description = "Branching, plain map() for contrast: recompiles once PER species"
  ),

  # ===== 4. Several Rust steps in one pipeline: see QMD/pipeline.qmd ========
  # No special requirements: every tar_target_rs() step above and below
  # compiles its own crate independently, branching or not, and (as of the
  # fix noted in QMD/pipeline.qmd) compiled libraries never interfere with
  # each other even when several run on the same crew worker.

  # ============= 5. Compile once, reuse across OTHER steps ==================
  # compile_rs_lib() / run_rs_step_prebuilt() are the lower-level functions
  # tarpolyglot_map() itself uses. Called directly inside plain tar_target()s,
  # they let one compiled library serve several unrelated steps -- reused
  # here for both an object-mode step (rs_reuse_a) and a file-mode step
  # (rs_reuse_file), with no recompilation for either.

  tar_target(
    rs_lib,
    tarpolyglot::compile_rs_lib(p("rust/scripts/mean_mass.rs"), toolchain = tc),
    description = "Compile mean_mass.rs ONCE; reused by rs_reuse_a and rs_reuse_file below"
  ),

  tar_target(
    rs_reuse_a,
    tarpolyglot::run_rs_step_prebuilt(
      rs_lib, post_script = p("R/post_mean_mass.R"), inputs = list(x = body_mass_g)
    ),
    description = "Reuse rs_lib (no recompile): mean_mass() over ALL penguins"
  ),

  tar_target(
    rs_reuse_file,
    tarpolyglot::run_rs_step_prebuilt(
      rs_lib, post_script = p("R/post_mean_mass_file.R"),
      inputs = list(x = bill_length_mm), output = "file"
    ),
    format = "file",
    description = "Reuse rs_lib (no recompile) AND write the result to a file"
  ),

  # ================ 6. Multiple Rust functions in one step ==================
  # rust/scripts/stats_pair.rs defines two #[extendr] functions; both are in
  # scope in the post-script.

  tar_target_rs(
    name = rs_multi_fn,
    script = p("rust/scripts/stats_pair.rs"),
    inputs = c(x = "body_mass_g"),
    post_script = p("R/post_stats_pair.R"),
    toolchain = tc,
    description = "One script, two #[extendr] functions (mean_vec + sd_vec), one step"
  ),

  # ===================== Scripts vs. inline code =============================
  # As with Python/Julia: a script file (every target above), fully inline
  # via tar_code(), or inline Rust text assembled with glue() at DAG-build
  # time. See QMD/pipeline.qmd, "Scripts or inline code".

  tar_target_rs(
    name = script_inline,
    inputs = c(x = "body_mass_g"),
    script = tar_code(
      "#[extendr]\nfn inline_mean(x: Vec<f64>) -> f64 { x.iter().sum::<f64>() / x.len() as f64 }"
    ),
    post_script = tar_code({ round(inline_mean(x), 1) }),
    toolchain = tc,
    description = "Script: fully inline via tar_code() (no .rs/.R files at all)"
  ),

  {
    # glue::glue() runs HERE, once, when _targets.R is sourced to build the
    # pipeline's DAG: it is not re-run per pipeline execution, and it has no
    # access to upstream target *values* (only to `fn_name`, already known
    # when this file is sourced). Literal Rust braces are doubled ({{ }}) so
    # glue does not try to interpolate them. See QMD/pipeline.qmd, "Scripts
    # or inline code".
    fn_name <- "glue_mean"
    inline_code <- glue::glue(
      "#[extendr]\nfn {fn_name}(x: Vec<f64>) -> f64 {{ x.iter().sum::<f64>() / x.len() as f64 }}"
    )

    tar_target_rs(
      name = script_inline_glue,
      inputs = c(x = "body_mass_g"),
      script = tar_code(inline_code),
      post_script = tar_code({ round(glue_mean(x), 1) }),
      toolchain = tc,
      description = "Script: inline Rust text assembled with glue() at DAG-build time"
    )
  }
)
