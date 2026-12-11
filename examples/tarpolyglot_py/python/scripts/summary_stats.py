# `df` (a pandas DataFrame) was pushed from R by the pre-script (see
# R/pre_push_penguins.R). Keep the computation intentionally simple: a
# groupby mean of three measurements, per species.
summary = (
    df.groupby("species")[["bill_length_mm", "bill_depth_mm", "body_mass_g"]]
    .mean()
    .round(1)
)
result = summary.to_dict(orient="index")
