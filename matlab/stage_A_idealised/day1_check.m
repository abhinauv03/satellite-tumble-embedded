% DAY-1 CHECK: look at one spectrogram per class, raw and compressed.
clear; clc; close all;
p = radar_params();  rng(1);
tax = linspace(0, p.T, p.nframes);
fq  = linspace(-p.fmax, p.fmax, p.nrows);
alpha = 10;
figure('Position',[80 80 1300 650]);
for c = 1:3
    [s, info] = sim_target(c, 10, p);                    % 10 dB SNR
    I  = make_spectrogram(s, p);
    Ic = log(1 + alpha*I) / log(1 + alpha);
    fprintf('%-6s f_rot = %.3f Hz | expected cycles in %d s = %.1f | max f_d bound = %.0f Hz\n', ...
        p.class_names(c), info.f_rot, p.T, info.f_rot*p.T, info.fd_max);
    subplot(2,3,c);   imagesc(tax, fq, I);  axis xy;
    title(sprintf('%s  (f_{rot} = %.2f Hz) - linear', p.class_names(c), info.f_rot));
    ylabel('Doppler (Hz)');
    subplot(2,3,3+c); imagesc(tax, fq, Ic); axis xy;
    title(sprintf('compressed, \\alpha = %d', alpha));
    xlabel('Time (s)'); ylabel('Doppler (Hz)');
end
colormap(jet);
