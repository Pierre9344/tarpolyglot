# `species_df` (a pandas DataFrame already filtered to one species) was
# pushed from R by the pre-script. One call to this script runs per branch
# under `pattern = map(...)`.
result = {
    "species": species_df["species"].iloc[0],
    "n": int(len(species_df)),
    "mean_body_mass_g": float(species_df["body_mass_g"].mean()),
}
