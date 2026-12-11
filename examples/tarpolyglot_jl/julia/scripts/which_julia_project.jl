# Like which_julia.jl, but also calls Example.domath() -- available here only
# because this target's `julia_packages = "Example"` pre-loaded it (see
# _targets.R, `env_project`). That call fails on the other environment-choice
# targets, which never load Example.
species_counts = Dict(sp => sum(df.species .== sp) for sp in unique(df.species))
result = Dict(
    "julia_executable" => Sys.BINDIR,
    "julia_version" => string(VERSION),
    "n_rows" => length(df.species),
    "species_counts" => species_counts,
    "example_domath_21" => Example.domath(21),
)
