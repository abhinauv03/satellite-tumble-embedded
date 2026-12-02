% ISAR IMAGE RECONSTRUCTION DEMO (the "ISAR" part of the project title).
% Simulates a WIDEBAND echo of the tumbling satellite and forms a range-Doppler
% ISAR image from a short processing interval (CPI) in which the satellite turns ~8 degrees.
% Assumptions: translational motion already compensated; range response is a
% windowed (low-sidelobe) pulse; for this DEMO the panels/antenna are only 6-14 dB below the body.
clear; clc; close all;
p = radar_params_v2();  rng(11);
B   = 600e6;   rho = 3e8/(2*B);          % bandwidth 600 MHz -> 0.25 m range resolution
dr  = 0.1;     nR = 192;                  % range-bin spacing (m) and number of range bins
rax = ((0:nR-1)' - nR/2) * dr;           % range axis relative to the target centre (m)
dTheta = 8;                              % degrees turned during the CPI
cellSNR = 20;                            % body SNR per range cell before the Doppler FFT (dB)

figure('Position',[60 60 1300 450]);
for c = 1:3
    m  = tumble_los(c, p);
    wd = m.info.wmean_dps;
    cpi = min(dTheta / wd, 30);                    % CPI in seconds (max 30 s)
    nP  = round(cpi * p.fs);
    kk  = round((p.N - nP)/2) + (1:nP);            % middle of the pass
    rr  = m.r(kk,:);                               % nP x 6 scatterer ranges

    a   = [1, 10.^(-(6 + 8*rand(1,5))/20)];        % demo reflectivities
    th0 = deg2rad(14);
    g   = p.glint_floor + (1-p.glint_floor)*exp(-(acos(m.cosn(kk))/th0).^2);

    Z = zeros(nR, nP);
    for i = 1:6
        A = a(i);
        if i == 2 || i == 3, A = A .* g.'; end     % panels flash when facing the radar
        env = exp(-2.77 * ((rax - rr(:,i).') / rho).^2);          % windowed range response
        ph  = exp(-1j*4*pi*rr(:,i).'/p.lambda) * exp(1j*2*pi*rand);
        Z   = Z + A .* env .* ph;
    end
    sigma2 = 1 / 10^(cellSNR/10);
    Z = Z + sqrt(sigma2/2) * (randn(nR,nP) + 1j*randn(nR,nP));

    tic;                                           % ---- ISAR image formation ----
    wnd = 0.5 - 0.5*cos(2*pi*(0:nP-1)/nP);
    IMG = fftshift(abs(fft(Z .* wnd, [], 2)), 2);  % range x Doppler (cross-range)
    IMG = IMG / max(IMG(:));
    tform = toc;
    fd  = (-nP/2:nP/2-1) * p.fs / nP;
    lim = max(8, 1.3*2*deg2rad(m.info.wmax_dps)*m.info.rmax_m/p.lambda);

    subplot(1,3,c);
    imagesc(fd, rax, 20*log10(max(IMG, 10^(-40/20))), [-40 0]);  axis xy;  xlim([-lim lim]);
    xlabel('Doppler / cross-range (Hz)');  ylabel('Range (m)');  colorbar;
    title(sprintf('%s | %.1f deg/s | CPI %.1f s | %.0f ms', ...
        p.class_names(c), wd, cpi, 1000*tform));
    fprintf('%-6s: %.1f deg/s, CPI %.1f s (%d pulses), ISAR image formed in %.1f ms\n', ...
        p.class_names(c), wd, cpi, nP, 1000*tform);

    if c == 2                                      % save one echo for the Raspberry Pi later
        fid = fopen('echo_demo.bin','w');
        fwrite(fid, [real(Z(:)).'; imag(Z(:)).'], 'single');
        fclose(fid);
        fid = fopen('echo_demo_info.txt','w');
        fprintf(fid, 'nRange %d\nnPulses %d\nPRF %d\n', nR, nP, p.fs);
        fclose(fid);
    end
end
colormap(jet);
