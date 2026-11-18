# the Perrotta edict

# the MLJ-style calling logic, with model definition followed by 'fit!',
# is abolished.

# the calling logic must comply with the following guidelines:

# first, define a Setup data structure that the user can use
# to submit parameters to the algorithm. the structure will be a concrete subtype
# of the abstract type that defines the package's various setups.
abstract type AbstractAlgoSetup end

struct AlgoSetup{T<:AbstractFloat} <: AbstractAlgoSetup
    param1::Int
    param2::Int
    param3::T

    function AlgoSetup(;
        param1::Integer=0,
        param2::Integer=1,
        param3::Real=5.4,
        resolution::Type=Float32
    )
        check_params(param1, param2, param3)
        # here it is essential to note that 'new' automatically promotes the types,
        # so the struct call is internal: this way we can define it
        # with abstract types that will be automatically converted to concrete ones.
        new{resolution}(
            param1,
            param2,
            param3
        )
    end
end

# julia> AlgoSetup(param1=1, param3=1)
# AlgoSetup{Float32}(1, 1, 1.0f0)
# julia> AlgoSetup(param1=1, param3=1, resolution=Float64)
# AlgoSetup{Float64}(1, 1, 1.0)

function check_params(param1::Int, param2::Int, param3::Real)
    param1 < 10 || throw(ArgumentError("$param1 not good"))
    param2 < 10 || throw(ArgumentError("$param2 not good"))
    param3 < 10.5 || throw(ArgumentError("$param3 not good"))
end

# then define the actual function, which accepts the data
# required for it to work and the setup structure.
# typing the structure with the data type is mandatory
abstract type AbstractAlgo end

struct Algo{T<:AbstractFloat} <: AbstractAlgo
    data::Vector{T}
    setup::AlgoSetup
end

# here the calling function must live outside the structure.
# the reason is that, being the 'core' of the function, a lot of debugging is expected,
# and functions inside structures are poorly handled by Revise.
# since AlgoSetup is typed, I can use its type parameter
# to define the internal resolution of my algorithm
function Algo(data::Vector{D}, setup::AlgoSetup{T}) where {D<:Number,T<:AbstractFloat}
    param1, param2, param3 = setup.param1, setup.param2, setup.param3
    result = T.((data .- param1 .+ param2) * param3)

    return Algo{T}(result, setup)
end

# it is mandatory that no structure contains abstract types of any kind,
# except for Int and Real. example call:
setup = AlgoSetup(param1=1, param3=2.0)
data = [1, 2, 3]

setup = AlgoSetup(param1=1, param3=1, resolution=Float64)
result = Algo(data, setup)

# the Perrotta edict demands that this not be the only method:
# it requires that the algorithm function can also be called directly,
# so the following method is necessary:
@inline Algo(args...; kwargs...) = Algo(args..., AlgoSetup(; kwargs...))

result = Algo(data; param2=9)

