% Generate the REALISTIC (v2) dataset: 6000 spectrograms + full metadata.
% Run:  generate_dataset_v2     (about 10-20 minutes; progress is printed)
clear; clc;
p = radar_params_v2();
rng(42);

nPer = p.nPerClass;   lv = p.snr_levels;   N = 3*nPer;
X   = zeros(p.nrows, p.nframes, 1, N, 'single');
cls = zeros(N,1);  snr = zeros(N,1);
[w0,wm,wx,tilt,Ixv,Izv,L1v,L2v,rmx,fdm,gw,f0v,chv] = deal(zeros(N,1));

tic;  n = 0;
for c = 1:3
    snr_list = repmat(lv, 1, nPer/numel(lv));         % 400 of each SNR level
    snr_list = snr_list(randperm(nPer));
    for i = 1:nPer
        n = n + 1;
        [s, info] = sim_target_v2(c, snr_list(i), p);
        X(:,:,1,n) = make_spectrogram_v2(s, p);
        cls(n) = c;  snr(n) = snr_list(i);
        w0(n) = info.w0_dps;  wm(n) = info.wmean_dps;  wx(n) = info.wmax_dps;
        tilt(n) = info.tilt_deg;  Ixv(n) = info.Ix;  Izv(n) = info.Iz;
        L1v(n) = info.L1;  L2v(n) = info.L2;  rmx(n) = info.rmax_m;
        fdm(n) = info.fd_max_hz;  gw(n) = info.glint_deg;
        f0v(n) = info.f0_hz;  chv(n) = info.chirp_hzps;
        if mod(n,250) == 0
            el = toc;
            fprintf('%d / %d done | %.0f s elapsed | about %.0f min left\n', n, N, el, el/n*(N-n)/60);
        end
    end
end

% ---- 70/15/15 split, equal classes AND equal SNR levels in every split ----
split = zeros(N,1);
for c = 1:3
    for v = lv
        ids = find(cls == c & snr == v);
        ids = ids(randperm(numel(ids)));
        nTr = round(0.70*numel(ids));  nVa = round(0.15*numel(ids));
        split(ids(1:nTr))             = 1;
        split(ids(nTr+1:nTr+nVa))     = 2;
        split(ids(nTr+nVa+1:end))     = 3;
    end
end

names = cellstr(p.class_names);
label = categorical(cls, 1:3, names);
splitName = categorical(split, 1:3, {'train','val','test'});
id = (1:N)';
per = 360 ./ w0;
meta = table(id, label, w0, wm, wx, per, snr, tilt, Ixv, Izv, L1v, L2v, rmx, fdm, gw, f0v, chv, splitName, ...
    'VariableNames', {'id','label','omega0_dps','omega_mean_dps','omega_max_dps','period_equiv_s', ...
    'snr_db','tilt_deg','inertia_x','inertia_z','panel1_m','panel2_m','rmax_m','fd_max_hz', ...
    'glint_deg','resid_f0_hz','resid_chirp_hzps','split'});

iTr = find(split==1); iTr = iTr(randperm(numel(iTr)));
iVa = find(split==2); iVa = iVa(randperm(numel(iVa)));
iTe = find(split==3); iTe = iTe(randperm(numel(iTe)));
Xtrain = X(:,:,:,iTr); ytrain = label(iTr); metaTrain = meta(iTr,:);
Xval   = X(:,:,:,iVa); yval   = label(iVa); metaVal   = meta(iVa,:);
Xtest  = X(:,:,:,iTe); ytest  = label(iTe); metaTest  = meta(iTe,:);
clear X;

desc = struct();
desc.images = '128x128 single; rows = Doppler -200..+200 Hz on a symmetric-log axis (fine near 0 Hz); columns = time 0..150 s; linear magnitude normalised to max = 1 (compression applied at training time)';
desc.noise  = 'Complex thermal noise on the I/Q; per-pulse SNR of the body echo; levels -42,-36,-30,-24,-18 dB (the 4 s FFT window adds about +31 dB of coherent gain)';
desc.classes = 'Slow 0.5-1.5, Medium 1.8-4.5, Fast 6-14 deg/s initial tumble rate (Envisat measured about 1.6-3 deg/s)';
desc.radar  = 'Carrier 10 GHz, PRF 500 Hz, 150 s, 75000 pulses, STFT Hann 4 s, hop 574, nfft 2048';
desc.target = 'Rigid body with torque-free tumbling (Euler equations, random inertia), 6 scatterers: body, 2 solar-panel tips with specular flashes, antenna, 2 extras; slow fading; residual translational-motion error';
save('dataset_v2.mat', 'Xtrain','ytrain','metaTrain', 'Xval','yval','metaVal', ...
     'Xtest','ytest','metaTest', 'p', 'desc', '-v7.3');
writetable(meta, 'dataset_v2_metadata.csv');

fid = fopen('dataset_v2_description.txt', 'w');
fprintf(fid, 'REALISTIC (v2) SATELLITE TUMBLE DATASET - 6000 micro-Doppler spectrograms\n\n');
fprintf(fid, 'Images : %s\n', desc.images);
fprintf(fid, 'Noise  : %s\n', desc.noise);
fprintf(fid, 'Classes: %s\n', desc.classes);
fprintf(fid, 'Radar  : %s\n', desc.radar);
fprintf(fid, 'Target : %s\n\n', desc.target);
fprintf(fid, 'Split  : train %d, val %d, test %d (equal classes and SNR levels in each)\n', numel(iTr), numel(iVa), numel(iTe));
fclose(fid);

fprintf('Saved dataset_v2.mat, dataset_v2_metadata.csv, dataset_v2_description.txt\n');
fprintf('train %d, val %d, test %d | total time %.1f min\n', numel(iTr), numel(iVa), numel(iTe), toc/60);
