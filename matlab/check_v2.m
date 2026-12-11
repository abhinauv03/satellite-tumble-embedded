% QUICK CHECK of the realistic (v2) simulator: one spectrogram per class.
% Top row = SNR -18 dB, bottom row = SNR -42 dB (body-echo SNR per pulse). Takes ~10 s.
clear; clc; close all;
p = radar_params_v2();  rng(3);
tax = linspace(0, p.T, p.nframes);
fq  = symlog_axis(p);
fl  = [-100 -30 -10 0 10 30 100];                    % Doppler labels to show
rowTick = interp1(fq, (1:p.nrows)', fl);
snrs = [-18 -42];
figure('Position',[60 60 1300 650]);
for r = 1:2
    for c = 1:3
        tic;
        [s, info] = sim_target_v2(c, snrs(r), p);
        I  = make_spectrogram_v2(s, p);
        Ic = log(1 + 10*I) / log(11);                % compression alpha = 10
        tt = toc;
        if r == 1
            fprintf('%-6s | w0 = %5.2f deg/s (period %4.0f s) | mean %5.2f max %5.2f deg/s | tilt %4.1f deg | max Doppler %5.1f Hz | %.2f s/sample\n', ...
                p.class_names(c), info.w0_dps, 360/info.w0_dps, info.wmean_dps, info.wmax_dps, info.tilt_deg, info.fd_max_hz, tt);
        end
        subplot(2,3,(r-1)*3+c);
        imagesc(tax, 1:p.nrows, Ic);  axis xy;
        set(gca, 'YTick', rowTick, 'YTickLabel', compose('%d', fl));
        title(sprintf('%s | %.1f deg/s | SNR %d dB', p.class_names(c), info.w0_dps, snrs(r)));
        xlabel('Time (s)');  ylabel('Doppler (Hz, log-spaced)');
    end
end
colormap(jet);
