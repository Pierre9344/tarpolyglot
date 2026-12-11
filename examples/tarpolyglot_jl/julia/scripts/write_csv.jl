# `df` (a DataFrames.DataFrame) was pushed from R by the pre-script. Writes
# one CSV per species (several files from a single step) using DelimitedFiles
# (ships with Julia, nothing to install).
using DelimitedFiles

mkpath("julia_outputs")
cols = [:species, :island, :bill_length_mm, :bill_depth_mm, :flipper_length_mm, :body_mass_g, :sex, :year]
out_paths = String[]
for sp in unique(df.species)
    mask = df.species .== sp
    path = "julia_outputs/penguins_$(sp).csv"
    header = reshape(String.(cols), 1, :)
    data = Matrix(df[mask, cols])
    open(path, "w") do io
        writedlm(io, vcat(header, data), ',')
    end
    push!(out_paths, path)
end
