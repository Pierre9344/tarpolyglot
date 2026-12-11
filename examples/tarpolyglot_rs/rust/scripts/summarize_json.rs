use serde_json::json;

// `x` is bound from inputs. Demonstrates a real crate dependency
// (serde_json) plus an extendr_api build feature ("serde"); see
// _targets.R's `deps_features_demo` target.
#[extendr]
fn summarize_json(x: Vec<f64>) -> String {
    let n = x.len() as f64;
    let mean = x.iter().sum::<f64>() / n;
    let sd = (x.iter().map(|v| (v - mean).powi(2)).sum::<f64>() / n).sqrt();
    json!({ "n": n, "mean": mean, "sd": sd }).to_string()
}
