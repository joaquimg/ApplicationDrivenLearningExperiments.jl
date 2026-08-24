# Reduced configuration for local smoke tests. Mirrors config.jl with a small
# case, few samples and short training, so a full run finishes in minutes.
# Use with: julia --project experiments/matpower/main_smoke.jl

# this config file is used to set the parameters for the experiment

run_mode = 2  # 1: pretrain, 2: gradient, 3: neldermead

pretrain = false
gradient_mode = false
neldermead_mode = false

if run_mode == 1
    pretrain = true
    println("Pretrain mode")
elseif run_mode == 2
    gradient_mode = true
    println("Gradient mode")
elseif run_mode == 3
    neldermead_mode = true
    println("NelderMead mode")
else
    error("Invalid option")
end

CASE_NAME = "pglib_opf_case24_ieee_rts"
N_LAGS = 1
N_DEMANDS = Int(round(parse(Int, CASE_NAME[findall(r"\d+", CASE_NAME)[1]]) / 2))
N_ZONES = 10
COEF_VARIATION = 0.4
DEFF_COEF = 8.0
SPILL_COEF = 3.0
TRAIN_SIZE = 60
TEST_SIZE = 60
SIM_SLICES = 8
TRASMISSION_REDUCTION = 1
N_PROCS = 3

model_type = 3  # 1: univariate, 2: multivariate, 3: many-univariate
N_HIDDEN_LAYERS = 0
HIDDEN_SIZE = 64

# pretrain parameters
PRETRAIN_EPOCHS = 50
PRETRAIN_MAX_TIME = 30
PRETRAIN_LEARNING_RATE = 1e-3
PRETRAIN_BATCH_SIZE = -1

# opt train parameters
N_EPOCHS = 6
BATCH_SIZE = 32
LEARNING_RATE = 1e-3
COMPUTE_EVERY = 2
TIME_LIMIT = 600

# .m file path
case_path = joinpath(@__DIR__, "data", "cases", CASE_NAME * ".m")

# demand file path
demand_path = N_LAGS == 1 ? "" : joinpath(@__DIR__, "data", "demand.csv")

# results path
result_path = joinpath(@__DIR__, "data", "results", CASE_NAME, "smoke_size_$N_HIDDEN_LAYERS")
imgs_path = joinpath(result_path, "imgs")
pretrained_model_state = joinpath(result_path, "pretrain_state.jld2")
if gradient_mode
    final_model_state = joinpath(result_path, "model_state_gd.jld2")
elseif neldermead_mode
    final_model_state = joinpath(result_path, "model_state_nm.jld2")
else 
    final_model_state = nothing
end

# create folders if necessary
if !(isdir(result_path))
    mkpath(result_path)
    mkpath(imgs_path)
end

# this next line comment has to exist because of julia file writing bug
#########