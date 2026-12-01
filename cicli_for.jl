# DA LEGGERE:
# https://discourse.julialang.org/t/multi-threaded-code-with-dynamic-scheduler-and-mutable-data/97887/4
# https://github.com/JuliaFolds2/ChunkSplitters.jl
# https://julialang.org/blog/2023/07/PSA-dont-use-threadid/
# https://m3g.github.io/JuliaNotes.jl/stable/loadbalancing/

# to be preferred over map or broadcast: the compiler makes them more efficient

# NEVER allocate memory inside a for loop. If the loop needs scratch memory,
# always allocate it beforehand, so it will be reused
# while the loop runs

using BenchmarkTools
using Random, LinearAlgebra

A = rand(1000, 1000)
B = rand(1000, 1000)
C = Array{Float64,3}(undef, 1000, 1000, 1000)

@btime begin
    for i in 1:1000
        mul!($C[:,:,i], $A, $B)
    end
end
# 20.185 s (3000 allocations: 7.45 GiB)

@btime begin
    Threads.@threads for i in 1:1000
        mul!($C[:,:,i], $A, $B)
    end
end
# 23.268 s (3043 allocations: 7.45 GiB)

# LinearAlgebra provides low-level functions that operate
# directly, and the performance difference can be huge.
# This edict recommends trying it in plain Julia first, 
# then replacing the function with BLAS
# and checking its performance and its result.

# ---- BLAS.gemm ----
# BLAS.gemm(tA, tB, A, B)              -> returns op(A) * op(B)     (allocates)
# BLAS.gemm!(tA, tB, α, A, B, β, C)    -> C = α*op(A)*op(B) + β*C   (in place)
#
# tA, tB: 'N' = no transpose  -> A
#         'T' = transpose     -> transpose(A)
#         'C' = conj. transp. -> A'  (same as 'T' for real matrices)
#
# 'U' / 'L' (Upper / Lower) are NOT gemm options: they are the `uplo` flag
# of the symmetric/triangular routines (symm, syrk, trmm, ...)

nb = BLAS.get_num_threads()
BLAS.set_num_threads(1) # one BLAS thread per Julia thread
n = size(A,1)
@btime begin
    Threads.@threads for i in 1:$n
        mul!(view($C,:,:,i),$A, $B)
    end
end
BLAS.set_num_threads(nb) # restore
# 11.917 s (43 allocations: 2.92 KiB)

# equivalent to:

nb = BLAS.get_num_threads()
BLAS.set_num_threads(1) # one BLAS thread per Julia thread
n = size(A,1)
@btime begin
    Threads.@threads for i in 1:$n
        BLAS.gemm!('N', 'N', 1.0, $A, $B, 0.0, @view $C[:,:,i])
    end
end
BLAS.set_num_threads(nb) # restore
# 11.064 s (43 allocations: 2.92 KiB)

