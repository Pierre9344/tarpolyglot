# `summarize_arma` is compiled from cpp/scripts/armadillo_demo.cpp (an
# RcppArmadillo extension-package demo); `x` is bound from inputs.
res <- summarize_arma(x)
data.frame(n = res$n, mean = round(res$mean, 1), sd = round(res$sd, 1))
