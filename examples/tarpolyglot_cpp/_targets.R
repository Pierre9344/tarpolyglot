# _targets.R -- tarpolyglot_cpp: a worked example of tar_target_cpp() using
# the palmerpenguins dataset. See QMD/ for a guided tour (run
# `quarto render`, or open QMD/index.qmd).
#
# Run with: targets::tar_make()   (from this project's root directory)
#
# NOTE: like tarpolyglot_rs, this pipeline compiles real C++ code (via
# Rcpp::sourceCpp()). The first tar_make() takes a little while (several
# targets each pay a compile cost); re-runs are instant because targets
# skips anything unchanged.

library(targets)
library(tarpolyglot)
library(glue)

# A crew controller gives every C++ step its own worker process. Like Rust,
# there is no live interpreter to isolate (see QMD/pipeline.qmd, "No
# environment to choose"), so this is purely for parallel compilation, not
# correctness. Ordinary R targets stay on the main process
# (deployment = "main"); each C++ target opts back into a worker
# (deployment = "worker").
tar_option_set(
  packages = character(0),
  controller = tarpolyglot::polyglot_controller(workers = 4L),
  deployment = "main"
)

# Anchor paths to the project root so they resolve the same way regardless of
# which worker process a step happens to run in.
proj <- normalizePath(getwd(), winslash = "/")
p <- function(...) file.path(proj, ...)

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

  # Rcpp converts basic R types (doubles, vectors, strings) to and from C++
  # with real typed conversion, but not a whole data.frame the way
  # reticulate/JuliaCall do. So C++ steps below take the specific numeric
  # vector(s) they need -- extracted here in plain R -- rather than the
  # whole `penguins` table. See QMD/pipeline.qmd, "Moving data".
  tar_target(body_mass_g, penguins$body_mass_g,
    description = "All penguins' body_mass_g, as a plain numeric vector"),
  tar_target(bill_length_mm, penguins$bill_length_mm,
    description = "All penguins' bill_length_mm, as a plain numeric vector"),
  tar_target(body_mass_by_species, split(penguins$body_mass_g, penguins$species),
    iteration = "list",
    description = "body_mass_g split by species, for branching"),

  # =============== 1. No environment to choose (unlike Python/Julia) =========
  # There is no live interpreter for a C++ step, so there is nothing like
  # `env`/`env_manager`/`julia_project` to set: `depends` (below) is the only
  # environment-shaped argument, and it names Rcpp extension packages, not a
  # per-step language version/install. See QMD/installation.qmd and
  # QMD/pipeline.qmd, "No environment to choose".

  # =============== 2. Extension packages: RcppArmadillo (`depends`) ==========
  # `depends` adds a `// [[Rcpp::depends(pkg)]]` attribute ahead of the
  # script's own source, so sourceCpp() links the named extension package
  # (here, RcppArmadillo -- writing the attribute directly in the .cpp file
  # instead, as cpp/scripts/armadillo_demo.cpp also does in a comment, works
  # identically; `depends` is just a convenience). See QMD/pipeline.qmd,
  # "Extension packages".

  tar_target_cpp(
    name = armadillo_demo,
    script = p("cpp/scripts/armadillo_demo.cpp"),
    inputs = c(x = "body_mass_g"),
    post_script = p("R/post_armadillo.R"),
    depends = "RcppArmadillo",
    description = "Extension package (RcppArmadillo): mean/sd via arma::vec"
  ),

  # RcppParallel (parallel loops via TBB) is different from RcppArmadillo/
  # RcppEigen: it has a runtime threading component of its own. Confirmed a
  # crew worker has access to every core, not a restricted slice of one, so
  # this step is kept on deployment = "main" so it never runs concurrently
  # with another parallel-heavy step and oversubscribes the machine. See
  # QMD/pipeline.qmd, "Parallel computing with RcppParallel".
  tar_target(n_threads, RcppParallel::defaultNumThreads(),
    description = "Number of threads RcppParallel sees (every core, same as the main session)"),

  tar_target_cpp(
    name = parallel_demo,
    script = p("cpp/scripts/parallel_demo.cpp"),
    inputs = c(x = "body_mass_g", n_threads = "n_threads"),
    post_script = p("R/post_parallel_demo.R"),
    deployment = "main",
    description = "RcppParallel: z-score via parallelFor(), kept on deployment = 'main'"
  ),

  # ====== 3. Dynamic branching: compile once with tarpolyglot_map() =========
  # Plain map() recompiles the library in every branch (C++ has no live
  # interpreter to reuse). tarpolyglot_map() instead compiles it ONCE, in a
  # companion `cpp_branch_cpp_lib` target, and every branch just reloads
  # that compiled library. cpp_branch_plain (same script, plain map()) is
  # kept alongside it purely to make the difference measurable -- see
  # QMD/pipeline.qmd, "Compile once across branches", for the timing
  # comparison via tar_meta().

  tar_target_cpp(
    name = cpp_branch,
    script = p("cpp/scripts/mean_mass.cpp"),
    inputs = c(x = "body_mass_by_species"),
    post_script = p("R/post_mean_mass.R"),
    pattern = tarpolyglot_map(body_mass_by_species),
    iteration = "list",
    description = "Branching, compile ONCE (tarpolyglot_map): one C++ call per species"
  ),

  tar_target_cpp(
    name = cpp_branch_plain,
    script = p("cpp/scripts/mean_mass.cpp"),
    inputs = c(x = "body_mass_by_species"),
    post_script = p("R/post_mean_mass.R"),
    pattern = map(body_mass_by_species),
    iteration = "list",
    description = "Branching, plain map() for contrast: recompiles once PER species"
  ),

  # ===== 4. Several C++ steps in one pipeline: see QMD/pipeline.qmd =========
  # No special requirements: every tar_target_cpp() step above and below
  # compiles its own library independently, branching or not, and (following
  # the same fix Rust needed) compiled libraries never interfere with each
  # other even when several run on the same crew worker.

  # ============= 5. Compile once, reuse across OTHER steps ==================
  # compile_cpp_lib() / run_cpp_step_prebuilt() are the lower-level functions
  # tarpolyglot_map() itself uses. Called directly inside plain tar_target()s,
  # they let one compiled library serve several unrelated steps -- reused
  # here for both an object-mode step (cpp_reuse_a) and a file-mode step
  # (cpp_reuse_file), with no recompilation for either.

  tar_target(
    cpp_lib,
    tarpolyglot::compile_cpp_lib(p("cpp/scripts/mean_mass.cpp")),
    description = "Compile mean_mass.cpp ONCE; reused by cpp_reuse_a and cpp_reuse_file below"
  ),

  tar_target(
    cpp_reuse_a,
    tarpolyglot::run_cpp_step_prebuilt(
      cpp_lib, post_script = p("R/post_mean_mass.R"), inputs = list(x = body_mass_g)
    ),
    description = "Reuse cpp_lib (no recompile): mean_mass() over ALL penguins"
  ),

  tar_target(
    cpp_reuse_file,
    tarpolyglot::run_cpp_step_prebuilt(
      cpp_lib, post_script = p("R/post_mean_mass_file.R"),
      inputs = list(x = bill_length_mm), output = "file"
    ),
    format = "file",
    description = "Reuse cpp_lib (no recompile) AND write the result to a file"
  ),

  # ================ 6. Multiple C++ functions in one step ===================
  # cpp/scripts/stats_pair.cpp defines two // [[Rcpp::export]] functions;
  # both are in scope in the post-script.

  tar_target_cpp(
    name = cpp_multi_fn,
    script = p("cpp/scripts/stats_pair.cpp"),
    inputs = c(x = "body_mass_g"),
    post_script = p("R/post_stats_pair.R"),
    description = "One script, two exported functions (mean_vec + sd_vec), one step"
  ),

  # ============ 7. Bringing an R function into C++ (Rcpp::Function) =========
  # cpp/scripts/callback_demo.cpp declares an `Rcpp::Function` parameter; the
  # post-script passes R's own `mean()` straight in as an ordinary argument
  # -- no pre-script or special tarpolyglot plumbing needed for this, unlike
  # the `to_py`/`to_jl` hand-off Python/Julia use. See QMD/pipeline.qmd,
  # "Bringing an R function into C++".

  tar_target_cpp(
    name = callback_demo,
    script = p("cpp/scripts/callback_demo.cpp"),
    inputs = c(x = "body_mass_g"),
    post_script = p("R/post_callback.R"),
    description = "Passing an R function (mean()) into C++ as an Rcpp::Function callback"
  ),

  # ===================== Scripts vs. inline code =============================
  # As with Python/Julia/Rust: a script file (every target above), fully
  # inline via tar_code(), or inline C++ text assembled with glue() at
  # DAG-build time. See QMD/pipeline.qmd, "Scripts or inline code".

  tar_target_cpp(
    name = script_inline,
    inputs = c(x = "body_mass_g"),
    script = tar_code(
      "#include <Rcpp.h>\n// [[Rcpp::export]]\ndouble inline_mean(std::vector<double> x) { double s = 0; for (double v : x) s += v; return s / x.size(); }"
    ),
    post_script = tar_code({ round(inline_mean(x), 1) }),
    description = "Script: fully inline via tar_code() (no .cpp/.R files at all)"
  ),

  {
    # glue::glue() runs HERE, once, when _targets.R is sourced to build the
    # pipeline's DAG: it is not re-run per pipeline execution, and it has no
    # access to upstream target *values* (only to `fn_name`, already known
    # when this file is sourced). Literal C++ braces are doubled ({{ }})
    # where glue would otherwise try to interpolate them. See
    # QMD/pipeline.qmd, "Scripts or inline code".
    fn_name <- "glue_mean"
    inline_code <- glue::glue(
      "#include <Rcpp.h>\n// [[Rcpp::export]]\ndouble {fn_name}(std::vector<double> x) {{ double s = 0; for (double v : x) s += v; return s / x.size(); }}"
    )

    tar_target_cpp(
      name = script_inline_glue,
      inputs = c(x = "body_mass_g"),
      script = tar_code(inline_code),
      post_script = tar_code({ round(glue_mean(x), 1) }),
      description = "Script: inline C++ text assembled with glue() at DAG-build time"
    )
  }
)
