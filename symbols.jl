# we often find ourselves having to use symbol-based parametrizations.

function sym1(
    n1::Int,
    n2::Int,
    method::Symbol,
    custom::Int=0
)
    if method === :sum
        return n1 + n2
    elseif method === :mul
        return n1 * n2
    elseif method === :custom
        return n1 + n2 + custom
    else
        error
    end
end

# I force the use of this other approach instead.
# not increase performances greatly, but it is good looking and more julia idiomatic.

abstract type AbstractOp end

struct Sum <: AbstractOp end
struct Mul <: AbstractOp end
struct Custom{C} <: AbstractOp end
Custom(c::Int) = Custom{c}

@inline sym2(::Type{Sum}, n1::Int, n2::Int) = n1 + n2
@inline sym2(::Type{Mul}, n1::Int, n2::Int) = n1 * n2
@inline sym2(::Type{Custom{C}}, n1::Int, n2::Int) where C = n1 + n2 + C

@btime sym1(1, 2, :sum)
# 0.890 ns (0 allocations: 0 bytes)
@btime sym2(Sum, 1, 2)
# 0.834 ns (0 allocations: 0 bytes)
@btime sym1(1,2,:custom, 10)
# 0.871 ns (0 allocations: 0 bytes)
@btime sym2(Custom(10), 1, 2)
# 0.834 ns (0 allocations: 0 bytes)
