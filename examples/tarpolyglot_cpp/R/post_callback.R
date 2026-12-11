# `apply_r_function` is compiled from cpp/scripts/callback_demo.cpp; it takes
# an ordinary R function as its second argument (an `Rcpp::Function`
# parameter in the C++ signature) and calls it back from compiled code.
# Passing R's own `mean()` here -- any R closure works the same way, no
# tarpolyglot-specific plumbing needed to hand it over.
round(apply_r_function(x, mean), 1)
