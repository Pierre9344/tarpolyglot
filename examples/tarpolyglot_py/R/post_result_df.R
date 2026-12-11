# `result` is a Python dict of dicts: {species: {measurement: value, ...}, ...}.
# py_get() converts it to a named R list; reshape it into a tidy data.frame.
res <- py_get("result")
data.frame(
  species = names(res),
  do.call(rbind, lapply(res, function(x) as.data.frame(x, stringsAsFactors = FALSE))),
  row.names = NULL
)
