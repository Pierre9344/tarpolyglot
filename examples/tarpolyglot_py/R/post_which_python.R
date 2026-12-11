res <- py_get("result")
data.frame(
  python_executable = res$python_executable,
  python_version = res$python_version,
  n_rows = res$n_rows
)
