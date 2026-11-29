# Workspace / buffer structs should be immutable.
#
# A workspace is a struct used to pass data around or hold temporary results
# inside a hot loop. The goal is to allocate its memory once, when the struct
# is created, and then reuse that same memory on every iteration, with no new
# allocations.
#
# The struct's fields should be mutable containers (Vector, Matrix, Ref, ...).
# The fields themselves can't be reassigned, but the containers' contents can
# be updated in place:
#   ws.a .= x .^ 2      # OK: writes into the existing array, no allocation
#   ws.a  = x .^ 2      # ERROR on an immutable struct: would allocate a new array
# So immutability turns an accidental reallocation into an error instead of
# a silent slowdown.
#
# A scalar that needs to change must be wrapped, e.g. `n::Base.RefValue{Int}`
# updated with `ws.n[] += 1`.
#
# Array sizes must stay fixed: push!/append!/resize! can reallocate. Size the
# buffers for the largest case up front and use views for smaller ones.
#
# Check with `@allocated f!(ws, x)` (after a first warm-up call).

mutable struct Struct1{T}
    a::Vector{T}
    b::Vector{T}
    c::Vector{T}

    function Struct1(
        a::Vector{T},
        b::Vector{T},
        c::Vector{T} 
    ) where {T<:AbstractFloat}
        new{T}(a, b, c)
    end
end

struct Struct2{T}
    a::Vector{T}
    b::Vector{T}
    c::Vector{T}

    function Struct2(
        a::Vector{T},
        b::Vector{T},
        c::Vector{T} 
    ) where {T<:AbstractFloat}
        new{T}(a, b, c)
    end
end

a = [1.0, 2.0, 3.0, 4.0, 5.0]
b = [1.0, 2.0, 3.0, 4.0, 5.0]
c = [1.0, 2.0, 3.0, 4.0, 5.0]

struct1 = Struct1(a, b, c)
struct2 = Struct2(a, b, c)

@btime Struct1($a, $b, $c)
# 4.821 ns (1 allocation: 32 bytes)
@btime Struct2($a, $b, $c)
# 1.527 ns (0 allocations: 0 bytes)

a_new = [6.0, 7.0, 8.0, 9.0, 10.0]

struct1.a = a_new
struct2.a[:] = a_new

@btime struct1.a = $a_new
# 23.815 ns (0 allocations: 0 bytes)
@btime struct2.a[:] = $a_new
# 23.455 ns (0 allocations: 0 bytes)