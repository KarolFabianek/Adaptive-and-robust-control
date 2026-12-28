function B(sys, lib, name, pos, varargin)
%B  Dodaje blok z biblioteki Simulink w podanym miejscu.
add_block(['simulink/' lib], [sys '/' name], 'Position', pos, varargin{:});
end
