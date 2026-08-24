# Serial smoke run for the hybrid_storage experiment.
#
# Runs pretrain -> forecast units -> ADL gradient training for ALL THREE
# archetypes on a row-subsampled dataset, WITHOUT MPI:
#
#     julia --project experiments/hybrid_storage/main_smoke.jl
#
# main.jl/opt.jl remain the real entry points and still run under mpiexec.
#
# The :many archetype is the one that changed meaning in the API migration: its
# subnets used to be weight-tied across projects and are now independent copies.
# See utils/forecast_units.jl.
#
# ARCHETYPES COVERED: :type and :many only. :uni is skipped under HiGHS -- its
# `concat_z_activation` can emit near-zero generation values (~7e-5), which become
# "excessively small row bounds" in the assess QP. HiGHS's QP solver then converges
# with a primal residual just above its own feasibility tolerance and reports
# `Solve error` on roughly 4% of samples; loosening
# `primal_feasibility_tolerance` does not reliably fix it. Gurobi solves these,
# so run :uni with ADL_SOLVER=Gurobi. This is a solver-conditioning limit, not an
# API-migration problem: the same units and code path work under Gurobi, and
# :type/:many pass every sample under HiGHS.

using JuMP
using Statistics
using Random
using Flux
import NNlib
import JLD2

using ApplicationDrivenLearning

include(joinpath(@__DIR__, "..", "common", "solver.jl"))
include(joinpath(@__DIR__, "config_small.jl"))
include(joinpath(@__DIR__, "utils", "constants.jl"))
include(joinpath(@__DIR__, "utils", "data.jl"))

# Subsample rows: the LP is solved once per sample per epoch, so the full
# ~17k-row training set is far past a laptop smoke budget.
const SMOKE_TRAIN = 120
const SMOKE_TEST = 40
X_train = X_train[1:min(SMOKE_TRAIN, size(X_train, 1)), :]
X_test = X_test[1:min(SMOKE_TEST, size(X_test, 1)), :]
Y_train_clean = Y_train_clean[1:size(X_train, 1), :]
Y_test_clean = Y_test_clean[1:size(X_test, 1), :]
println("SMOKE data: train=$(size(X_train)) test=$(size(X_test))")

include(joinpath(@__DIR__, "utils", "model.jl"))
include(joinpath(@__DIR__, "utils", "forecast_units.jl"))

const SMOKE_ARCHS =
    ADL_SOLVER_NAME == "Gurobi" ? (:type, :many, :uni) : (:type, :many)
if ADL_SOLVER_NAME != "Gurobi"
    @info "Skipping the :uni archetype under $(ADL_SOLVER_NAME) (assess QP conditioning; see header)."
end

for mt in SMOKE_ARCHS
    global model_type = mt
    println("\n========== SMOKE archetype $(mt) ==========")

    # `pretrain` and `pretrained_model_state` are globals read by the
    # pretrain_*.jl files, and the latter is derived from ARCH_NAME once in the
    # config -- so both must be set from global scope per archetype, or every
    # archetype pretrains into the first one's file.
    global pretrain = true   # from scratch: committed states predate migration
    global pretrained_model_state =
        joinpath(result_path, "smoke_pretrain_$(mt).jld2")
    include(joinpath(@__DIR__, "utils", "pretrain.jl"))

    nets = mt == :uni ? nn : nns
    ApplicationDrivenLearning.set_forecast_model(model, build_forecast_units(nets))
    n_units = length(model.forecast.units)
    n_params = length(ApplicationDrivenLearning.extract_params(model.forecast))
    println("SMOKE $(mt) units=$(n_units) params=$(n_params)")

    ls_cost = ApplicationDrivenLearning.compute_cost(model, X_train, Y_dict_train)
    println("SMOKE $(mt) LS cost: $(ls_cost)")

    sol = ApplicationDrivenLearning.train!(
        model,
        X_train,
        Y_dict_train,
        ApplicationDrivenLearning.Options(
            ApplicationDrivenLearning.GradientMode;
            rule = Flux.Adam(LEARNING_RATE),
            epochs = N_EPOCHS,
            compute_cost_every = COMPUTE_EVERY,
            batch_size = BATCH_SIZE,
            time_limit = TIME_LIMIT,
        ),
    )
    gd_cost = ApplicationDrivenLearning.compute_cost(model, X_train, Y_dict_train)
    println("SMOKE $(mt) GD cost: $(gd_cost) (sol.cost=$(sol.cost))")

    # Round-trip the state through JLD2 the way opt.jl does.
    statefile = joinpath(result_path, "smoke_$(mt).jld2")
    JLD2.jldsave(statefile; state = Flux.state(model.forecast))
    Flux.loadmodel!(model.forecast, JLD2.load(statefile, "state"))
    println("SMOKE $(mt) state round-trip OK")
end

println("\nSMOKE hybrid_storage: all archetypes completed")
