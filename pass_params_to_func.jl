using BenchmarkTools

# input value: we pass it as an argument and interpolate it with $(Ref(x))[]
# so the compiler cannot pre-compute (constant fold) the result
# and the benchmark actually measures the computation
x = 1.7

# this is the situation we are in:

function f1(x::AbstractFloat; parameter::Symbol)
    if parameter == :good
        sqrt(abs(sin(x)^2 - cos(x)^3)) * exp(-x / 3) + log1p(x^2)
    elseif parameter == :bad
        cbrt(abs(cos(x)^2 - sin(x)^3)) * exp(-x / 5) - log1p(x^4)
    end
end

@btime begin
    parameter = :good
    $f1($x; parameter)
end
# 16.244 ns (0 allocations: 0 bytes)

# a symbol, however, is not a type, and we may need to avoid functions
# with needless if .. elseif .. else that weigh down the code
# ideally we would have something like:

# function f2(x, parameter::choice)
#     sqrt(abs(sin(x)^2 - cos(x)^3)) * exp(-x / 3) + log1p(x^2)
# end

# one solution could be to use constants holding anonymous functions
# this is discouraged because carrying anonymous functions around on the stack
# makes the function call heavier (sometimes)

const const_good = x -> sqrt(abs(sin(x)^2 - cos(x)^3)) * exp(-x / 3) + log1p(x^2)

function f2(x::AbstractFloat, parameter::Function)
    parameter(x)
end

@btime begin
    parameter = const_good
    $f2($x, parameter)
end
# 14.054 ns (0 allocations: 0 bytes)

# HERE'S HOW TO DO IT:

abstract type AbstractPrint end

struct Good <:AbstractPrint end
struct Bad <:AbstractPrint end

function f3(x::AbstractFloat, parameter::Type{T}) where {T<:AbstractPrint}
    sqrt(abs(sin(x)^2 - cos(x)^3)) * exp(-x / 3) + log1p(x^2)
end

@btime begin
    parameter = Good
    $f3($x, parameter)
end
# 14.074 ns (0 allocations: 0 bytes)

# or, even better:

function f4(x::AbstractFloat, parameter::Type{T}) where {T<:Good}
    sqrt(abs(sin(x)^2 - cos(x)^3)) * exp(-x / 3) + log1p(x^2)
end

function f4(x::AbstractFloat, parameter::Type{T}) where {T<:Bad}
    cbrt(abs(cos(x)^2 - sin(x)^3)) * exp(-x / 5) - log1p(x^4)
end

@btime begin
    parameter = Good
    $f4($x, parameter)
end
# 13.919 ns (0 allocations: 0 bytes)

# this way the type can be used to steer execution
# avoiding needless if .. elseif .. else
