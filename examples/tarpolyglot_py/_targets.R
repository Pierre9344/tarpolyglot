# _targets.R -- tarpolyglot_py: a worked example of tar_target_py() using the
# palmerpenguins dataset. See QMD/ for a guided tour (run `quarto render`,
# or open QMD/index.qmd).
#
# Run with: targets::tar_make()   (from this project's root directory)

library(targets)
library(tarpolyglot)
library(glue)

# A crew controller gives every Python step its own fresh worker process
# (tasks_max = 1, the polyglot_controller() default), so different targets can
# use different Python environments/versions without interfering with each
# other. Ordinary R targets stay on the main process (deployment = "main");
# each Python target below opts back into a worker (deployment = "worker").
# See vignette("get_started", package = "tarpolyglot"), "Parallelism and
# isolation with crew".
#
# Two complementary log setups, both demonstrated here:
#   - `log`: a tarpolyglot::polyglot_log() giving each Python step its own
#     <step name>.out / <step name>.err file under logs/python/, with a
#     header (step name, date, resolved interpreter version/path, whether an
#     explicit environment was used).
#   - `options_local`: crew's own process-level log_directory, which also
#     captures ordinary R-level output (pre/post-script messages, warnings)
#     for each worker, not just the foreign step's own print output.
tar_option_set(
  packages = character(0),
  controller = tarpolyglot::polyglot_controller(
    workers = 4L,
    log = tarpolyglot::polyglot_log(stdout = "./logs/python/out", stderr = "./logs/python/err"),
    options_local = crew::crew_options_local(log_directory = "./logs/crew/")
  ),
  deployment = "main"
)

# Anchor paths to the project root so they resolve the same way regardless of
# which worker process a step happens to run in.
proj <- normalizePath(getwd(), winslash = "/")
p <- function(...) file.path(proj, ...)

