# Build the forecast units for the matpower experiment.
#
# Replaces the old `input_output_map` (a Vector of Dicts from input positions to
# Forecast variables, one Dict per network) with a flat Vector{ForecastModel},
# one unit per (input slice -> outputs) pair.
#
# The three archetypes differ only in how the demand forecast is factorized:
#
#   model_type = 1 (uni)   one network for ALL demands, applied once per demand
#   model_type = 2 (multi) one network mapping all lags -> all demands at once
#   model_type = 3 (many)  one distinct network per demand
#
# WEIGHT SHARING: archetype 1 previously *tied* one network's weights across all
# demands (a single Dict with `n_demand` keys). The current API requires each unit
# to own its architecture, so the shared network is fanned out into `n_demand`
# independent `deepcopy`s that all start from the pretrained weights and then
# diverge during ADL training. This is a deliberate change of model, not a
# faithful port: the demand predictor now has `n_demand` x the parameters it had.
# Archetypes 2 and 3 are unaffected -- they never shared weights.

"""
    build_forecast_units(nns) -> Vector{ForecastModel}

`nns` is the network vector produced by the `pretrain_*.jl` files: the demand
network(s) first, then the reserve network last.
"""
function build_forecast_units(nns)
    units = ApplicationDrivenLearning.ForecastModel[]

    if model_type == 1
        # One shared demand net -> one independent copy per demand.
        for d = 1:pd.n_demand
            push!(
                units,
                ApplicationDrivenLearning.ForecastModel(
                    inputs = collect(lags*(d-1)+1:lags*d),
                    architecture = deepcopy(nns[1]),
                    outputs = [demand[d]],
                ),
            )
        end
    elseif model_type == 2
        # One net consuming every lag and emitting every demand at once.
        push!(
            units,
            ApplicationDrivenLearning.ForecastModel(
                inputs = collect(1:lags*pd.n_demand),
                architecture = deepcopy(nns[1]),
                outputs = [demand[d] for d = 1:pd.n_demand],
            ),
        )
    elseif model_type == 3
        # One distinct net per demand, already separate objects in `nns`.
        for d = 1:pd.n_demand
            push!(
                units,
                ApplicationDrivenLearning.ForecastModel(
                    inputs = collect(lags*(d-1)+1:lags*d),
                    architecture = deepcopy(nns[d]),
                    outputs = [demand[d]],
                ),
            )
        end
    else
        error("Invalid model_type $model_type (expected 1, 2 or 3)")
    end

    # Reserve network: reads the single trailing feature, emits every zone's
    # up and down reserve. Same in all three archetypes.
    push!(
        units,
        ApplicationDrivenLearning.ForecastModel(
            inputs = [lags*pd.n_demand+1],
            architecture = deepcopy(nns[end]),
            outputs = vcat(res_up, res_dn),
        ),
    )

    return units
end
