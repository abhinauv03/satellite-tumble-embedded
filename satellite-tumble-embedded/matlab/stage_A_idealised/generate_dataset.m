% STEP 2 (complete): generate all 6000 images WITH noise + full metadata.
% Run:  generate_dataset      (takes a few minutes, nothing else to do)
clear; clc;
p = radar_params();
rng(42);                                   % fixed seed -> same data every time

nPer = p.nPerClass;                        % 2000 per class
lv   = p.snr_levels;                       % [-5 0 5 10 20]
N    = 3 * nPer;

X = zeros(p.nrows, p.nframes, 1, N, 'single');
cls = zeros(N,1); snr = zeros(N,1);
fr = zeros(N,1); per = zeros(N,1); cyc = zeros(N,1); tilt = zeros(N,1);
L1 = zeros(N,1); L2 = zeros(N,1); L3 = zeros(N,1);
W1 = zeros(N,1); W2 = zeros(N,1); W3 = zeros(N,1); fdm = zeros(N,1);

tic; n = 0;
for c = 1:3
    snr_list = repmat(lv, 1, nPer/numel(lv));          % 400 of each SNR level
    snr_list = snr_list(randperm(nPer));
    for i = 1:nPer
        n = n + 1;
        [s, info] = sim_target(c, snr_list(i), p);     % noise added inside
        X(:,:,1,n) = make_spectrogram(s, p);
        cls(n) = c;            snr(n) = snr_list(i);
        fr(n)  = info.f_rot;   per(n) = info.period_s;   cyc(n) = info.cycles;
        tilt(n)= info.tilt_deg;
        L1(n)  = info.panel1_len; L2(n) = info.panel2_len; L3(n) = info.antenna_len;
        W1(n)  = info.weak_db(1); W2(n) = info.weak_db(2); W3(n) = info.weak_db(3);
        fdm(n) = info.fd_max;
    end
    fprintf('Class %d (%s) done. %.0f s elapsed\n', c, p.class_names(c), toc);
end

% ---- Split 70/15/15, equal classes AND equal SNR levels in every split ----
split = zeros(N,1);                         % 1 = train, 2 = val, 3 = test
for c = 1:3
    for v = lv
        ids = find(cls == c & snr == v);
        ids = ids(randperm(numel(ids)));
        nTr = round(0.70*numel(ids));  nVa = round(0.15*numel(ids));
        split(ids(1:nTr))               = 1;
        split(ids(nTr+1:nTr+nVa))       = 2;
        split(ids(nTr+nVa+1:end))       = 3;
    end
end

names = cellstr(p.class_names);
label = categorical(cls, 1:3, names);
splitName = categorical(split, 1:3, {'train','val','test'});
id = (1:N)';
meta = table(id, label, fr, per, cyc, snr, tilt, L1, L2, L3, W1, W2, W3, fdm, splitName, ...
    'VariableNames', {'id','label','f_rot_hz','period_s','cycles_in_20s','snr_db','tilt_deg', ...
    'panel1_len_m','panel2_len_m','antenna_len_m','weak1_db','weak2_db','weak3_db', ...
    'fd_max_hz','split'});

iTr = find(split==1); iTr = iTr(randperm(numel(iTr)));
iVa = find(split==2); iVa = iVa(randperm(numel(iVa)));
iTe = find(split==3); iTe = iTe(randperm(numel(iTe)));

Xtrain = X(:,:,:,iTr); ytrain = label(iTr); metaTrain = meta(iTr,:);
Xval   = X(:,:,:,iVa); yval   = label(iVa); metaVal   = meta(iVa,:);
Xtest  = X(:,:,:,iTe); ytest  = label(iTe); metaTest  = meta(iTe,:);
clear X;

% ---- Human-readable description saved with the data ----
desc = struct();
desc.images   = '128x128 single, rows = Doppler -450..+450 Hz, columns = time 0..20 s, linear magnitude normalised to max = 1 (compression applied later at training time)';
desc.noise    = 'Complex AWGN added to the I/Q signal; SNR defined relative to the weak scatterers (panels + antenna) power; levels -5, 0, 5, 10, 20 dB';
desc.classes  = 'Slow 0.05-0.10 Hz, Medium 0.18-0.28 Hz, Fast 0.36-0.50 Hz rotation';
desc.radar    = 'Carrier 10 GHz, PRF 1 kHz, 20 s, 20000 pulses, STFT Hann 0.25 s, hop 155, nfft 512';
desc.target   = 'Body at centre + 2 solar-panel tips + 1 antenna; random spin axis (>=25.8 deg from line of sight), random lengths, panels/antenna 20-30 dB below body';
save('dataset.mat', 'Xtrain','ytrain','metaTrain', 'Xval','yval','metaVal', ...
     'Xtest','ytest','metaTest', 'p', 'desc', '-v7.3');
writetable(meta, 'dataset_metadata.csv');

fid = fopen('dataset_description.txt', 'w');
fprintf(fid, 'SATELLITE TUMBLE DATASET - 6000 micro-Doppler spectrograms\n\n');
fprintf(fid, 'Images : %s\n', desc.images);
fprintf(fid, 'Noise  : %s\n', desc.noise);
fprintf(fid, 'Classes: %s\n', desc.classes);
fprintf(fid, 'Radar  : %s\n', desc.radar);
fprintf(fid, 'Target : %s\n\n', desc.target);
fprintf(fid, 'Split  : train %d, val %d, test %d (equal classes and equal SNR levels in each)\n\n', ...
    numel(iTr), numel(iVa), numel(iTe));
fprintf(fid, 'Metadata columns (dataset_metadata.csv, one row per image):\n');
fprintf(fid, ' id, label, f_rot_hz, period_s, cycles_in_20s, snr_db, tilt_deg (spin axis vs line of sight),\n');
fprintf(fid, ' panel1_len_m, panel2_len_m, antenna_len_m, weak1_db, weak2_db, weak3_db, fd_max_hz, split\n');
fclose(fid);

fprintf('Saved dataset.mat, dataset_metadata.csv, dataset_description.txt\n');
fprintf('train %d, val %d, test %d\n', numel(iTr), numel(iVa), numel(iTe));
