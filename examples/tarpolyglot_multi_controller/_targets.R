# _targets.R -- tarpolyglot_multi_controller: a minimal example showing how
# to route different targets to different crew controllers in the same
# pipeline. Deliberately small (no dataset, no Quarto site): the only thing
# this project demonstrates is the controller routing itself. See
# vignette("get_started", package = "tarpolyglot"), "Parallelism and
# isolation with crew", "Foreign and R steps on different workers" for the
# full write-up of this pattern.
#
# Run with: targets::tar_make()   (from this project's root directory)

library(targets)
library(tarpolyglot)

# Why two controllers instead of one:
#   - Python/Julia/Rust steps need process-level isolation (reticulate/
#     JuliaCall bind a single interpreter per session), so they run on
#     tarpolyglot::polyglot_controller() workers.
#   - Plain R targets have no such constraint. Routing them through the same
#     polyglot_controller() would still work, but every R target would then
#     also pay for a fresh worker process per target (tasks_max = 1),
#     instead of running in-process or on a lighter-weight R-only pool.
# crew::crew_controller_group() combines named controllers into one object
# that targets::tar_option_set(controller = ...) accepts; each target then
# picks a controller by name via `resources`.
tar_option_set(
  controller = crew::crew_controller_group(
    # Ordinary R targets: a plain crew controller, no per-task interpreter
    # reset needed, so tasks_max is left at its (much higher) crew default.
    crew::crew_controller_local(name = "rmain", workers = 2L),
    # tarpolyglot's own steps: tasks_max = 1 (polyglot_controller()'s
    # default) gives every Python step a fresh interpreter.
    tarpolyglot::polyglot_controller(name = "poly", workers = 2L)
  ),
  # Sets "rmain" as the pipeline-wide default, so only the Python target
  # below needs to say which controller it wants; everything else falls
  # back to "rmain" automatically.
  resources = tar_resources(crew = tar_resources_crew(controller = "rmain"))
)

list(
  # ---- Plain R targets: no `resources` needed, they use the "rmain" ------
  # ---- default set above. Both tar_target() and tar_target_raw() are ----
  # ---- shown, since both are ordinary `targets` constructors, unrelated --
  # ---- to tarpolyglot. -----------------------------------------------

  tar_target(
    n,
    10L,
    description = "Plain R target (tar_target()); runs on the 'rmain' controller"
  ),

  tar_target_raw(
    name = "values",
    command = quote(seq_len(n)),
    description = "Plain R target built with tar_target_raw(); also on 'rmain'"
  ),

  # ---- Python target: explicitly routed to the "poly" controller --------
  # ---- via `resources`. Inline code (tar_code()) keeps this project ----
  # ---- to a single file -- see vignette("python") for script-file and ---
  # ---- environment-selection options this minimal example skips. -------

  tar_target_py(
    name = py_mean,
    inputs = c(values = "values"),
    # `inputs` only binds `values` into this step's R-side environment;
    # `pre_script` is what actually hands it to Python (`to_py <- list(...)`
    # becomes top-level variables in Python's `__main__`).
    pre_script = tar_code({ to_py <- list(values = values) }),
    script = tar_code("result = float(sum(values)) / len(values)"),
    retrieve = "result",
    resources = tar_resources(crew = tar_resources_crew(controller = "poly")),
    description = "Python step (tar_target_py()); explicitly routed to the 'poly' controller"
  ),

  # ---- Back to a plain R target (the "rmain" default again), consuming --
  # ---- the Python result computed above. --------------------------------

  tar_target(
    report,
    sprintf("mean of 1:%d = %.1f (computed in Python, on a separate controller)", n, py_mean),
    description = "Plain R target consuming the Python result; on 'rmain'"
  )
)
