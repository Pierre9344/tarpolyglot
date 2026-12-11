// `x` is bound from inputs: either one species' body_mass_g values (under
// branching) or the full vector (when reused directly, see _targets.R).
#[extendr]
fn mean_mass(x: Vec<f64>) -> f64 {
    x.iter().sum::<f64>() / x.len() as f64
}
