// Two exported functions in one script: both become R functions in scope in
// the post-script (see _targets.R's `cpp_multi_fn` target).
#include <Rcpp.h>
using namespace Rcpp;

// [[Rcpp::export]]
double mean_vec(std::vector<double> x) {
  double s = 0;
  for (double v : x) s += v;
  return s / x.size();
}

// [[Rcpp::export]]
double sd_vec(std::vector<double> x) {
  double n = x.size();
  double m = 0;
  for (double v : x) m += v;
  m /= n;
  double ss = 0;
  for (double v : x) ss += (v - m) * (v - m);
  return std::sqrt(ss / n);
}
