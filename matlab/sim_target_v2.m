function [s, info] = sim_target_v2(cls, snr_db, p)
% Narrowband I/Q echo of a tumbling satellite with realistic effects:
% torque-free tumbling, flat-panel specular flashes, slow fading,
% residual translational-motion error and thermal noise.
m = tumble_los(cls, p);
t = m.t;  N = p.N;

wdb = p.weak_db(1) + diff(p.weak_db)*rand(1,5);
a   = [1, 10.^(-wdb/20)];                            % body = 1, others weaker

th0 = deg2rad(p.glint_deg(1) + diff(p.glint_deg)*rand);
g   = p.glint_floor + (1-p.glint_floor)*exp(-(acos(m.cosn)/th0).^2);   % panel flash gain

tk = (0:10:p.T+20)';
s  = zeros(N,1);
for i = 1:6
    A = a(i);
    if i == 2 || i == 3, A = A .* g; end             % panels flash when facing the radar
    fade = exp(interp1(tk, p.fade_sigma*randn(numel(tk),1), t, 'spline'));
    s = s + A .* fade .* exp(1j*2*pi*rand) .* exp(-1j*4*pi*m.r(:,i)/p.lambda);
end

% Residual translational motion (imperfect motion compensation)
f0 = p.resid_f0    * (2*rand-1);
ch = p.resid_chirp * (2*rand-1);
s  = s .* exp(1j*2*pi*(f0*t + 0.5*ch*t.^2));

% Thermal noise: per-pulse SNR of the dominant (body) echo, amplitude 1
sigma2 = 1 / 10^(snr_db/10);
s = s + sqrt(sigma2/2) * (randn(N,1) + 1j*randn(N,1));

info = m.info;
info.glint_deg  = rad2deg(th0);
info.f0_hz      = f0;
info.chirp_hzps = ch;
if info.fd_max_hz > p.fmax
    warning('Doppler bound %.0f Hz exceeds image range +/-%d Hz', info.fd_max_hz, p.fmax);
end
end
