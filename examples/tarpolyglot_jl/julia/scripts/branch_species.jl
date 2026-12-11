# `species_df` (a DataFrames.DataFrame already filtered to one species) was
# pushed from R by the pre-script. One call to this script runs per branch
# under `pattern = map(...)`.
using Statistics

result = Dict(
    "species" => species_df.species[1],
    "n" => length(species_df.species),
    "mean_body_mass_g" => round(mean(species_df.body_mass_g), digits = 1),
)
