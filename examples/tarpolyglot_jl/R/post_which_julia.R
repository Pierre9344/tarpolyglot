res <- jl_get("result")
data.frame(
  julia_executable = res$julia_executable,
  julia_version = res$julia_version,
  n_rows = res$n_rows
)
