# Both mean_vec() and sd_vec() are compiled from the same script
# (cpp/scripts/stats_pair.cpp); `x` is bound from inputs.
data.frame(
  mean_body_mass_g = round(mean_vec(x), 1),
  sd_body_mass_g = round(sd_vec(x), 1)
)
