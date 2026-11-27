# The core function takes only positional arguments, which take part in dispatch.
# Keyword arguments are allowed only in convenience wrappers that forward to it,
# since kwargs do not take part in multiple dispatch.

function only_args(
    a::Int, b::Int, c::Int, d::Int, e::Int, f::Int, g::Int, h::Int, i::Int, j::Int, k::Int 
)
    return (a, b, c, d, e, f, g, h, i, j, k)
end

function only_kwargs(;
    a::Int, b::Int, c::Int, d::Int, e::Int, f::Int, g::Int, h::Int, i::Int, j::Int, k::Int 
)
    return (a, b, c, d, e, f, g, h, i, j, k)
end

@btime only_args(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11)
# 0.835 ns (0 allocations: 0 bytes)

@btime only_kwargs(; a=1, b=2, c=3, d=4, e=5, f=6, g=7, h=8, i=9, j=10, k=11)
# 1.319 ns (0 allocations: 0 bytes)