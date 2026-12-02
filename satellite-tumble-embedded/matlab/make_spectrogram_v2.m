function I = make_spectrogram_v2(s, p)
% I/Q -> 128 x 128 micro-Doppler spectrogram. Rows use a symmetric-log Doppler
% axis (fine detail near 0 Hz where slow tumbles live, coarse far away).
w   = 0.5 - 0.5*cos(2*pi*(0:p.win-1)'/p.win);
idx = (1:p.win)' + (0:p.nframes-1)*p.hop;
X   = fftshift(fft(s(idx) .* w, p.nfft, 1), 1);
M   = abs(X);
fax = (-p.nfft/2 : p.nfft/2-1)' * p.fs / p.nfft;
fq  = symlog_axis(p);
I   = interp1(fax, M, fq, 'linear');
I   = single(I / max(I(:)));
end
