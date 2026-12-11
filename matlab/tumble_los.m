function out = tumble_los(cls, p)
% Torque-free tumbling of a rigid satellite and the line-of-sight range
% history of 6 scatterers (body, 2 panel tips, antenna, 2 extras).
%   out.t     : time (s)             out.r    : N x 6 ranges relative to centre of mass (m)
%   out.cosn  : |cos| of the angle between the panel normal and the radar line of sight
%   out.info  : all random parameters of this sample
rate = deg2rad(uni(p.rate_dps(cls,:)));              % initial angular speed (rad/s)
Ix   = uni(p.Ix_range);
I    = [Ix; 1; Ix + uni(p.Iz_extra)];                % principal inertias (x,y,z)
d    = randn(3,1);  d = d/norm(d);
w0   = rate * d;                                     % initial spin vector (body frame)
q0   = randn(4,1);  q0 = q0/norm(q0);                % random initial attitude

tc = (0:0.1:p.T)';
[~, Y] = ode45(@(t,y) dyn(y, I), tc, [w0; q0], odeset('RelTol',1e-8,'AbsTol',1e-10));
W = Y(:,1:3);  Q = Y(:,4:7);  Q = Q ./ vecnorm(Q,2,2);

% Scatterers in the body frame (3 x 6)
L1 = uni(p.panel_half);  L2 = uni(p.panel_half);
j  = @() 0.3*(2*rand-1);
P = [ 0.3*(2*rand(3,1)-1), ...                       % 1 body (strong)
      [j(); L1; j()], [j(); -L2; j()], ...           % 2,3 solar-panel tips
      [uni([0.5 1.5]); uni([-0.5 0.5]); uni([0.5 1.5])], ...   % 4 antenna
      rndpt(p), rndpt(p) ];                          % 5,6 extra scatterers

% First row of the rotation matrix (body -> inertial); radar line of sight = x axis
qw = Q(:,1); qx = Q(:,2); qy = Q(:,3); qz = Q(:,4);
a1 = [1-2*(qy.^2+qz.^2), 2*(qx.*qy-qw.*qz), 2*(qx.*qz+qw.*qy)];
rc = a1 * P;                                         % range of each scatterer
cn = abs(a1(:,3));                                   % panel normal = body z axis

t = (0:p.N-1)' / p.fs;
out.t    = t;
out.r    = interp1(tc, rc, t, 'spline');
out.cosn = min(max(interp1(tc, cn, t, 'spline'), 0), 1);

Hb = I .* W(1,:)';                                   % angular momentum (body frame)
wn = vecnorm(W,2,2);
out.info.w0_dps    = rad2deg(rate);
out.info.wmean_dps = rad2deg(mean(wn));
out.info.wmax_dps  = rad2deg(max(wn));
out.info.tilt_deg  = acosd(min(abs(a1(1,:)*Hb)/norm(Hb), 1));   % angular momentum vs line of sight
out.info.Ix = I(1);  out.info.Iz = I(3);
out.info.L1 = L1;    out.info.L2 = L2;
out.info.rmax_m    = max(vecnorm(P));
out.info.fd_max_hz = 2*max(wn)*out.info.rmax_m / p.lambda;
end

function dy = dyn(y, I)
w = y(1:3);  q = y(4:7);
dw = [(I(2)-I(3))*w(2)*w(3)/I(1);
      (I(3)-I(1))*w(3)*w(1)/I(2);
      (I(1)-I(2))*w(1)*w(2)/I(3)];                  % Euler's equations
dq = 0.5*[-q(2)*w(1)-q(3)*w(2)-q(4)*w(3);
           q(1)*w(1)+q(3)*w(3)-q(4)*w(2);
           q(1)*w(2)-q(2)*w(3)+q(4)*w(1);
           q(1)*w(3)+q(2)*w(2)-q(3)*w(1)];          % quaternion kinematics
dy = [dw; dq];
end

function v = uni(r)
v = r(1) + (r(2)-r(1))*rand;
end

function v = rndpt(p)
u = randn(3,1);
v = u/norm(u) * uni(p.extra_radius);
end
