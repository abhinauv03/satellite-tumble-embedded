% STEP 3: train the CNN with every compression setting and compare them.
% 1) Leave quickTest = true and run once (about 2-5 min) to check all is fine.
% 2) Change quickTest to false and run again for the real result.
clear; clc; close all;
quickTest = true;                % <<< CHANGE TO false FOR THE REAL RUN

load('dataset.mat');
classNames = categories(ytrain);
if quickTest
    nSeeds = 1;  maxEpochs = 2;
else
    nSeeds = 3;  maxEpochs = 25;
end

% Compression settings to compare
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
            'LearnRateDropFactor',0.3, 'LearnRateDropPeriod',8, ...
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
        if vAcc > best.valAcc            % choose the model by VALIDATION accuracy
            best.valAcc = vAcc;  best.net = net;  best.cfg = cfg;  best.seed = sd;
        end
    end
end

results = cell2table(rows, 'VariableNames', {'config','seed','valAcc','testAcc','seconds'});
results.config = categorical(results.config, {cfgs.name});
writetable(results, 'ablation_runs.csv');
summ = groupsummary(results, 'config', {'mean','std'}, {'valAcc','testAcc'});
disp(summ);

if quickTest
    est = numel(cfgs) * 3 * 25 * mean(epochTimes) / 60;
    fprintf('\nQUICK TEST OK. Estimated time for the full run: about %.0f minutes.\n', est);
    fprintf('Now set quickTest = false (line 5) and run train_all again.\n');
end

% ---- Detailed look at the best model (chosen by validation accuracy) ----
cfg = best.cfg;  net = best.net;
scores  = minibatchpredict(net, prep(Xtest, cfg));
pred    = scores2label(scores, classNames);
correct = (pred == ytest);
fprintf('\nBEST: %s (seed %d)  val %.2f%%  TEST %.2f%%\n', cfg.name, best.seed, ...
    100*best.valAcc, 100*mean(correct));

C  = accumarray([double(ytest) double(pred)], 1, [3 3]);
Cn = C ./ sum(C,2) * 100;
accSNR = arrayfun(@(v) 100*mean(correct(metaTest.snr_db == v)), p.snr_levels);
edges  = [25 40 55 70 90.01];
bin    = discretize(metaTest.tilt_deg, edges);
accTilt = 100 * accumarray(bin, double(correct), [], @mean);

figure('Position',[60 60 1400 420]);
subplot(1,3,1); imagesc(Cn, [0 100]); axis square; colorbar;
set(gca,'XTick',1:3,'XTickLabel',classNames,'YTick',1:3,'YTickLabel',classNames);
xlabel('Predicted'); ylabel('True'); title('Confusion matrix (% of true class)');
for i = 1:3, for j = 1:3
    text(j, i, sprintf('%d\n(%.0f%%)', C(i,j), Cn(i,j)), 'HorizontalAlignment','center', 'Color','w');
end, end
subplot(1,3,2); plot(p.snr_levels, accSNR, '-o', 'LineWidth',2); grid on;
xlabel('SNR (dB)'); ylabel('Test accuracy (%)'); title('Accuracy vs noise level'); ylim([0 100]);
subplot(1,3,3); bar(accTilt); grid on; ylim([0 100]);
set(gca,'XTickLabel',{'25-40','40-55','55-70','70-90'});
xlabel('Spin-axis tilt (deg)'); ylabel('Test accuracy (%)'); title('Accuracy vs tilt');
exportgraphics(gcf, 'results_best.png');

save('best_model.mat', 'net', 'cfg', 'classNames', 'p');
save('ablation_results.mat', 'results', 'summ');
fprintf('Saved: best_model.mat, ablation_runs.csv, results_best.png\n');

% ================= helper functions =================
function Xp = prep(X, cfg)
switch cfg.mode
    case 'none',  Xp = X;
    case 'alpha', Xp = log(1 + cfg.alpha*X) / log(1 + cfg.alpha);
    case 'db',    Xp = (20*log10(max(X, 1e-3)) + 60) / 60;   % -60..0 dB -> 0..1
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
