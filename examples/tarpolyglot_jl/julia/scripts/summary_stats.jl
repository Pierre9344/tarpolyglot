# `df` (a DataFrames.DataFrame) was pushed from R by the pre-script (see
# R/pre_push_penguins.R). Keep the computation intentionally simple: a
# per-species mean of two measurements, using only base Julia + Statistics
# (both ship with Julia, nothing to install or precompile).
using Statistics

result = Dict(
    sp => Dict(
        "bill_length_mm" => round(mean(df.bill_length_mm[df.species .== sp]), digits = 1),
        "body_mass_g" => round(mean(df.body_mass_g[df.species .== sp]), digits = 1),
    ) for sp in unique(df.species)
)
