# a parte il fatto che verificare la correttezza degli errori andrebbe fatta usando
# una funzione a parte, tipo 'check_args(...)'
# è fatto divieto l'utilizzo della macro @assert

function err1(n1::Int, n2::Int)
    @assert n1 < n2 "error!"
    return n1 + n2
end

# questo è il modo corretto

function check_args(n1::Int, n2::Int)
    n1 < n2 || throw(ArgumentError("error!"))
    return nothing
end

function err2(n1::Int, n2::Int)
    check_args(n1, n2)
    return n1 + n2
end

@btime try err1(10, 9) catch end
# 1.320 ns (0 allocations: 0 bytes)
@btime try err2(10, 9) catch end
# 0.834 ns (0 allocations: 0 bytes)
@btime err1(9,10)
# 0.835 ns (0 allocations: 0 bytes)
@btime err2(9,10)
# 0.835 ns (0 allocations: 0 bytes)
