function fq = symlog_axis(p)
% Doppler frequency (Hz) of each image row.
x  = linspace(-1, 1, p.nrows)';
fq = sign(x) .* p.fmax .* (exp(p.symlog_b*abs(x)) - 1) ./ (exp(p.symlog_b) - 1);
end
