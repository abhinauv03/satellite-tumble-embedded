% Train the CNN on the REALISTIC (v2) dataset with every compression setting.
% Run:  train_all_v2      (about 15-30 minutes; one line is printed per training)
clear; clc; close all;
quickTest = false;               % set true for a 2-minute dry run

load('dataset_v2.mat');
classNames = categories(ytrain);
if quickTest, nSeeds = 1;  maxEpochs = 2;
else,         nSeeds = 3;  maxEpochs = 30; end

cfgs = struct('name',  {'none','alpha1','alpha10','alpha100','dB'}, ...
              'mode',  {'none','alpha','alpha','alpha','db'}, ...
              'alpha', {0, 1, 10, 100, 0});

rows = {};  best.valAcc = -1;  epochTimes = [];
for ci = 1:numel(cfgs)
    cfg = cfgs(ci);
    Xtr = prep(Xtrain, cfg);  Xva = prep(Xval, cfg);  Xte = prep(Xtest, cfg);
    for sd = 1:nSeeds
        rng(sd);
        fprintf('Training: %-9s seed %d ... ', cfg.name, sd);
        opts = trainingOptions('adam', ...
            'InitialLearnRate',1e-3, 'MaxEpochs',maxEpochs, 'MiniBatchSize',64, ...
            'Shuffle','every-epoch', 'LearnRateSchedule','piecewise', ...
            'LearnRateDropFactor',0.3, 'LearnRateDropPeriod',10, ...
            'ValidationData',{Xva, yval}, 'ValidationFrequency',30, ...
            'OutputNetwork','best-validation', 'Verbose',false, 'Plots','none');
        t0  = tic;
        net = trainnet(Xtr, ytrain, make_net(), 'crossentropy', opts);
        secs = toc(t0);
        vAcc = accuracy_of(net, Xva, yval, classNames);
        tAcc = accuracy_of(net, Xte, ytest, classNames);
        fprintf('val %.2f%%  test %.2f%%  (%.0f s)\n', 100*vAcc, 100*tAcc, secs);
        rows(end+1,:) = {cfg.name, sd, vAcc, tAcc, secs};          %#ok<SAGROW>
        epochTimes(end+1) = secs / maxEpochs;                       %#ok<SAGROW>
        if vAcc > best.valAcc                % model chosen by VALIDATION accuracy
            best.valAcc = vAcc;  best.net = net;  best.cfg = cfg;  best.seed = sd;
        end
    end
end

results = cell2table(rows, 'VariableNames', {'config','seed','valAcc','testAcc','seconds'});
results.config = categorical(results.config, {cfgs.name});
writetable(results, 'ablation_runs_v2.csv');
summ = groupsummary(results, 'config', {'mean','std'}, {'valAcc','testAcc'});
disp(summ);

% ---- Detailed analysis of the best model ----
cfg = best.cfg;  net = best.net;
scores  = minibatchpredict(net, prep(Xtest, cfg));
pred    = scores2label(scores, classNames);
correct = (pred == ytest);
fprintf('\nBEST: %s (seed %d)  val %.2f%%  TEST %.2f%%\n', cfg.name, best.seed, 100*best.valAcc, 100*mean(correct));

C  = accumarray([double(ytest) double(pred)], 1, [3 3]);
Cn = C ./ sum(C,2) * 100;
accSNR  = arrayfun(@(v) 100*mean(correct(metaTest.snr_db == v)), p.snr_levels);
bin     = discretize(metaTest.tilt_deg, [0 22.5 45 67.5 90.01]);
accTilt = 100 * accumarray(bin, double(correct), [], @mean);
x  = metaTest.omega0_dps;  xs = sort(x);
ed = unique(xs(round(linspace(1, numel(xs), 9))));  ed(end) = ed(end) + 1e-6;
rb = discretize(x, ed);
accRate = 100 * accumarray(rb, double(correct), [], @mean);
ctr     = accumarray(rb, x, [], @median);

figure('Position',[60 60 1150 800]);
subplot(2,2,1); imagesc(Cn, [0 100]); axis square; colorbar;
set(gca,'XTick',1:3,'XTickLabel',classNames,'YTick',1:3,'YTickLabel',classNames);
xlabel('Predicted'); ylabel('True'); title('Confusion matrix (% of true class)');
for i = 1:3, for j = 1:3
    text(j, i, sprintf('%d\n(%.0f%%)', C(i,j), Cn(i,j)), 'HorizontalAlignment','center', 'Color','w');
end, end
subplot(2,2,2); plot(p.snr_levels, accSNR, '-o', 'LineWidth',2); grid on; ylim([0 100]);
xlabel('Per-pulse SNR of body echo (dB)'); ylabel('Test accuracy (%)'); title('Accuracy vs noise level');
subplot(2,2,3); bar(accTilt); grid on; ylim([0 100]);
set(gca,'XTickLabel',{'0-22','22-45','45-67','67-90'});
xlabel('Angular-momentum tilt from line of sight (deg)'); ylabel('Test accuracy (%)'); title('Accuracy vs tilt');
subplot(2,2,4); bar(accRate); grid on; ylim([0 100]);
set(gca,'XTick',1:numel(ctr),'XTickLabel',compose('%.1f',ctr));
xlabel('Initial tumble rate (deg/s)'); ylabel('Test accuracy (%)'); title('Accuracy vs tumble rate');
exportgraphics(gcf, 'results_best_v2.png');

save('best_model_v2.mat', 'net', 'cfg', 'classNames', 'p');
save('ablation_results_v2.mat', 'results', 'summ');
fprintf('Saved: best_model_v2.mat, ablation_runs_v2.csv, results_best_v2.png\n');

% ================= helper functions =================
function Xp = prep(X, cfg)
switch cfg.mode
    case 'none',  Xp = X;
    case 'alpha', Xp = log(1 + cfg.alpha*X) / log(1 + cfg.alpha);
    case 'db',    Xp = (20*log10(max(X, 1e-3)) + 60) / 60;
end
end

function layers = make_net()
nf = [8 16 32 32 32];
layers = imageInputLayer([128 128 1], 'Normalization','none');
for b = 1:numel(nf)
    layers = [layers
        convolution2dLayer(3, nf(b), 'Padding','same')
        batchNormalizationLayer
        reluLayer
        maxPooling2dLayer(2, 'Stride',2)];                      %#ok<AGROW>
end
layers = [layers
    globalAveragePooling2dLayer
    dropoutLayer(0.2)
    fullyConnectedLayer(3)
    softmaxLayer];
end

function a = accuracy_of(net, X, y, classNames)
scores = minibatchpredict(net, X);
a = mean(scores2label(scores, classNames) == y);
end
