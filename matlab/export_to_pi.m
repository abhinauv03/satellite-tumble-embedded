% EXPORT the best trained model to C code + test files for the Raspberry Pi.
% Run in the SAME folder as best_model_v2.mat and dataset_v2.mat:   export_to_pi
% Result: pi_package.zip  (C code, 30 "golden" images, full test set, MATLAB scores)
clear; clc;
S = load('best_model_v2.mat');                       % net, cfg, classNames, p
D = load('dataset_v2.mat', 'Xtest', 'ytest', 'metaTest');
net = S.net;  cfg = S.cfg;  classNames = S.classNames;
Xt  = D.Xtest;  yt = D.ytest;
outDir = 'pi_package';
if isfolder(outDir), rmdir(outDir, 's'); end
mkdir(outDir);  mkdir(fullfile(outDir, 'golden'));
fprintf('Model: compression setting "%s"\n', cfg.name);

% ---- 1) Entry-point function (same preprocessing as in training) ----
switch cfg.mode
    case 'none',  pre = 'x = img;';
    case 'alpha', pre = sprintf('x = log(1 + %g*img) / log(1 + %g);', cfg.alpha, cfg.alpha);
    case 'db',    pre = 'x = (20*log10(max(img, single(1e-3))) + 60) / 60;';
end
fid = fopen('cnn_predict.m', 'w');
fprintf(fid, '%s\n', 'function scores = cnn_predict(img) %#codegen');
fprintf(fid, '%s\n', 'persistent net');
fprintf(fid, '%s\n', 'if isempty(net)');
fprintf(fid, '%s\n', '    net = coder.loadDeepLearningNetwork(''cnn_net.mat'');');
fprintf(fid, '%s\n', 'end');
fprintf(fid, '%s\n', pre);
fprintf(fid, '%s\n', 'dlX = dlarray(reshape(x, 128, 128, 1, 1), ''SSCB'');');
fprintf(fid, '%s\n', 'dlY = predict(net, dlX);');
fprintf(fid, '%s\n', 'scores = extractdata(dlY);');
fprintf(fid, '%s\n', 'end');
fclose(fid);
save('cnn_net.mat', 'net');

% ---- 2) Generate plain C code (no libraries needed on the Pi) ----
cfgc = coder.config('lib');
cfgc.TargetLang = 'C';
cfgc.GenCodeOnly = true;
cfgc.GenerateReport = false;
cfgc.DeepLearningConfig = coder.DeepLearningConfig('none');
try
    cfgc.HardwareImplementation.ProdHWDeviceType = 'ARM Compatible->ARM 64-bit (LP64)';
catch
    warning('Could not select the ARM 64-bit setting; using default hardware settings.');
end
codegen -config cfgc cnn_predict -args {zeros(128,128,'single')} -d pi_package/codegen

% ---- 3) Golden images (10 per class) + MATLAB reference scores ----
gi = [];
for c = 1:3
    ids = find(yt == classNames{c}, 10);
    gi = [gi; ids(:)];                                  %#ok<AGROW>
end
Sg = minibatchpredict(net, prep(Xt(:,:,:,gi), cfg));
names = strings(numel(gi),1);
for k = 1:numel(gi)
    names(k) = sprintf('img_%02d.bin', k);
    f = fopen(fullfile(outDir,'golden',names(k)), 'w');
    fwrite(f, Xt(:,:,1,gi(k)), 'single');               % 128x128, column-major, 65536 bytes
    fclose(f);
end
tg = table(names, double(yt(gi))-1, Sg(:,1), Sg(:,2), Sg(:,3), ...
    'VariableNames', {'file','true_class','score_slow','score_medium','score_fast'});
writetable(tg, fullfile(outDir, 'golden_scores.csv'));

% ---- 4) Full test set (900 images) + MATLAB reference scores ----
f = fopen(fullfile(outDir,'test_images.bin'), 'w');  fwrite(f, Xt, 'single');  fclose(f);
Sall = minibatchpredict(net, prep(Xt, cfg));
writematrix(Sall, fullfile(outDir, 'test_scores_matlab.csv'));
lab = double(yt) - 1;
writetable(table((0:numel(lab)-1)', lab, D.metaTest.snr_db, ...
    'VariableNames', {'index','true_class','snr_db'}), fullfile(outDir,'test_labels.csv'));
acc = mean(scores2label(Sall, classNames) == yt);
fprintf('\nMATLAB test accuracy of this model: %.2f%%  (the Pi must reproduce this)\n', 100*acc);

% ---- 5) Zip it and show the generated function signature ----
zip('pi_package.zip', outDir);
h = dir(fullfile(outDir, '**', 'cnn_predict.h'));
if ~isempty(h)
    fprintf('\n===== cnn_predict.h (copy this text to Claude) =====\n');
    type(fullfile(h(1).folder, h(1).name));
else
    warning('cnn_predict.h not found - code generation probably failed.');
end
fprintf('\nCreated pi_package.zip\n');

function Xp = prep(X, cfg)
switch cfg.mode
    case 'none',  Xp = X;
    case 'alpha', Xp = log(1 + cfg.alpha*X) / log(1 + cfg.alpha);
    case 'db',    Xp = (20*log10(max(X, 1e-3)) + 60) / 60;
end
end
