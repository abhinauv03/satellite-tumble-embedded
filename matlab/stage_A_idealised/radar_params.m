function p = radar_params()
% Single place for every radar / spectrogram / dataset setting.
p.fc      = 10e9;            % carrier (Hz)
p.lambda  = 3e8 / p.fc;      % wavelength = 3 cm
p.fs      = 1000;            % PRF (Hz). Unaliased if |f_d| < 500 Hz
p.T       = 20;              % observation time (s)
p.N       = p.fs * p.T;      % 20000 pulses

% Tumble classes: rotation frequency range [min max] in Hz (guard gaps between)
p.class_names = ["Slow","Medium","Fast"];
p.rot_hz = [0.05 0.10;
            0.18 0.28;
            0.36 0.50];

% Target geometry / reflectivity
p.panel_len   = [1.0 2.0];   % solar-panel half-span (m)
p.antenna_len = [0.5 1.0];   % antenna offset (m)
p.weak_db     = [20 30];     % panels/antenna are this far below the body (dB)

% Spectrogram (STFT) settings
p.win     = 250;             % 0.25 s Hann window
p.hop     = 155;             % gives exactly 128 time frames over 20 s
p.nfft    = 512;
p.nframes = 128;
p.fmax    = 450;             % keep +/-450 Hz (max possible f_d is ~420 Hz)
p.nrows   = 128;             % output image = 128 x 128

% Dataset settings
p.nPerClass  = 2000;                 % 3 classes -> 6000 images
p.snr_levels = [-5 0 5 10 20];       % dB; each used equally often (400 per class)
end
