function mask(blk, typ, opis, ikona, kolor)
%MASK  Maska podsystemu: typ, opis, napis na ikonie i kolor.
m = Simulink.Mask.create(blk);
m.Type = typ;
m.Description = opis;
m.Display = sprintf('disp(''%s'')', ikona);
set_param(blk, 'BackgroundColor', sprintf('[%g %g %g]', kolor));
end
