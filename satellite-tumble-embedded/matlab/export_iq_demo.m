% Export raw I/Q recordings (one per class, SNR -18 dB) plus MATLAB reference
% spectrograms/scores, so the Raspberry Pi can run the WHOLE chain:
%   raw I/Q -> spectrogram -> CNN -> class      and      wideband echo -> ISAR image
% Run in the v2 folder (needs best_model_v2.mat; run isar_demo once first for the echo file).
clear; clc;
S = load('best_model_v2.mat');  p = S.p;  net = S.net;  cfg = S.cfg;
rng(2026);
outDir = 'pi_extra';
if isfolder(outDir), rmdir(outDir, 's'); end
mkdir(outDir);

names = {'slow','medium','fast'};
nm = strings(3,1);  tc = zeros(3,1);  sc = zeros(3,3);  w0 = zeros(3,1);
for c = 1:3
    [s, info] = sim_target_v2(c, -18, p);
    I = make_spectrogram_v2(s, p);                          % 128 x 128 single
    f = fopen(fullfile(outDir, ['iq_' names{c} '.bin']), 'w');
    fwrite(f, [real(s).'; imag(s).'], 'single');  fclose(f);   % interleaved I,Q float32
    f = fopen(fullfile(outDir, ['spec_' names{c} '.bin']), 'w');
    fwrite(f, I, 'single');  fclose(f);                         % reference spectrogram
    sc(c,:) = minibatchpredict(net, prep(reshape(I,128,128,1,1), cfg));
    nm(c) = names{c};  tc(c) = c-1;  w0(c) = info.w0_dps;
end
T = table(nm, tc, sc(:,1), sc(:,2), sc(:,3), w0, 'VariableNames', ...
    {'name','true_class','score_slow','score_medium','score_fast','omega0_dps'});
writetable(T, fullfile(outDir, 'iq_reference.csv'));
disp(T);

for fn = {'echo_demo.bin','echo_demo_info.txt'}
    if isfile(fn{1}), copyfile(fn{1}, outDir);
    else, warning('%s not found - run isar_demo first, then run this script again.', fn{1}); end
end
zip('pi_extra.zip', outDir);
fprintf('\nCreated pi_extra.zip\n');

function Xp = prep(X, cfg)
switch cfg.mode
    case 'none',  Xp = X;
    case 'alpha', Xp = log(1 + cfg.alpha*X) / log(1 + cfg.alpha);
    case 'db',    Xp = (20*log10(max(X, 1e-3)) + 60) / 60;
end
end
