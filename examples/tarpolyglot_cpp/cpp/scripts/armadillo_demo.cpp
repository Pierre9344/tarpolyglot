// Demonstrates an Rcpp extension package (RcppArmadillo): declared here via
// the `// [[Rcpp::depends(RcppArmadillo)]]` attribute -- tarpolyglot passes
// the source through to Rcpp::sourceCpp() unchanged, so this needs no
// special handling (equivalently, pass `depends = "RcppArmadillo"` to
// tar_target_cpp() instead of writing the attribute here; see
// _targets.R's `armadillo_demo` target for both).
// [[Rcpp::depends(RcppArmadillo)]]
#include <RcppArmadillo.h>
using namespace Rcpp;

// [[Rcpp::export]]
Rcpp::List summarize_arma(arma::vec x) {
  return Rcpp::List::create(
    Rcpp::Named("n") = (double)x.n_elem,
    Rcpp::Named("mean") = arma::mean(x),
    Rcpp::Named("sd") = arma::stddev(x)
  );
}
