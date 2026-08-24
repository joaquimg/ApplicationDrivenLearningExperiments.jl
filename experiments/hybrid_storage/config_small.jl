# Reduced configuration for local smoke tests. Short training and a linear
# network, writing to results/smoke_* so real results are never overwritten.
# Use with: julia --project experiments/hybrid_storage/main_smoke.jl

# Experiment configuration for hybrid_storage.
# Follows matpower's config.jl pattern: toggles + hyperparams + paths.

# Predictive model archetype
model_type = :type   # :uni (single shared model), :type (one model by output type), :many (models by project)
pretrain = true

# Network architecture
N_HIDDEN_LAYERS = 0      # 0 = linear; >0 = MLP with ReLU
HIDDEN_SIZE = 64

# Pretrain hyperparameters
PRETRAIN_EPOCHS = 20
PRETRAIN_MAX_TIME = 60         # seconds
PRETRAIN_LEARNING_RATE = 1e-3
PRETRAIN_BATCH_SIZE = 64            # -1 = full batch
PRETRAIN_CONV_TOL = 1e-7
PRETRAIN_CONV_PATIENCE = 30

# Decision-focused training hyperparameters
N_EPOCHS = 6
BATCH_SIZE = 64
LEARNING_RATE = 1e-4
COMPUTE_EVERY = 2
TIME_LIMIT = 240

# Output paths
const ARCH_NAME = String(model_type)
result_path = joinpath(@__DIR__, "results", "smoke_size_$(N_HIDDEN_LAYERS)")
isdir(result_path) || mkpath(result_path)

pretrained_model_state = joinpath(result_path, "pretrain_$(ARCH_NAME).jld2")
final_model_state = joinpath(result_path, "gradient_$(ARCH_NAME).jld2")
