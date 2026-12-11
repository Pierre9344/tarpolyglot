# `df` (a DataFrames.DataFrame, auto-converted from the R data.frame pushed in
# the pre-script) is bound. Reporting the interpreter identity alongside a
# tiny computation proves which environment actually ran the step.
species_counts = Dict(sp => sum(df.species .== sp) for sp in unique(df.species))
result = Dict(
    "julia_executable" => Sys.BINDIR,
    "julia_version" => string(VERSION),
    "n_rows" => length(df.species),
    "species_counts" => species_counts,
)
