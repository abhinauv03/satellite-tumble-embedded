function [s, info] = sim_target(cls, snr_db, p)
% Narrowband micro-Doppler echo of a tumbling satellite.
%   cls    : 1 = Slow, 2 = Medium, 3 = Fast
%   snr_db : SNR relative to the WEAK scatterers' (panels+antenna) power
%   s      : N x 1 complex I/Q time series (noise already added)
%   info   : every random parameter used for this sample (saved as metadata)
t = (0:p.N-1)' / p.fs;
u = [1;0;0];                                   % radar line of sight

% Random rotation frequency inside the class range
f_rot = p.rot_hz(cls,1) + diff(p.rot_hz(cls,:)) * rand;

% Random spin axis, not too close to the line of sight
while true
    k = randn(3,1);  k = k / norm(k);
    if abs(k.'*u) < 0.9, break; end
end

% Scatterer positions (body centre + 2 panel tips + 1 antenna), random orientation
d = randn(3,1); d = d/norm(d);
e = randn(3,1); e = e/norm(e);
L = @(r) r(1) + diff(r)*rand;
L1 = L(p.panel_len);  L2 = L(p.panel_len);  L3 = L(p.antenna_len);
P = [ L1*d,  -L2*d,  L3*e ];                  % 3 x 3

% Amplitudes: body = 1, others 20-30 dB lower  (the dynamic-range problem)
wdb = p.weak_db(1) + diff(p.weak_db)*rand(1,3);
a   = 10.^(-wdb / 20);

% Rotation phase (Rodrigues): range of each point along the line of sight
phi = 2*pi*f_rot*t + 2*pi*rand;
c = cos(phi);  sn = sin(phi);

s = exp(1j*2*pi*rand) * ones(p.N,1);           % body at centre: no micro-Doppler
for i = 1:3
    q = P(:,i);
    r = (u.'*q)*c + (u.'*cross(k,q))*sn + (u.'*k)*(k.'*q)*(1-c);
    s = s + a(i) * exp(1j*2*pi*rand) * exp(-1j*4*pi*r/p.lambda);
end

% AWGN, SNR defined against the weak-scatterer power
sigma2 = sum(a.^2) / 10^(snr_db/10);
s = s + sqrt(sigma2/2) * (randn(p.N,1) + 1j*randn(p.N,1));

info.f_rot      = f_rot;
info.period_s   = 1 / f_rot;
info.cycles     = f_rot * p.T;
info.tilt_deg   = acosd(abs(k.'*u));           % spin-axis angle from line of sight
info.panel1_len = L1;
info.panel2_len = L2;
info.antenna_len= L3;
info.weak_db    = wdb;                         % 1 x 3 (panel1, panel2, antenna)
info.fd_max     = 2*(2*pi*f_rot)*max(vecnorm(P)) / p.lambda;   % Doppler bound (Hz)
if info.fd_max > p.fs/2
    warning('Possible aliasing: fd_max = %.0f Hz > PRF/2', info.fd_max);
end
end
