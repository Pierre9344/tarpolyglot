// [[Rcpp::depends(RcppParallel)]]
#include <RcppParallel.h>
#include <Rcpp.h>

struct ZScore : public RcppParallel::Worker {
  const std::vector<double> input;
  const double mean;
  const double sd;
  std::vector<double> output;
  ZScore(const std::vector<double>& input, double mean, double sd)
    : input(input), mean(mean), sd(sd), output(input.size()) {}
  void operator()(std::size_t begin, std::size_t end) {
    for (std::size_t i = begin; i < end; i++) {
      output[i] = (input[i] - mean) / sd;
    }
  }
};

// [[Rcpp::export]]
Rcpp::NumericVector parallel_zscore(std::vector<double> x, double mean, double sd) {
  ZScore worker(x, mean, sd);
  RcppParallel::parallelFor(0, x.size(), worker);
  return Rcpp::wrap(worker.output);
}
