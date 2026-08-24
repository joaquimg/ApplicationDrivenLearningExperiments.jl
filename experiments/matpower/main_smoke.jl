# Serial smoke run for the matpower experiment.
#
# Exercises the same code path as main.jl -- data, model, pretrain, forecast
# units, ADL training -- on a small case with a short budget, WITHOUT MPI, so it
# can run on a laptop:
#
#     julia --project experiments/matpower/main_smoke.jl
#
# main.jl remains the real entry point and still runs under mpiexec.

import Parameters
using JuMP
import DelimitedFiles
import Random
using Statistics
import OffsetArrays: OffsetArray
using Flux
import NNlib
import Distributions
import JLD2

using ApplicationDrivenLearning

include(joinpath(@__DIR__, "..", "common", "solver.jl"))
include(joinpath(@__DIR__, "config_small.jl"))
include(joinpath(@__DIR__, "utils", "struct.jl"))
include(joinpath(@__DIR__, "utils", "data.jl"))
include(joinpath(@__DIR__, "utils", "model.jl"))

# Pretrain from scratch: the committed .jld2 states are keyed to the full-size
# case and to the pre-migration network layout.
pretrain = true
include(joinpath(@__DIR__, "utils", "pretrain.jl"))
include(joinpath(@__DIR__, "utils", "forecast_units.jl"))

ADL.set_forecast_model(model, build_forecast_units(nns))

ls_pred = model.forecast(X_train')'
ls_mse = sum((ls_pred' .- Y_train') .^ 2, dims = 1) |> mean
ls_cost = ADL.compute_cost(model, X_train, Y_dict_train)
println("SMOKE LS MSE:  $ls_mse")
println("SMOKE LS cost: $ls_cost")

# Serial gradient training. The MPI spelling used by main.jl is
# `parallel = ADL.MPIBackend(; finalize = false)`; omitting `parallel` runs
# in-process.
t0 = time()
sol = ADL.train!(
    model,
    X_train,
    Y_dict_train,
    ADL.Options(
        ADL.GradientMode;
        rule = Flux.Adam(LEARNING_RATE),
        epochs = N_EPOCHS,
        compute_cost_every = COMPUTE_EVERY,
        batch_size = BATCH_SIZE,
        time_limit = TIME_LIMIT,
    ),
)
println("SMOKE GD time: $(round(time() - t0, digits=1))s")

gd_pred = model.forecast(X_train')'
gd_mse = sum((gd_pred' .- Y_train') .^ 2, dims = 1) |> mean
gd_cost = ADL.compute_cost(model, X_train, Y_dict_train)
println("SMOKE GD MSE:  $gd_mse")
println("SMOKE GD cost: $gd_cost")
println("SMOKE sol.cost: $(sol.cost)")
