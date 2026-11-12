using BenchmarkTools, Random

# il nothing in chiamata a funzione va evitato: appesantisce il codice

x = rand(100, 100)

function f1(
    x::Matrix{T};
    a::Union{Nothing,Int}=nothing,
    b::Union{Nothing,AbstractFloat}=nothing,
    c::Union{Nothing,Int}=nothing,
    d::Union{Nothing,Vector{T}}=nothing
) where {T<:AbstractFloat}
    isnothing(a) && (a = 10)
    isnothing(b) && (b = 1.5)
    isnothing(c) && (c = 5)
    isnothing(d) && (d = fill(2.3, 100))

    return x * d .+ a .- b .+ c
end

# questa forma è preferibile:

function f2(
    x::Matrix{T};
    a::Int=10,
    b::AbstractFloat=1.5,
    c::Int=5,
    d::Vector{T}=fill(2.3, 100)
) where {T<:AbstractFloat}
    return x * d .+ a .- b .+ c
end

x = rand(100, 100)

@btime f1($x)
# 846.297 ns (6 allocations: 2.72 KiB)

@btime f2($x)
# 826.197 ns (6 allocations: 2.72 KiB)
