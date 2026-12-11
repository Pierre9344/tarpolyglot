// Demonstrates passing an R function into C++ (an `Rcpp::Function`
// parameter): `f` is called back from compiled code. No tarpolyglot-specific
// plumbing is needed for this -- `f` arrives as an ordinary post-script
// argument, exactly like `x`; see _targets.R's `callback_demo` target,
// which passes R's own `mean()`.
#include <Rcpp.h>
using namespace Rcpp;

// [[Rcpp::export]]
double apply_r_function(std::vector<double> x, Rcpp::Function f) {
  Rcpp::NumericVector rx(x.begin(), x.end());
  Rcpp::NumericVector result = f(rx);
  return result[0];
}