# =============================================================================
# BLAS FUNCTIONS REFERENCE (LinearAlgebra.BLAS, Julia 1.13)
# =============================================================================
# Functions ending in `!` write into one of their arguments; the version
# without `!` (where it exists) returns a new array.
# "Julia equivalent" = plain Julia code giving the same result (most of these
# call BLAS underneath).
#
# ---- Flags used in the signatures ----
# tA, tB, trans : 'N' no transpose, 'T' transpose, 'C' conjugate transpose
# ul            : 'U' use upper triangle, 'L' use lower triangle
# dA            : 'N' diagonal read from the matrix, 'U' diagonal assumed all 1s
#                 (NOTE: 'U' means "upper" in ul but "unit diagonal" in dA)
# side          : 'L' special matrix on the left (A*B), 'R' on the right (B*A)
#
# ---- Level 1: vector operations ----
# BLAS.dot(x, y)                      xᵀy (real)                 dot(x, y) or x' * y
# BLAS.dotc(x, y)                     xᴴy (complex, conj x)      dot(x, y)
# BLAS.dotu(x, y)                     xᵀy (complex, no conj)     transpose(x) * y
# BLAS.nrm2(x)                        Euclidean norm             norm(x)
# BLAS.asum(x)                        sum of |xᵢ|                sum(abs, x)  (real only;
#                                                                complex sums |re|+|im|)
# BLAS.iamax(x)                       index of largest |xᵢ|      argmax(abs.(x))
# BLAS.scal!(a, x) / scal             x = a·x                    x .*= a  or rmul!(x, a)
# BLAS.axpy!(a, x, y)                 y = a·x + y                y .+= a .* x
# BLAS.axpby!(a, x, b, y)             y = a·x + b·y              y .= a .* x .+ b .* y
# BLAS.blascopy!(n, x, incx, y, incy) copy x into y (strided)    copyto!(y, x)
# BLAS.rot!(n, x, incx, y, incy, c, s) Givens rotation           x, y = c*x + s*y, -conj(s)*x + c*y
#
# ---- Level 2: matrix × vector ----
# BLAS.gemv!(tA, α, A, x, β, y) / gemv    y = α·op(A)·x + β·y      mul!(y, A, x, α, β)  or A * x
# BLAS.symv!(ul, α, A, x, β, y) / symv    same, A symmetric        mul!(y, Symmetric(A, :U), x, α, β)
# BLAS.hemv!(ul, α, A, x, β, y) / hemv    same, A Hermitian        mul!(y, Hermitian(A, :U), x, α, β)
# BLAS.trmv!(ul, tA, dA, A, x) / trmv     x = op(A)·x, A triang.   lmul!(UpperTriangular(A), x)
# BLAS.trsv!(ul, tA, dA, A, x) / trsv     solve op(A)·z = x,       ldiv!(UpperTriangular(A), x)
#                                         z written into x         or UpperTriangular(A) \ x
# BLAS.ger!(α, x, y, A)                   A = α·x·yᴴ + A (rank-1)  A .+= α .* x .* y'
# BLAS.geru!(α, x, y, A)                  A = α·x·yᵀ + A (no conj) A .+= α .* x .* transpose(y)
# BLAS.syr!(ul, α, x, A)                  A = α·x·xᵀ + A (one      A .+= α .* x .* x'
#                                         triangle only)           (updates the full matrix)
# BLAS.her!(ul, α, x, A)                  A = α·x·xᴴ + A           same as above
# gbmv / sbmv / hbmv (+ !)                banded matrix × vector   no direct equivalent (BandedMatrices.jl)
# spmv!, hpmv!, spr!                      packed-storage sym/herm  no direct equivalent
#
# ---- Level 3: matrix × matrix (biggest BLAS speedup) ----
# BLAS.gemm!(tA, tB, α, A, B, β, C) / gemm      C = α·op(A)·op(B) + β·C     mul!(C, A, B, α, β)  or A * B
# BLAS.gemmt!(ul, tA, tB, α, A, B, β, C)/gemmt  like gemm, computes only    none (use when C is
#                                               one triangle of C           known to be symmetric)
# BLAS.symm!(side, ul, α, A, B, β, C) / symm    C = α·A·B + β·C, A symm.    mul!(C, Symmetric(A, :U), B, α, β)
# BLAS.hemm!(side, ul, α, A, B, β, C) / hemm    same, A Hermitian           mul!(C, Hermitian(A, :U), B, α, β)
# BLAS.syrk!(ul, trans, α, A, β, C) / syrk      C = α·A·Aᵀ + β·C (triangle) mul!(C, A, A', α, β)
# BLAS.herk!(ul, trans, α, A, β, C) / herk      C = α·A·Aᴴ + β·C            mul!(C, A, A', α, β)
# BLAS.syr2k!(ul, trans, α, A, B, β, C) / syr2k C = α·(A·Bᵀ + B·Aᵀ) + β·C   C .= α .* (A*B' .+ B*A') .+ β .* C
# BLAS.her2k!(...) / her2k                      Hermitian version of above  same, ' = conjugate transpose
# BLAS.trmm!(side, ul, tA, dA, α, A, B) / trmm  B = α·op(A)·B, A triang.    lmul!(UpperTriangular(A), B)
# BLAS.trsm!(side, ul, tA, dA, α, A, B) / trsm  solve op(A)·X = α·B,        ldiv!(UpperTriangular(A), B)
#                                               X written into B            or UpperTriangular(A) \ B
#
# ---- Utility functions ----
# BLAS.get_num_threads() / BLAS.set_num_threads(n)   read / set BLAS thread count
# BLAS.get_config()                                  which BLAS library is loaded (OpenBLAS, MKL, ...)
#
# Full signature of any function: type ?BLAS.gemm! in the REPL.
# Use these directly only to avoid allocations or exploit special structure;
# in normal code *, mul! and ldiv! already call the right BLAS routine.
