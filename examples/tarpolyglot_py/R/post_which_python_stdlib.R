res <- py_get("result")
data.frame(
  python_executable = res$python_executable,
  python_version = res$python_version,
  n_values = res$n_values,
  mean_body_mass_g = round(res$mean_body_mass_g, 1)
)
