import sys

# `df` (a pandas DataFrame) was pushed from R by the pre-script. Reporting the
# interpreter identity alongside a tiny computation proves which environment
# actually ran the step.
result = {
    "python_executable": sys.executable,
    "python_version": sys.version.split()[0],
    "n_rows": int(len(df)),
    "species_counts": df["species"].value_counts().to_dict(),
}
