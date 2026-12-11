using Distributed
addprocs(n_workers)
@everywhere zscore_one(v, m, sd) = (v - m) / sd

m = sum(x) / length(x)
sd = sqrt(sum((v - m)^2 for v in x) / (length(x) - 1))
z = pmap(v -> zscore_one(v, m, sd), x)

mean_z = sum(z) / length(z)
sd_z = sqrt(sum((v - mean_z)^2 for v in z) / (length(z) - 1))
result = Dict("n_workers" => n_workers, "mean_z" => mean_z, "sd_z" => sd_z)
