// Two #[extendr] functions in one script: both become R functions in scope
// in the post-script (see _targets.R's `rs_multi_fn` target).
#[extendr]
fn mean_vec(x: Vec<f64>) -> f64 {
    x.iter().sum::<f64>() / x.len() as f64
}

#[extendr]
fn sd_vec(x: Vec<f64>) -> f64 {
    let n = x.len() as f64;
    let m = x.iter().sum::<f64>() / n;
    (x.iter().map(|v| (v - m).powi(2)).sum::<f64>() / n).sqrt()
}
