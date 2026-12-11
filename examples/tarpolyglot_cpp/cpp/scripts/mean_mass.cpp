// `x` is bound from inputs: either one species' body_mass_g values (under
// branching) or the full vector (when reused directly, see _targets.R).
#include <Rcpp.h>
using namespace Rcpp;

// [[Rcpp::export]]
double mean_mass(std::vector<double> x) {
  double s = 0;
  for (double v : x) s += v;
  return s / x.size();
}
