from concurrent.futures import ProcessPoolExecutor
from statistics import mean, stdev

def _zscore_one(args):
    v, m, sd = args
    return (v - m) / sd

if __name__ == "__main__":
    m = mean(x)
    sd = stdev(x)
    with ProcessPoolExecutor(max_workers=n_workers) as ex:
        z = list(ex.map(_zscore_one, [(v, m, sd) for v in x]))
    result = {"n_workers": n_workers, "mean_z": mean(z), "sd_z": stdev(z)}
