function W = wire(s)
%WIRE  Uchwyt do prowadzenia połączeń w podsystemie: W('blok/wyjście', 'blok/wejście').
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
end
