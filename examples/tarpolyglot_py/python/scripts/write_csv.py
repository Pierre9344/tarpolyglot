import os

# `df` (a pandas DataFrame) was pushed from R by the pre-script. Writes one
# CSV per species (several files from a single step), instead of one combined
# file, to show that a step can return more than one path at once.
os.makedirs("python_outputs", exist_ok=True)
out_paths = []
for species, group in df.groupby("species"):
    path = f"python_outputs/penguins_{species}.csv"
    group.to_csv(path, index=False)
    out_paths.append(path)
