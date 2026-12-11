RcppParallel::setThreadOptions(numThreads = n_threads)
z <- parallel_zscore(x, mean(x), sd(x))
list(n_threads = n_threads, mean_z = mean(z), sd_z = sd(z))
