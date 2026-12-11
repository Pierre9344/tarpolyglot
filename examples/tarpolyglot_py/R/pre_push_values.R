# `df` is bound from inputs = c(df = "penguins"). Push a plain numeric vector
# (not a data.frame) so this step needs no third-party Python package: it
# pairs with an ephemeral, pandas-free interpreter (see `env_pin_version` in
# _targets.R).
to_py <- list(values = df$body_mass_g)
