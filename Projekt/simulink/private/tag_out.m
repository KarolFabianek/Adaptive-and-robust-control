function tag_out(model, blk, tags)
%TAG_OUT  Etykiety Goto przy wyjściach bloku, pusty tekst zamyka wyjście, '-' pomija.
ph = get_param([model '/' blk], 'PortHandles');
for k = 1:numel(tags)
    if strcmp(tags{k}, '-'), continue; end
    p = get_param(ph.Outport(k), 'Position');
    if isempty(tags{k})
        n = sprintf('koniec %s %d', blk, k);
        add_block('simulink/Sinks/Terminator', [model '/' n], 'Position', [p(1)+15 p(2)-6 p(1)+27 p(2)+6], 'ShowName', 'off');
    else
        n = ['Goto ' tags{k}];
        add_block('simulink/Signal Routing/Goto', [model '/' n], 'GotoTag', tags{k}, ...
            'Position', [p(1)+20 p(2)-8 p(1)+88 p(2)+8], 'ShowName', 'off');
    end
    add_line(model, sprintf('%s/%d', blk, k), [n '/1']);
end
end
