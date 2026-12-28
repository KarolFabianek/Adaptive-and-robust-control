function note(sys, txt, pos)
%NOTE  Opis tekstowy na schemacie.
try
    a = Simulink.Annotation(sys, txt);
    a.Position = pos;
catch
end
end
