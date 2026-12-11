# Reuses the same compiled `mean_mass` function as R/post_mean_mass.R, but
# writes the result to a file instead of returning an R object.
val <- mean_mass(x)
dir.create("rust_outputs", showWarnings = FALSE)
path <- "rust_outputs/mean_bill_length.txt"
writeLines(as.character(round(val, 2)), path)
path
