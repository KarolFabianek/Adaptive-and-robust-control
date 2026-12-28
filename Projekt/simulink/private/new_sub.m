function s = new_sub(parent, name, pos, ins, outs)
%NEW_SUB  Podsystem z nazwanymi portami wejść i wyjść.
s = [parent '/' name];
add_block('simulink/Ports & Subsystems/Subsystem', s, 'Position', pos);
delete_line(s, 'In1/1', 'Out1/1');
delete_block([s '/In1']); delete_block([s '/Out1']);
for k = 1:numel(ins)
    add_block('simulink/Sources/In1', [s '/' ins{k}], 'Position', [20 40+80*(k-1) 50 54+80*(k-1)]);
end
for k = 1:numel(outs)
    add_block('simulink/Sinks/Out1', [s '/' outs{k}], 'Position', [900 40+60*(k-1) 930 54+60*(k-1)]);
end
end
