# `result` is a Julia Dict of Dicts: Dict(species => Dict(measurement => value, ...), ...).
# jl_get() converts it to a named R list; reshape it into a tidy data.frame.
res <- jl_get("result")
data.frame(
  species = names(res),
  do.call(rbind, lapply(res, function(x) as.data.frame(x, stringsAsFactors = FALSE))),
  row.names = NULL
)
