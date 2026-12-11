# _targets.R -- tarpolyglot_jl: a worked example of tar_target_jl() using the
# palmerpenguins dataset. See QMD/ for a guided tour (run `quarto render`,
# or open QMD/index.qmd).
#
# Run with: targets::tar_make()   (from this project's root directory)

library(targets)
library(tarpolyglot)
library(glue)

# A crew controller gives every Julia step its own fresh worker process
# (tasks_max = 1, the polyglot_controller() default), so different targets can
# use different Julia versions/projects without interfering with each other.
# Ordinary R targets stay on the main process (deployment = "main"); each
# Julia target below opts back into a worker (deployment = "worker"). See
# vignette("get_started", package = "tarpolyglot"), "Parallelism and
# isolation with crew".
#
# Two complementary log setups, both demonstrated here:
#   - `log`: a tarpolyglot::polyglot_log() giving each Julia step its own
#     <step name>.out / <step name>.err file under logs/julia/, with a
#     header (step name, date, resolved Julia version/path, whether an
#     explicit julia_project was used).
#   - `options_local`: crew's own process-level log_directory, which also
#     captures ordinary R-level output (pre/post-script messages, warnings)
#     for each worker, not just the foreign step's own print output.
tar_option_set(
  packages = character(0),
  controller = tarpolyglot::polyglot_controller(
    workers = 4L,
    log = tarpolyglot::polyglot_log(stdout = "./logs/julia/out", stderr = "./logs/julia/err"),
    options_local = crew::crew_options_local(log_directory = "./logs/crew/")
  ),
  deployment = "main"
)

# Anchor paths to the project root so they resolve the same way regardless of
# which worker process a step happens to run in.
proj <- normalizePath(getwd(), winslash = "/")
p <- function(...) file.path(proj, ...)

example_project <- p("julia/envs/example_project") # Project.toml + Manifest.toml, Example.jl added