venv_env <- p("python/envs/venv_env")     # plain `python -m venv`, system Python 3.14
uv_env <- p("python/envs/uv_env")         # `uv venv --python 3.12`
poetry_env <- p("python/envs/poetry_env") # poetry project, its venv pinned to Python 3.12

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

  # Two things matter here for the Python steps below, not just tidiness:
  # dropping the incomplete rows and casting the measurement columns to double
  # avoid a real reticulate conversion pitfall (an R *integer* column with an
  # NA is not the same as a *double* column with an NA -- see the "Moving
  # data" page, "A conversion pitfall: integer NAs").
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

  # ================ 1. Choosing the Python environment/version ==============
  # Four ways to pick the interpreter: three pre-built environments (venv, uv,
  # poetry), and tarpolyglot's own `python_version` for when you just want a
  # version, no environment to manage. See vignette("python"), "Choosing the
  # Python environment", and QMD/installation.qmd for how these were built.

  tar_target_py(
    name = env_venv,
    script = p("python/scripts/which_python.py"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_which_python.R"),
    env_manager = "venv",
    env = venv_env,
    deployment = "worker",
    description = "Environment: plain venv (python -m venv), system Python 3.14"
  ),

  tar_target_py(
    name = env_uv,
    script = p("python/scripts/which_python.py"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_which_python.R"),
    env_manager = "uv",
    env = uv_env,
    deployment = "worker",
    description = "Environment: uv venv, pinned to Python 3.12 (uv venv --python 3.12)"
  ),

  tar_target_py(
    name = env_poetry,
    script = p("python/scripts/which_python.py"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_which_python.R"),
    env_manager = "poetry",
    env = poetry_env,
    deployment = "worker",
    description = "Environment: poetry project, its venv pinned to Python 3.12"
  ),

  tar_target_py(
    name = env_pin_version,
    script = p("python/scripts/which_python_stdlib.py"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_values.R"),
    post_script = p("R/post_which_python_stdlib.R"),
    python_version = "3.12",
    deployment = "worker",
    description = "Environment: python_version = '3.12' (ephemeral, uv-provisioned, no venv to manage)"
  ),

  # ===================== 2. Scripts vs. inline code ==========================
  # The same computation, three ways: a .py file with R pre/post script files;
  # fully inline via tar_code(); and inline Python text built with glue() at
  # DAG-build time. See QMD/pipeline.qmd, "Scripts or inline code".

  tar_target_py(
    name = script_file,
    script = p("python/scripts/summary_stats.py"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_result_df.R"),
    env_manager = "venv",
    env = venv_env,
    deployment = "worker",
    description = "Script: a .py file + R pre/post script files (per-species summary)"
  ),

  tar_target_py(
    name = script_inline,
    inputs = c(df = "penguins"),
    pre_script = tar_code({ to_py <- list(df = df) }),
    script = tar_code("result = float(df['body_mass_g'].mean())"),
    post_script = tar_code({ data.frame(mean_body_mass_g = round(py_get("result"), 1)) }),
    env_manager = "venv",
    env = venv_env,
    deployment = "worker",
    description = "Script: fully inline via tar_code() (no .py/.R files at all)"
  ),

  {
    # glue::glue() runs HERE, once, when _targets.R is sourced to build the
    # pipeline's DAG (i.e. on every tar_make(), but the SAME text for every
    # branch if this were under a pattern): it is not re-run per pipeline
    # execution step, and it cannot vary by upstream *data* the way `inputs`
    # can. `measurement_col` never leaks outside this block. See
    # QMD/pipeline.qmd, "Scripts or inline code".
    measurement_col <- "flipper_length_mm"
    inline_code <- glue::glue("result = float(df['{measurement_col}'].mean())")

    tar_target_py(
      name = script_inline_glue,
      inputs = c(df = "penguins"),
      pre_script = tar_code({ to_py <- list(df = df) }),
      script = tar_code(inline_code),
      post_script = tar_code({
        data.frame(measurement = "flipper_length_mm", mean_value = round(py_get("result"), 1))
      }),
      env_manager = "venv",
      env = venv_env,
      deployment = "worker",
      description = "Script: inline Python text assembled with glue() at DAG-build time"
    )
  },

  # ================ 3. Moving data from Python back to R =====================
  # `retrieve` pulls a Python variable directly, no post-script needed. See
  # `script_file` above for the post-script alternative (reshape, several
  # variables). See QMD/pipeline.qmd, "Moving data".

  tar_target_py(
    name = py_retrieve,
    inputs = c(df = "penguins"),
    pre_script = tar_code({ to_py <- list(df = df) }),
    script = tar_code("result = float(df['bill_length_mm'].mean())"),
    retrieve = "result",
    env_manager = "venv",
    env = venv_env,
    deployment = "worker",
    description = "Python → R: retrieve = 'result' pulls a Python variable directly"
  ),

  # ==================== 4. Saving results: file vs R object ==================
  # `script_file` above already returns an R object (a data.frame). Here the
  # Python script writes a CSV to disk instead, and output = "file" tracks it.

  tar_target_py(
    name = py_file,
    script = p("python/scripts/write_csv.py"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_files.R"),
    output = "file",
    env_manager = "venv",
    env = venv_env,
    deployment = "worker",
    description = "Save as file: Python writes one CSV per species; output = 'file' tracks all of them"
  ),

  # ========================= 5. Dynamic branching ============================
  # `inputs` are real dependencies, so `pattern` branches them: one Python
  # call per species, each on its own crew worker.

  tar_target(
    species_split,
    split(penguins, penguins$species),
    iteration = "list",
    description = "One data.frame per species, for branching"
  ),

  tar_target_py(
    name = py_branch,
    script = p("python/scripts/branch_species.py"),
    inputs = c(species_df = "species_split"),
    pre_script = p("R/pre_push_species.R"),
    post_script = p("R/post_branch.R"),
    pattern = map(species_split),
    iteration = "list",
    env_manager = "venv",
    env = venv_env,
    deployment = "worker",
    description = "Dynamic branching: one Python call per species (pattern = map())"
  ),

  # ===================== 6. Parallel computing (multiprocessing) =============
  # Python's own multiprocessing / ProcessPoolExecutor work correctly through
  # run_py_step(), confirmed both in the main session and inside a real crew
  # worker, but only when the pool is created at the TOP LEVEL of the script
  # (guarded by if __name__ == "__main__":), not deferred to a function a
  # post_script calls later -- that shape breaks on Windows, see
  # vignette("python"), "Parallel computing (multiprocessing)". Kept on
  # deployment = "main" for the same oversubscription reason as the C++
  # RcppParallel demo: a crew worker sees every core, not a restricted slice,
  # so several workers each spawning their own process pool at once can
  # oversubscribe the machine.

  tar_target(body_mass_g, penguins$body_mass_g,
    description = "All penguins' body_mass_g, as a plain numeric vector"),
  tar_target(n_workers, 4L, description = "Number of Python worker processes to spawn"),

  tar_target_py(
    name = py_parallel,
    script = p("python/scripts/parallel_zscore.py"),
    inputs = c(x = "body_mass_g", n_workers = "n_workers"),
    pre_script = p("R/pre_push_parallel.R"),
    retrieve = "result",
    env_manager = "venv",
    env = venv_env,
    deployment = "main",
    description = "Parallel computing: z-score via ProcessPoolExecutor, kept on deployment = 'main'"
  )
)
