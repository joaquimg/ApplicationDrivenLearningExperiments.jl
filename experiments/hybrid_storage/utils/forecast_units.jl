# Build the forecast units for the hybrid_storage experiment.
#
# Replaces the old `input_output_map` (one Dict per network, mapping input
# positions to Forecast variables) with a flat Vector{ForecastModel}, one unit per
# (input slice -> outputs) pair.
#
#   :uni   one network, all features -> all targets
#   :type  one network per output type (G, pi), each on its own feature subset
#   :many  one network per output type, applied per project
#
# WEIGHT SHARING: the `:many` archetype previously *tied* each subnet's weights
# across projects -- one `g_net` object invoked once per project, via a single
# Dict with N_PROJ keys. The current API requires each unit to own its
# architecture, so the shared subnet is fanned out into N_PROJ independent
# `deepcopy`s. They all start from the same pretrained weights (pretraining still
# trains one shared net across projects, which is a legitimate warm start) and
# then diverge during ADL training.
#
# This is a deliberate change of model, not a faithful port: `:many` now has
# N_PROJ x the parameters it had, and the `:many`-vs-`:type` comparison no longer
# contrasts "shared subnet" against "split subnet" -- both are now unshared, and
# they differ only in feature scope and output granularity.

"""
    build_forecast_units(nn_or_nns) -> Vector{ForecastModel}

Takes `nn` for `:uni` and `nns` (a 2-vector: G net, then pi net) otherwise.
"""
function build_forecast_units(nn_or_nns)
    units = ApplicationDrivenLearning.ForecastModel[]

    if model_type == :uni
        push!(
            units,
            ApplicationDrivenLearning.ForecastModel(
                architecture = deepcopy(nn_or_nns),
                outputs = collect(model.forecast_vars),
            ),
        )
    elseif model_type == :type
        # Each subnet emits every project's targets for its own output type.
        # Output order must match the network's, which is column-major over
        # [h, p] -- the same order used to build _G_TARGET_IDX / _PI_TARGET_IDX.
        push!(
            units,
            ApplicationDrivenLearning.ForecastModel(
                inputs = g_feat_idx,
                architecture = deepcopy(nn_or_nns[1]),
                outputs = vec([G_fc[h, p] for h = 1:H, p = 1:N_PROJ]),
            ),
        )
        push!(
            units,
            ApplicationDrivenLearning.ForecastModel(
                inputs = pi_feat_idx,
                architecture = deepcopy(nn_or_nns[2]),
                outputs = vec([pi_fc[h, p] for h = 1:H, p = 1:N_PROJ]),
            ),
        )
    elseif model_type == :many
        # One unit per (output type, project). The per-type subnet is copied
        # per project -- see the weight-sharing note above.
        for p = 1:N_PROJ
            push!(
                units,
                ApplicationDrivenLearning.ForecastModel(
                    inputs = g_feat_idx_per_proj[p],
                    architecture = deepcopy(nn_or_nns[1]),
                    outputs = vec(G_fc[:, p]),
                ),
            )
        end
        for p = 1:N_PROJ
            push!(
                units,
                ApplicationDrivenLearning.ForecastModel(
                    inputs = pi_feat_idx_per_proj[p],
                    architecture = deepcopy(nn_or_nns[2]),
                    outputs = vec(pi_fc[:, p]),
                ),
            )
        end
    else
        error("model_type $model_type not implemented (:uni, :type, :many)")
    end

    return units
end
