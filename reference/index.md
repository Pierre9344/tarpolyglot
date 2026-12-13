# Package index

## Package overview

- [`tarpolyglot`](https://pierre9344.github.io/tarpolyglot/reference/tarpolyglot-package.md)
  [`tarpolyglot-package`](https://pierre9344.github.io/tarpolyglot/reference/tarpolyglot-package.md)
  : tarpolyglot: run Python, Julia, Rust, and C++ as targets pipeline
  steps

## Target constructors

Build a targets step that runs Python, Julia, Rust, or C++. The
non-`_raw` forms use non-standard evaluation on `name`/`pattern` for
direct use in `_targets.R`; the `_raw` forms take a string `name` for
use inside targets factories.

- [`tar_target_cpp()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_cpp.md)
  : Target that runs a C++ script
- [`tar_target_cpp_raw()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_cpp_raw.md)
  : Target that runs a C++ script (raw / factory form)
- [`tar_target_py()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_py.md)
  : Target that runs a Python script
- [`tar_target_py_raw()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_py_raw.md)
  : Target that runs a Python script (raw / factory form)
- [`tar_target_jl()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_jl.md)
  : Target that runs a Julia script
- [`tar_target_jl_raw()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_jl_raw.md)
  : Target that runs a Julia script (raw / factory form)
- [`tar_target_rs()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_rs.md)
  : Target that runs a Rust script
- [`tar_target_rs_raw()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_rs_raw.md)
  : Target that runs a Rust script (raw / factory form)

## Supplying a step’s code

Give a constructor its `script`, `pre_script`, or `post_script`: either
inline code written directly in `_targets.R`, or a reference to an
upstream `format = "file"` target so that editing the file on disk
re-runs the step.

- [`tar_code()`](https://pierre9344.github.io/tarpolyglot/reference/tar_code.md)
  : Inline code for a tarpolyglot step

- [`tar_target_path()`](https://pierre9344.github.io/tarpolyglot/reference/tar_target_path.md)
  :

  Track a script argument as a `targets` dependency

## Parallel execution and logging

A `crew` controller preconfigured for per-step interpreter isolation,
and the per-step stdout/stderr logging it carries to every worker it
launches. Both are passed to the pipeline rather than to an individual
step.

- [`polyglot_controller()`](https://pierre9344.github.io/tarpolyglot/reference/polyglot_controller.md)
  : A crew controller preconfigured for polyglot isolation
- [`polyglot_log()`](https://pierre9344.github.io/tarpolyglot/reference/polyglot_log.md)
  : Configure per-step stdout/stderr logging

## Diagnostics

Report whether the Python, Julia, Rust, and C++ toolchains are
reachable, which versions are installed, and which one each constructor
would use. Run at the console, not from a pipeline.

- [`toolchain_check()`](https://pierre9344.github.io/tarpolyglot/reference/toolchain_check.md)
  : Diagnose the Python, Julia, Rust, and C++ toolchains

## Branching patterns

Dynamic-branching pattern helpers that mirror the `targets` patterns but
compile once per pattern and reuse the result across branches: the Rust
crate in a `<name>_rust_lib` target, the C++ library in a
`<name>_cpp_lib` target. On the Python/Julia constructors they fall back
to the plain `targets` pattern, since a live interpreter has nothing to
compile.

- [`tarpolyglot_map()`](https://pierre9344.github.io/tarpolyglot/reference/tarpolyglot_map.md)
  : Dynamic-branching map that compiles Rust/C++ once
- [`tarpolyglot_cross()`](https://pierre9344.github.io/tarpolyglot/reference/tarpolyglot_cross.md)
  : Dynamic-branching cross that compiles Rust once
- [`tarpolyglot_slice()`](https://pierre9344.github.io/tarpolyglot/reference/tarpolyglot_slice.md)
  : Dynamic-branching slice that compiles Rust once
- [`tarpolyglot_head()`](https://pierre9344.github.io/tarpolyglot/reference/tarpolyglot_head.md)
  : Dynamic-branching head that compiles Rust once
- [`tarpolyglot_tail()`](https://pierre9344.github.io/tarpolyglot/reference/tarpolyglot_tail.md)
  : Dynamic-branching tail that compiles Rust once
- [`tarpolyglot_sample()`](https://pierre9344.github.io/tarpolyglot/reference/tarpolyglot_sample.md)
  : Dynamic-branching sample that compiles Rust once

## Step workers

Worker functions the constructors call at pipeline run time. Documented
because the constructor pages link to them; you do not normally call
them directly.

- [`run_cpp_step()`](https://pierre9344.github.io/tarpolyglot/reference/run_cpp_step.md)
  : Execute a C++ step (worker behind tar_target_cpp)
- [`run_py_step()`](https://pierre9344.github.io/tarpolyglot/reference/run_py_step.md)
  : Execute a Python step (worker behind tar_target_py)
- [`run_jl_step()`](https://pierre9344.github.io/tarpolyglot/reference/run_jl_step.md)
  : Execute a Julia step (worker behind tar_target_jl)
- [`run_rs_step()`](https://pierre9344.github.io/tarpolyglot/reference/run_rs_step.md)
  : Execute a Rust step (worker behind tar_target_rs)
- [`compile_cpp_lib()`](https://pierre9344.github.io/tarpolyglot/reference/compile_cpp_lib.md)
  : Compile a C++ step once for reuse across branches (worker behind
  tarpolyglot_map)
- [`run_cpp_step_prebuilt()`](https://pierre9344.github.io/tarpolyglot/reference/run_cpp_step_prebuilt.md)
  : Run a C++ step from a pre-compiled library (worker behind
  tarpolyglot_map)
- [`compile_rs_lib()`](https://pierre9344.github.io/tarpolyglot/reference/compile_rs_lib.md)
  : Compile a Rust step once for reuse across branches (worker behind
  tarpolyglot_map)
- [`run_rs_step_prebuilt()`](https://pierre9344.github.io/tarpolyglot/reference/run_rs_step_prebuilt.md)
  : Run a Rust step from a pre-compiled library (worker behind
  tarpolyglot_map)