# .Rprofile already points Julia at the project-local depot; this repeats it so the
# pipeline also works in a session that never read it (R --vanilla, or a worker
# started from another directory). Setting it twice to the same value is harmless.
Sys.setenv(JULIA_DEPOT_PATH = p("julia/depot"))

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

  # Casting the measurement columns to double is not strictly required for
  # Julia the way it was for Python (JuliaCall/DataFrames.jl represents a
  # missing value correctly regardless of the column's numeric type -- see
  # the "Moving data" page). It is kept here anyway for a fair comparison
  # with the same computation across tarpolyglot_py / tarpolyglot_jl / (soon)
  # tarpolyglot_rs, and because dropping the 2 incomplete rows keeps every
  # script's output directly comparable across all three example projects.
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

  # ================ 1. Choosing the Julia install and project ================
  # Three ways to pick the Julia environment: the default discovered on PATH;
  # a specific juliaup-managed version; and a pinned project (Project.toml +
  # Manifest.toml) with packages `using`d before the script runs. Unlike
  # Python, there is no separate family of environment managers here: juliaup
  # manages *versions*, and a project folder manages *packages* -- the two
  # concerns are independent and compose directly through `julia_version` and
  # `julia_project` / `julia_packages`. See vignette("julia"), "Choosing the
  # Julia install and project", and QMD/installation.qmd for how
  # julia/envs/example_project was built.

  tar_target_jl(
    name = env_default,
    script = p("julia/scripts/which_julia.jl"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_which_julia.R"),
    deployment = "worker",
    description = "Environment: Julia discovered on PATH, global environment (no julia_version/julia_project)"
  ),

  tar_target_jl(
    name = env_version,
    script = p("julia/scripts/which_julia.jl"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_which_julia.R"),
    julia_version = "1.10",
    deployment = "worker",
    description = "Environment: julia_version = '1.10' (a specific juliaup-managed version)"
  ),

  tar_target_jl(
    name = env_project,
    script = p("julia/scripts/which_julia_project.jl"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_which_julia_project.R"),
    julia_project = example_project,
    julia_packages = "Example",
    deployment = "worker",
    description = "Environment: julia_project + julia_packages = 'Example' (a pinned, reproducible project)"
  ),

  # ===================== 2. Scripts vs. inline code ==========================
  # The same computation, three ways: a .jl file with R pre/post script files;
  # fully inline via tar_code(); and inline Julia text built with glue() at
  # DAG-build time. See QMD/pipeline.qmd, "Scripts or inline code".

  tar_target_jl(
    name = script_file,
    script = p("julia/scripts/summary_stats.jl"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_result_df.R"),
    deployment = "worker",
    description = "Script: a .jl file + R pre/post script files (per-species summary)"
  ),

  tar_target_jl(
    name = script_inline,
    inputs = c(df = "penguins"),
    pre_script = tar_code({ to_jl <- list(df = df) }),
    script = tar_code("result = round(sum(df.body_mass_g) / length(df.body_mass_g), digits = 1)"),
    post_script = tar_code({ data.frame(mean_body_mass_g = jl_get("result")) }),
    deployment = "worker",
    description = "Script: fully inline via tar_code() (no .jl/.R files at all)"
  ),

  {
    # glue::glue() runs HERE, once, when _targets.R is sourced to build the
    # pipeline's DAG (i.e. on every tar_make(), but the SAME text for every
    # branch if this were under a pattern): it is not re-run per pipeline
    # execution step, and it cannot vary by upstream *data* the way `inputs`
    # can. `measurement_col` never leaks outside this block. See
    # QMD/pipeline.qmd, "Scripts or inline code".
    measurement_col <- "flipper_length_mm"
    inline_code <- glue::glue(
      "result = round(sum(df.{measurement_col}) / length(df.{measurement_col}), digits = 1)"
    )

    tar_target_jl(
      name = script_inline_glue,
      inputs = c(df = "penguins"),
      pre_script = tar_code({ to_jl <- list(df = df) }),
      script = tar_code(inline_code),
      post_script = tar_code({
        data.frame(measurement = "flipper_length_mm", mean_value = jl_get("result"))
      }),
      deployment = "worker",
      description = "Script: inline Julia text assembled with glue() at DAG-build time"
    )
  },

  # ================ 3. Moving data from Julia back to R ======================
  # `retrieve` pulls a Julia variable directly, no post-script needed. See
  # `script_file` above for the post-script alternative (reshape, several
  # variables). See QMD/pipeline.qmd, "Moving data".

  tar_target_jl(
    name = jl_retrieve,
    inputs = c(df = "penguins"),
    pre_script = tar_code({ to_jl <- list(df = df) }),
    script = tar_code("result = sum(df.bill_length_mm) / length(df.bill_length_mm)"),
    retrieve = "result",
    deployment = "worker",
    description = "Julia → R: retrieve = 'result' pulls a Julia variable directly"
  ),

  # ==================== 4. Saving results: file vs R object ==================
  # `script_file` above already returns an R object (a data.frame). Here the
  # Julia script writes a CSV per species to disk instead, and output = "file"
  # tracks all of them.

  tar_target_jl(
    name = jl_file,
    script = p("julia/scripts/write_csv.jl"),
    inputs = c(df = "penguins"),
    pre_script = p("R/pre_push_penguins.R"),
    post_script = p("R/post_files.R"),
    output = "file",
    deployment = "worker",
    description = "Save as file: Julia writes one CSV per species; output = 'file' tracks all of them"
  ),

  # ========================= 5. Dynamic branching ============================
  # `inputs` are real dependencies, so `pattern` branches them: one Julia call
  # per species, each on its own crew worker.

  tar_target(
    species_split,
    split(penguins, penguins$species),
    iteration = "list",
    description = "One data.frame per species, for branching"
  ),

  tar_target_jl(
    name = jl_branch,
    script = p("julia/scripts/branch_species.jl"),
    inputs = c(species_df = "species_split"),
    pre_script = p("R/pre_push_species.R"),
    post_script = p("R/post_branch.R"),
    pattern = map(species_split),
    iteration = "list",
    deployment = "worker",
    description = "Dynamic branching: one Julia call per species (pattern = map())"
  ),

  # ===================== 6. Parallel computing (Distributed) =================
  # Threads.@threads does NOT work through JuliaCall: Threads.nthreads() stays
  # at 1 regardless of JULIA_NUM_THREADS, a limitation of how JuliaCall embeds
  # Julia. Distributed (addprocs() + pmap()) works correctly instead, confirmed
  # both in the main session and inside a real crew worker. Kept on
  # deployment = "main" for the same oversubscription reason as the C++/Python
  # demos: a crew worker sees every core, not a restricted slice, so several
  # workers each calling addprocs() at once can oversubscribe the machine. See
  # vignette("julia"), "Parallel computing (Distributed, not Threads)".

  tar_target(body_mass_g, penguins$body_mass_g,
    description = "All penguins' body_mass_g, as a plain numeric vector"),
  tar_target(n_workers, 4L, description = "Number of Julia worker processes to spawn"),

  tar_target_jl(
    name = jl_parallel,
    script = p("julia/scripts/parallel_zscore.jl"),
    inputs = c(x = "body_mass_g", n_workers = "n_workers"),
    pre_script = p("R/pre_push_parallel.R"),
    retrieve = "result",
    deployment = "main",
    description = "Parallel computing: z-score via Distributed.pmap(), kept on deployment = 'main'"
  )
)
