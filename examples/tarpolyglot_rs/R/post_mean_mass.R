# `mean_mass` is the compiled Rust function; `x` is bound from inputs. Shared
# by rs_branch, rs_branch_plain (per-species) and rs_reuse_a (all penguins).
round(mean_mass(x), 1)
