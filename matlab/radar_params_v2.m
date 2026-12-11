function p = radar_params_v2()
% All settings for the REALISTIC (v2) dataset in one place.
p.fc      = 10e9;                 % carrier (Hz)
p.lambda  = 3e8 / p.fc;           % 3 cm
p.fs      = 500;                  % PRF (Hz); max Doppler allowed = +/-250 Hz
p.T       = 150;                  % observation time (s) = 2.5 minutes
p.N       = p.fs * p.T;           % 75000 pulses

% Tumble classes, in DEGREES PER SECOND (Envisat measured about 1.6-3 deg/s)
p.class_names = ["Slow","Medium","Fast"];
p.rate_dps = [0.5  1.5;           % Slow   : period 240-720 s
              1.8  4.5;           % Medium : period  80-200 s (Envisat-like)
              6.0 14.0];          % Fast   : period  26-60  s

% Rigid-body dynamics (torque-free tumbling, body axes x,y,z; y = wing axis)
p.Ix_range = [1.6 3.0];           % Iy = 1 (smallest), Ix random, Iz = Ix + extra
p.Iz_extra = [0.1 0.6];

% Geometry (metres) and reflectivity
p.panel_half   = [2.5 6.0];       % solar-panel half-span
p.extra_radius = [0.5 3.0];       % 2 extra random scatterers
p.weak_db      = [15 30];         % non-body scatterers are this far below body
p.glint_deg    = [8 20];          % width of the flat-panel specular flash
p.glint_floor  = 0.15;            % panel reflectivity when NOT facing the radar
p.fade_sigma   = 0.15;            % slow amplitude fluctuation (log-normal)

% Residual translational-motion error left after motion compensation
p.resid_f0    = 1.0;              % +/- Hz constant Doppler offset
p.resid_chirp = 0.01;             % +/- Hz/s Doppler drift

% Spectrogram settings
p.win     = 2000;                 % 4 s Hann window
p.hop     = 574;                  % exactly 128 frames over 150 s
p.nfft    = 2048;
p.nframes = 128;
p.fmax    = 200;                  % Doppler range +/-200 Hz
p.nrows   = 128;
p.symlog_b = 5;                   % fine frequency detail near 0 Hz, coarse far away

% Dataset
p.nPerClass  = 2000;              % 6000 images in total
p.snr_levels = [-42 -36 -30 -24 -18];% per-pulse SNR of the BODY echo (dB), 400 per class each
end
