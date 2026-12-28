function tag_in(model, blk, tags)
%TAG_IN  Etykiety From przy wejściach bloku, pusty tekst pomija wejście.
ph = get_param([model '/' blk], 'PortHandles');
for k = 1:numel(tags)
    if isempty(tags{k}), continue; end
    p = get_param(ph.Inport(k), 'Position');
    n = sprintf('%s do %s %d', tags{k}, blk, k);
    add_block('simulink/Signal Routing/From', [model '/' n], 'GotoTag', tags{k}, ...
        'Position', [p(1)-88 p(2)-8 p(1)-20 p(2)+8], 'ShowName', 'off');
    add_line(model, [n '/1'], sprintf('%s/%d', blk, k));
end
end
