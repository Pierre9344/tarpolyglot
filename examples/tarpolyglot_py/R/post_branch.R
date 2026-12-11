res <- py_get("result")
data.frame(
  species = res$species,
  n = res$n,
  mean_body_mass_g = round(res$mean_body_mass_g, 1)
)
