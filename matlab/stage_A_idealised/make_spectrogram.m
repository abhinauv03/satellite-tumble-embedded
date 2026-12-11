function I = make_spectrogram(s, p)
% Complex I/Q -> 128 x 128 normalised micro-Doppler spectrogram (rows = Doppler).
% Base MATLAB only (no toolbox needed).
w   = 0.5 - 0.5*cos(2*pi*(0:p.win-1)'/p.win);            % Hann window
idx = (1:p.win)' + (0:p.nframes-1)*p.hop;                % win x nframes
X   = fftshift(fft(s(idx) .* w, p.nfft, 1), 1);
M   = abs(X);
fax = (-p.nfft/2 : p.nfft/2-1)' * p.fs / p.nfft;
fq  = linspace(-p.fmax, p.fmax, p.nrows)';
I   = interp1(fax, M, fq, 'linear');                     % nrows x nframes
I   = single(I / max(I(:)));                             % normalise to [0,1]
end
