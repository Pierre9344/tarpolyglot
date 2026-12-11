import sys

# `values` (a plain list of floats) was pushed from R by the pre-script.
# Deliberately stdlib-only (no pandas import): this target uses `python_version`
# to pin just the interpreter version, with no persistent, pre-built
# environment to install packages into (see R/pre_push_values.R).
n = len(values)
mean_val = sum(values) / n if n else float("nan")
result = {
    "python_executable": sys.executable,
    "python_version": sys.version.split()[0],
    "n_values": n,
    "mean_body_mass_g": mean_val,
}
