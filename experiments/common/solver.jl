# Solver selection shared by every experiment.
#
# The experiments were written against Gurobi, which needs a license. Local smoke
# runs should not, so the optimizer is chosen by the `ADL_SOLVER` environment
# variable and defaults to HiGHS:
#
#     ADL_SOLVER=HiGHS   julia --project experiments/...   # default, no license
#     ADL_SOLVER=Gurobi  julia --project experiments/...   # published results
#
# Results are NOT comparable across solvers. The knapsack model has binary policy
# variables and the bilevel reformulations use big-M constants, so HiGHS and
# Gurobi can land on different optima of equal objective, and the big-M paths are
# sensitive to tolerances. Use Gurobi to reproduce numbers, HiGHS to check that
# code runs.

const ADL_SOLVER_NAME = get(ENV, "ADL_SOLVER", "HiGHS")

if ADL_SOLVER_NAME == "Gurobi"
    import Gurobi
    const ADL_OPTIMIZER = Gurobi.Optimizer
elseif ADL_SOLVER_NAME == "HiGHS"
    import HiGHS
    const ADL_OPTIMIZER = HiGHS.Optimizer
else
    error(
        "Unknown ADL_SOLVER=$(ADL_SOLVER_NAME). Supported: \"HiGHS\", \"Gurobi\".",
    )
end

"""
    adl_optimizer()

Optimizer constructor selected by the `ADL_SOLVER` environment variable.
Pass it wherever the experiments used `Gurobi.Optimizer` — to `set_optimizer`, to
`JuMP.Model`, or as the `optimizer` of `ApplicationDrivenLearning.BilevelMode`.
"""
adl_optimizer() = ADL_OPTIMIZER

println("[solver] using $(ADL_SOLVER_NAME)")
