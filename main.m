clc;
clear all;
close all;

%% ---- Input Data ----
DNI        = [0 0 0 0 50 150 300 500 700 850 900 950 1000 950 850 700 500 300 150 50 0 0 0 0];
wind_speed = [4 4 5 5 6 7 8 9 10 10 9 8 7 7 6 6 7 8 9 10 8 7 6 5];
time       = (1:24)';

%% =========================================================
%% STEP 1 — Solar Thermal Generation (kWth)
%% =========================================================
solar_thermal = solar_csp_thermal(DNI);   % kWth — heat output of CSP dish
disp('Solar Thermal Heat Output (kWth):')
disp(solar_thermal)

%% =========================================================
%% [C1] STEP 1b — Convert Solar Thermal to Electricity via ORC Turbine
%% =========================================================
% Physical rationale: the dish CSP generates heat (kWth). This heat drives
% an Organic Rankine Cycle (ORC) or Stirling engine to produce electricity
% (kWe). Only this electrical output can power the electrolyzer or the load.
% eta_turbine = 0.35 is a conservative, realistic value for dish-ORC systems.
eta_turbine    = 0.35;                          % ORC/turbine efficiency (-)
solar_electric = solar_thermal * eta_turbine;   % kWe

disp('Solar Electric Output after ORC Turbine (kWe):')
disp(solar_electric)

%% =========================================================
%% STEP 2 — Thermal Energy Storage (stores kWth in molten salt)
%% =========================================================
[thermal_storage, storage_capacity] = thermal_storage_model(solar_thermal);
disp('Thermal Storage Capacity (kWh_th):')
disp(storage_capacity)
disp('Cumulative Thermal Energy Stored (kWh_th):')
disp(thermal_storage)

%% =========================================================
%% STEP 3 — Wind Turbine Power (kWe)
%% =========================================================
windPower = wind_turbine_model(wind_speed);
disp('Wind Power Generation (kWe):')
disp(windPower)

%% =========================================================
%% STEP 4 — Total Electrical Power Available for Electrolyzer (kWe)
%% =========================================================
% [C1]: Use solar_electric (kWe), NOT raw solar_thermal (kWth)
total_power = solar_electric + windPower;
disp('Total Electrical Power to Electrolyzer (kWe):')
disp(total_power)

%% ---- Base Energy Plots ----
figure
subplot(2,2,1)
plot(time, solar_thermal,'r-o','LineWidth',2,'MarkerSize',5); hold on
plot(time, solar_electric,'b--s','LineWidth',2,'MarkerSize',5)
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Power (kW)','FontWeight','bold')
title('[C1] Solar CSP: Heat vs ORC Electrical Output','FontWeight','bold')
legend('Thermal Heat (kWth)','Electric after ORC (kWe)','Location','northeast')
grid on

subplot(2,2,2)
plot(time, thermal_storage,'Color',[0.8 0.4 0],'LineWidth',2)
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Thermal Stored (kWh_{th})','FontWeight','bold')
title('Thermal Energy Storage (Molten Salt)','FontWeight','bold')
grid on

subplot(2,2,3)
plot(time, windPower,'g-^','LineWidth',2,'MarkerSize',5)
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Wind Power (kWe)','FontWeight','bold')
title('Wind Turbine Power Generation','FontWeight','bold')
grid on

subplot(2,2,4)
plot(time, total_power,'k-d','LineWidth',2,'MarkerSize',5)
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Total Electrical Power (kWe)','FontWeight','bold')
title('[C1] Total kWe to Electrolyzer (Solar ORC + Wind)','FontWeight','bold')
grid on

%% =========================================================
%% STEP 5 — Hydrogen Production via Electrolysis
%% =========================================================
eta_electrolyzer = 0.70;    % PEM electrolyzer efficiency (industrial grade)
HHV              = 39.4;    % Higher Heating Value of H2 (kWh/kg)

% [C1]: total_power is now purely kWe — correct physical input
H2_production = (total_power .* eta_electrolyzer) ./ HHV;   % kg/h
disp('Hydrogen Production Rate (kg/h):')
disp(H2_production)

%% =========================================================
%% [C2] STEP 6 — Dynamic Hydrogen Storage with Fuel Cell Discharge
%% =========================================================
% Physical rationale: the H2 tank state-of-charge changes each hour.
% Produced H2 charges the tank; H2 consumed by the fuel cell discharges it.
% Fuel cell can only use H2 that is actually in the tank at that moment.
% This prevents the previous overestimation of H2 and fuel cell output.

LHV    = 33.3;    % Lower Heating Value of H2 (kWh/kg)
eta_fc = 0.60;    % PEM fuel cell efficiency (industrial grade)
H_tank_max = 500; % Maximum H2 tank capacity (kg)

H_storage     = zeros(1,24);   % Tank state-of-charge each hour (kg)
H2_used_fc    = zeros(1,24);   % H2 actually consumed by fuel cell (kg/h)
power_from_H2 = zeros(1,24);   % Electrical output of fuel cell (kWe)

for t = 1:24
    % 1) Charge: add produced H2 to tank
    if t == 1
        H_storage(t) = H2_production(t);
    else
        H_storage(t) = H_storage(t-1) + H2_production(t);
    end
    % Clamp to tank capacity
    H_storage(t) = min(H_storage(t), H_tank_max);

    % 2) Discharge: fuel cell dispatches H2 from storage
    %    Demand rate = same as production rate (symmetric, conservative)
    H2_demanded_fc = H2_production(t);

    % [C2]: Only consume what is physically available in tank
    H2_used_fc(t) = min(H_storage(t), H2_demanded_fc);

    % Deduct consumed H2 from tank
    H_storage(t) = H_storage(t) - H2_used_fc(t);

    % 3) Fuel cell electrical output from actual H2 consumed
    power_from_H2(t) = H2_used_fc(t) * LHV * eta_fc;
end

disp('H2 Storage State-of-Charge (kg):')
disp(H_storage)
disp('H2 Consumed by Fuel Cell (kg/h):')
disp(H2_used_fc)
disp('Fuel Cell Electrical Output (kWe):')
disp(power_from_H2)

%% ---- H2 System Plots ----
figure
subplot(2,2,1)
plot(time, H2_production,'b-o','LineWidth',2,'MarkerSize',6)
xlabel('Time (Hour)','FontWeight','bold')
ylabel('H_2 Produced (kg/h)','FontWeight','bold')
title('Hydrogen Production (Electrolysis)','FontWeight','bold')
grid on

subplot(2,2,2)
plot(time, H_storage,'m-s','LineWidth',2,'MarkerSize',6)
yline(H_tank_max,'r--','LineWidth',1.5,'Label','Tank Max (500 kg)')
xlabel('Time (Hour)','FontWeight','bold')
ylabel('H_2 in Storage (kg)','FontWeight','bold')
title('[C2] H_2 Storage — Dynamic (Charge & Discharge)','FontWeight','bold')
grid on

subplot(2,2,3)
plot(time, H2_used_fc,'r-^','LineWidth',2,'MarkerSize',6)
xlabel('Time (Hour)','FontWeight','bold')
ylabel('H_2 Consumed (kg/h)','FontWeight','bold')
title('[C2] H_2 Consumed by Fuel Cell (from Tank)','FontWeight','bold')
grid on

subplot(2,2,4)
plot(time, power_from_H2,'k-d','LineWidth',2,'MarkerSize',6)
xlabel('Time (Hour)','FontWeight','bold')
ylabel('FC Output (kWe)','FontWeight','bold')
title('[C2] Fuel Cell Electrical Output (kWe)','FontWeight','bold')
grid on

%% ---- Electrolyzer H2 & O2 Production ----
O2_production = H2_production * 7.94;   % Stoichiometric ratio: ~7.94 kg O2 per kg H2
figure
plot(time, H2_production,'b-o','LineWidth',2,'MarkerSize',6); hold on
plot(time, O2_production,'g-s','LineWidth',2,'MarkerSize',6)
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Mass Flow Rate (kg/h)','FontWeight','bold')
title('Electrolyzer Production: H_2 and O_2','FontWeight','bold')
legend('H_2 (kg/h)','O_2 (kg/h)','Location','northeast')
grid on

%% =========================================================
%% STEP 7 — Save Base Results to Excel
%% =========================================================
results_base = table(time, DNI', solar_thermal', solar_electric', thermal_storage', ...
    wind_speed', windPower', total_power', ...
    H2_production', H2_used_fc', H_storage', power_from_H2', ...
    'VariableNames',{ ...
        'Hour','Solar_Radiation_Wm2', ...
        'Solar_Thermal_kWth','Solar_Electric_kWe','Thermal_Storage_kWhth', ...
        'Wind_Speed_ms','Wind_Power_kWe','Total_Elec_Power_kWe', ...
        'H2_Produced_kg_h','H2_Used_FC_kg_h','H2_Storage_kg','FC_Power_kWe'});
writetable(results_base,'Hybrid_Base_Results.xlsx');
disp('Base results saved to Hybrid_Base_Results.xlsx')


%% =========================================================
%% PART A: LINEAR MATHEMATICAL MODEL — OPTIMAL HOURLY DISPATCH
%% =========================================================
%%
%% Problem Formulation:
%%   Decision variables per hour t:
%%     x1(t) = Solar ORC power dispatched to load (kWe)
%%     x2(t) = Wind power dispatched to load (kWe)
%%     x3(t) = H2 fuel cell power dispatched to load (kWe)
%%     x4(t) = Grid import power (kWe)
%%
%%   Objective: minimize total hourly operational cost
%%     min  c_s·x1(t) + c_w·x2(t) + c_H2·x3(t) + c_g·x4(t)
%%
%%   Subject to:
%%     x1 + x2 + x3 + x4 = D(t)           [load balance — EQUALITY: supply == demand]
%%     0 <= x1(t) <= solar_electric(t)     [C1: solar availability, kWe only]
%%     0 <= x2(t) <= windPower(t)          [wind availability]
%%     0 <= x3(t) <= power_from_H2(t)     [C2: dynamic H2 tank availability]
%%     0 <= x4(t) <= P_grid_max           [grid import capacity cap]
%%
%%   Note: equality load balance is physically correct — the LP dispatches
%%   exactly what is needed. Grid import fills any remaining gap up to P_grid_max.
%% =========================================================

disp('=======================================================')
disp('PART A: LINEAR MATHEMATICAL MODEL — LP DISPATCH')
disp('=======================================================')

%% Industrial Load Profile (kW) — realistic 24-hour shift-based demand
load_demand = [800 750 700 720 780 900 1100 1300 1500 1600 ...
               1650 1700 1750 1700 1650 1600 1500 1400 1300 1200 ...
               1100 1000 900 820];

%% Techno-economic Parameters (industry-validated)
% P_grid_max must cover the worst-case gap when renewables are insufficient.
% Peak demand = 1750 kW. Max renewable = solar_electric + wind + H2 ~ 100-450 kW.
% Therefore grid must be able to supply up to 1750 kW to guarantee feasibility.
P_grid_max = 1800;   % Grid import capacity (kW) — sized to cover peak industrial demand
c_solar    = 0.04;   % LCOE — solar CSP ORC ($/kWh)
c_wind     = 0.03;   % LCOE — onshore wind ($/kWh)
c_H2       = 0.08;   % H2 fuel cell generation cost ($/kWh)
c_grid     = 0.18;   % Industrial grid tariff, India ($/kWh)

x1_opt        = zeros(1,24);
x2_opt        = zeros(1,24);
x3_opt        = zeros(1,24);
x4_opt        = zeros(1,24);
dispatch_cost = zeros(1,24);
unmet_load    = zeros(1,24);

fprintf('\n%-5s %-11s %-11s %-11s %-11s %-12s %-12s\n', ...
    'Hour','Solar(kWe)','Wind(kWe)','H2(kWe)','Grid(kWe)','Demand(kW)','Cost($/h)');

opts_lp = optimoptions('linprog','Display','off');

for t = 1:24
    f_lp = [c_solar; c_wind; c_H2; c_grid];

    % EQUALITY constraint: x1+x2+x3+x4 = D(t)  — exact load balance
    % This prevents over-supply and makes the dispatch physically correct.
    Aeq_lp = [1 1 1 1];
    beq_lp = load_demand(t);

    % Inequality constraints for upper bounds only
    A_lp = [1  0  0  0;   % x1 <= solar_electric(t)  [C1]
            0  1  0  0;   % x2 <= windPower(t)
            0  0  1  0;   % x3 <= power_from_H2(t)   [C2]
            0  0  0  1];  % x4 <= P_grid_max
    b_lp = [solar_electric(t);
            windPower(t);
            power_from_H2(t);
            P_grid_max];

    lb_lp = [0; 0; 0; 0];
    ub_lp = [solar_electric(t); windPower(t); power_from_H2(t); P_grid_max];

    [x_sol, fval, exitflag] = linprog(f_lp, A_lp, b_lp, Aeq_lp, beq_lp, lb_lp, ub_lp, opts_lp);

    if exitflag == 1
        x1_opt(t) = x_sol(1);
        x2_opt(t) = x_sol(2);
        x3_opt(t) = x_sol(3);
        x4_opt(t) = x_sol(4);
        dispatch_cost(t) = fval;
    else
        % Infeasible (total available < demand): greedy fallback — cheapest first
        x1_opt(t) = min(solar_electric(t), load_demand(t));
        rem = max(0, load_demand(t) - x1_opt(t));
        x2_opt(t) = min(windPower(t), rem);
        rem = max(0, rem - x2_opt(t));
        x3_opt(t) = min(power_from_H2(t), rem);
        rem = max(0, rem - x3_opt(t));
        x4_opt(t) = min(P_grid_max, rem);
        dispatch_cost(t) = c_solar*x1_opt(t) + c_wind*x2_opt(t) + ...
                           c_H2*x3_opt(t) + c_grid*x4_opt(t);
    end

    unmet_load(t) = max(0, load_demand(t) - x1_opt(t) - x2_opt(t) - x3_opt(t) - x4_opt(t));

    fprintf('%-5d %-11.1f %-11.1f %-11.1f %-11.1f %-12.1f %-12.4f\n', ...
        t, x1_opt(t), x2_opt(t), x3_opt(t), x4_opt(t), load_demand(t), dispatch_cost(t));
end

fprintf('\nTotal Daily Dispatch Cost : $%.2f\n', sum(dispatch_cost));
fprintf('Total Unmet Load          : %.2f kWh\n', sum(unmet_load));

%% ---- LP Dispatch Plot ----
% Stack order bottom→top: Solar(1) → Wind(2) → H2(3) → Grid(4)
% Colors assigned to match each source clearly
fig_colors = [0.10 0.45 0.75;   % Solar ORC — blue   (bottom)
              0.18 0.65 0.30;   % Wind      — green
              0.95 0.65 0.05;   % H2 FC     — amber
              0.75 0.20 0.20];  % Grid      — red    (top)

figure
h_area = area(time, [x1_opt', x2_opt', x3_opt', x4_opt']);
for k = 1:4
    h_area(k).FaceColor = fig_colors(k,:);
    h_area(k).FaceAlpha = 0.88;
    h_area(k).EdgeColor = 'none';
end
hold on
h_dem = plot(time, load_demand,'k--','LineWidth',2.5);

xlabel('Time (Hour)','FontWeight','bold')
ylabel('Power (kWe)','FontWeight','bold')
title('[LP] Optimal Hourly Dispatch — Energy Mix  (Supply = Demand)','FontWeight','bold')

% Legend lists from TOP of stack downward, then demand line
% This matches what the eye sees in the chart (Grid is dominant/top layer)
legend([h_area(4) h_area(3) h_area(2) h_area(1) h_dem], ...
    'Grid Import (kWe)','H_2 Fuel Cell (kWe)','Wind (kWe)', ...
    'Solar ORC (kWe)','Load Demand (kW)', ...
    'Location','northwest')
xlim([1 24])
ylim([0 max(load_demand)*1.1])
grid on

figure
bar(time, dispatch_cost,'FaceColor',[0.2 0.6 0.9])
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Dispatch Cost ($/h)','FontWeight','bold')
title('[LP] Hourly Optimal Dispatch Cost','FontWeight','bold')
grid on


%% =========================================================
%% PART B: MULTI-OBJECTIVE OPTIMIZATION (MOO) — PARETO ANALYSIS
%% =========================================================
%%
%% Three competing objectives (daily totals):
%%   f1 = min  Total operational cost ($)
%%   f2 = min  Total CO2 emissions (kg)
%%   f3 = max  Energy Security Index: ESI = RE_supply / Load  [0,1]
%%
%% Method: Weighted-Sum Scalarization, uniform 3-weight grid
%%   F(x) = w1 * f1_norm(x) + w2 * f2_norm(x) - w3 * ESI(x)
%%   w1 + w2 + w3 = 1, scanned over (n_div+1)*(n_div+2)/2 combinations
%%
%% CO2 Emission Factors (lifecycle basis, kg CO2/kWh):
%%   Solar ORC    : 0.020  (dish-Stirling/ORC lifecycle LCA)
%%   Wind         : 0.010  (onshore wind lifecycle LCA)
%%   H2 Fuel Cell : 0.050  (green H2 pathway, approximate)
%%   Grid Import  : 0.820  (Indian grid, CEA 2024 average)
%% =========================================================

disp('=======================================================')
disp('PART B: MULTI-OBJECTIVE OPTIMIZATION — PARETO FRONT')
disp('=======================================================')

ef_solar = 0.020;
ef_wind  = 0.010;
ef_H2    = 0.050;
ef_grid  = 0.820;

%% Generate uniform 3-weight grid (w1+w2+w3 = 1)
n_div = 9;
W = [];
for i = 0:n_div
    for j = 0:(n_div - i)
        k = n_div - i - j;
        W = [W; i/n_div, j/n_div, k/n_div]; %#ok<AGROW>
    end
end
n_cases = size(W,1);
fprintf('Running %d weight combinations for Pareto analysis...\n', n_cases)

pareto_cost = zeros(n_cases,1);
pareto_CO2  = zeros(n_cases,1);
pareto_ESI  = zeros(n_cases,1);

% Normalization references — worst-case (all-grid) scenario
ref_cost_day = sum(load_demand) * c_grid;
ref_CO2_day  = sum(load_demand) * ef_grid;

opts_fmc = optimoptions('fmincon','Display','off','Algorithm','interior-point', ...
                         'MaxIterations',500,'OptimalityTolerance',1e-7);

for w = 1:n_cases
    w1 = W(w,1);  w2 = W(w,2);  w3 = W(w,3);
    tot_cost = 0;  tot_CO2 = 0;  tot_ESI = 0;

    for t = 1:24
        % [C1] Use solar_electric; [C2] use dynamic power_from_H2
        P_sol_av = solar_electric(t);
        P_win_av = windPower(t);
        P_H2_av  = power_from_H2(t);
        D_t      = load_demand(t);

        f_moo = @(x) moo_objective(x, P_sol_av, P_win_av, P_H2_av, D_t, P_grid_max, ...
                                    c_solar, c_wind, c_H2, c_grid, ...
                                    ef_solar, ef_wind, ef_H2, ef_grid, ...
                                    w1, w2, w3, ref_cost_day, ref_CO2_day);
        nonlcon = @(x) moo_constraints(x, P_sol_av, P_win_av, P_H2_av, D_t, P_grid_max);

        [x_moo, ~, ef_exit] = fmincon(f_moo, [0.5;0.5;0.5], [], [], [], [], ...
                                       [0;0;0], [1;1;1], nonlcon, opts_fmc);
        if ef_exit <= 0
            x_moo = [1;1;1];
        end

        P_s = x_moo(1)*P_sol_av;
        P_w = x_moo(2)*P_win_av;
        P_h = x_moo(3)*P_H2_av;
        P_g = min(max(0, D_t - P_s - P_w - P_h), P_grid_max);

        tot_cost = tot_cost + c_solar*P_s + c_wind*P_w + c_H2*P_h + c_grid*P_g;
        tot_CO2  = tot_CO2  + ef_solar*P_s + ef_wind*P_w + ef_H2*P_h + ef_grid*P_g;
        tot_ESI  = tot_ESI  + (P_s+P_w+P_h)/max(D_t,1);
    end

    pareto_cost(w) = tot_cost;
    pareto_CO2(w)  = tot_CO2;
    pareto_ESI(w)  = tot_ESI / 24;
end
disp('MOO Pareto analysis complete.')

%% ---- Pareto Front Plots ----
figure
scatter(pareto_cost, pareto_CO2, 70, pareto_ESI*100,'filled', ...
    'MarkerEdgeColor','k','LineWidth',0.4)
colormap(jet); cb = colorbar;
cb.Label.String = 'Avg Energy Security Index (%)';
cb.Label.FontWeight = 'bold';
xlabel('Total Daily Cost ($)','FontWeight','bold')
ylabel('Total Daily CO_2 Emissions (kg)','FontWeight','bold')
title('Pareto Front: Cost vs CO_2  [Colour = ESI]','FontWeight','bold')
grid on

figure
scatter(pareto_cost, pareto_ESI*100, 70, pareto_CO2,'filled', ...
    'MarkerEdgeColor','k','LineWidth',0.4)
colormap(cool); cb2 = colorbar;
cb2.Label.String = 'CO_2 Emissions (kg/day)';
cb2.Label.FontWeight = 'bold';
xlabel('Total Daily Cost ($)','FontWeight','bold')
ylabel('Avg Energy Security Index (%)','FontWeight','bold')
title('Pareto Front: Cost vs Energy Security  [Colour = CO_2]','FontWeight','bold')
grid on

figure
scatter3(pareto_cost, pareto_CO2, pareto_ESI*100, 60, pareto_ESI*100,'filled')
colormap(parula); colorbar
xlabel('Cost ($)','FontWeight','bold')
ylabel('CO_2 (kg)','FontWeight','bold')
zlabel('ESI (%)','FontWeight','bold')
title('3-D Pareto Surface: Cost | CO_2 | Energy Security','FontWeight','bold')
grid on


%% =========================================================
%% PART C: IMPACT ANALYSIS — ENERGY SECURITY, COST REDUCTION,
%%         AND CARBON EMISSION MITIGATION (PER HOUR)
%% =========================================================

disp('=======================================================')
disp('PART C: HOURLY IMPACT ANALYSIS')
disp('=======================================================')

%% Baseline: 100% Grid (no renewables, worst case)
baseline_cost_ph = load_demand * c_grid;    % $/h
baseline_CO2_ph  = load_demand * ef_grid;   % kg CO2/h

%% Hybrid System (LP optimal dispatch)
%% [C1] x1_opt is kWe (solar ORC); [C2] x3_opt bounded by dynamic H2 tank
hybrid_cost_ph = dispatch_cost;
hybrid_CO2_ph  = ef_solar*x1_opt + ef_wind*x2_opt + ef_H2*x3_opt + ef_grid*x4_opt;

%% Energy Security Index (ESI) per hour
%%   ESI(t) = Renewable energy supplied / Total load demanded
%%   Range: 0 (fully grid-dependent) to 1 (fully renewable)
hybrid_RE_ph  = x1_opt + x2_opt + x3_opt;
hybrid_ESI_ph = hybrid_RE_ph ./ max(load_demand, 1);

%% Hourly Difference Metrics
cost_red_pct  = (baseline_cost_ph - hybrid_cost_ph) ./ baseline_cost_ph * 100;
CO2_red_pct   = (baseline_CO2_ph  - hybrid_CO2_ph)  ./ baseline_CO2_ph  * 100;
cost_saved_ph = baseline_cost_ph - hybrid_cost_ph;
CO2_saved_ph  = baseline_CO2_ph  - hybrid_CO2_ph;
ESI_pct       = hybrid_ESI_ph * 100;

%% Print Hourly Table
fprintf('\n%-5s %-10s %-10s %-10s %-10s %-10s %-10s %-8s\n', ...
    'Hour','Base$/h','Hyb$/h','Cost%','BaseCO2','HybCO2','CO2%','ESI%');
for t = 1:24
    fprintf('%-5d %-10.2f %-10.2f %-10.1f %-10.2f %-10.2f %-10.1f %-8.1f\n', ...
        t, baseline_cost_ph(t), hybrid_cost_ph(t), cost_red_pct(t), ...
        baseline_CO2_ph(t), hybrid_CO2_ph(t), CO2_red_pct(t), ESI_pct(t));
end

fprintf('\n===== DAILY SUMMARY =====\n')
fprintf('Baseline Total Cost       : $%.2f/day\n',  sum(baseline_cost_ph))
fprintf('Hybrid Total Cost         : $%.2f/day\n',  sum(hybrid_cost_ph))
fprintf('Cost Saved                : $%.2f/day  (%.1f%%)\n', ...
    sum(cost_saved_ph), sum(cost_saved_ph)/sum(baseline_cost_ph)*100)
fprintf('Baseline CO2              : %.2f kg/day\n', sum(baseline_CO2_ph))
fprintf('Hybrid CO2                : %.2f kg/day\n', sum(hybrid_CO2_ph))
fprintf('CO2 Mitigated             : %.2f kg/day  (%.1f%%)\n', ...
    sum(CO2_saved_ph), sum(CO2_saved_ph)/sum(baseline_CO2_ph)*100)
fprintf('Avg Energy Security Index : %.1f%%\n', mean(ESI_pct))
fprintf('Peak ESI Hour             : Hour %d  (%.1f%%)\n', ...
    find(ESI_pct==max(ESI_pct),1), max(ESI_pct))

%% ---- Impact Analysis Plots ----

figure  % Cost Comparison
b1 = bar(time, [baseline_cost_ph', hybrid_cost_ph'],'grouped');
b1(1).FaceColor = [0.85 0.33 0.10];
b1(2).FaceColor = [0.18 0.55 0.34];
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Operational Cost ($/h)','FontWeight','bold')
title('Hourly Cost: Grid Baseline vs Hybrid System','FontWeight','bold')
legend('Baseline (Grid Only)','Hybrid Renewable System','Location','northwest')
grid on

figure  % CO2 Comparison
b2 = bar(time, [baseline_CO2_ph', hybrid_CO2_ph'],'grouped');
b2(1).FaceColor = [0.60 0.20 0.00];
b2(2).FaceColor = [0.00 0.60 0.40];
xlabel('Time (Hour)','FontWeight','bold')
ylabel('CO_2 Emissions (kg/h)','FontWeight','bold')
title('Hourly CO_2: Grid Baseline vs Hybrid System','FontWeight','bold')
legend('Baseline (Grid Only)','Hybrid System','Location','northwest')
grid on

figure  % Cost Reduction %
bar(time, cost_red_pct,'FaceColor',[0.18 0.72 0.35])
yline(mean(cost_red_pct),'r--','LineWidth',2, ...
    'Label',sprintf('Daily Avg = %.1f%%', mean(cost_red_pct)))
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Cost Reduction (%)','FontWeight','bold')
title('Hourly Cost Reduction (%) — Hybrid vs Grid Baseline','FontWeight','bold')
ylim([0 max(cost_red_pct)*1.3])
grid on

figure  % CO2 Mitigation %
bar(time, CO2_red_pct,'FaceColor',[0.90 0.45 0.10])
yline(mean(CO2_red_pct),'b--','LineWidth',2, ...
    'Label',sprintf('Daily Avg = %.1f%%', mean(CO2_red_pct)))
xlabel('Time (Hour)','FontWeight','bold')
ylabel('CO_2 Reduction (%)','FontWeight','bold')
title('Hourly CO_2 Mitigation (%) — Hybrid vs Grid Baseline','FontWeight','bold')
ylim([0 max(CO2_red_pct)*1.3])
grid on

figure  % Energy Security Index
area(time, ESI_pct','FaceColor',[0.26 0.58 0.95],'FaceAlpha',0.35, ...
    'EdgeColor',[0.10 0.35 0.75],'LineWidth',1.5)
hold on
plot(time, ESI_pct,'bo-','LineWidth',2,'MarkerSize',6,'MarkerFaceColor','b')
yline(mean(ESI_pct),'r--','LineWidth',2, ...
    'Label',sprintf('Avg ESI = %.1f%%', mean(ESI_pct)))
xlabel('Time (Hour)','FontWeight','bold')
ylabel('Energy Security Index (%)','FontWeight','bold')
title('Hourly Energy Security Index — RE Fraction of Industrial Load','FontWeight','bold')
ylim([0 115])
grid on

figure  % 3-panel summary
subplot(3,1,1)
plot(time, cost_saved_ph,'g-o','LineWidth',2,'MarkerSize',5,'MarkerFaceColor','g')
ylabel('Cost Saved ($/h)','FontWeight','bold')
title('Hourly Impact Summary: Cost | CO_2 | Energy Security','FontWeight','bold')
grid on
subplot(3,1,2)
plot(time, CO2_saved_ph,'r-s','LineWidth',2,'MarkerSize',5,'MarkerFaceColor','r')
ylabel('CO_2 Saved (kg/h)','FontWeight','bold')
grid on
subplot(3,1,3)
plot(time, ESI_pct,'b-^','LineWidth',2,'MarkerSize',5,'MarkerFaceColor','b')
ylabel('ESI (%)','FontWeight','bold')
xlabel('Time (Hour)','FontWeight','bold')
grid on

figure  % Daily energy mix pie
pie_vals = [sum(x1_opt), sum(x2_opt), sum(x3_opt), sum(x4_opt)];
pie_lbls = {sprintf('Solar ORC\n%.0f kWh',pie_vals(1)), ...
            sprintf('Wind\n%.0f kWh',pie_vals(2)), ...
            sprintf('H_2 FC\n%.0f kWh',pie_vals(3)), ...
            sprintf('Grid\n%.0f kWh',pie_vals(4))};
pie(pie_vals, pie_lbls)
colormap([0.95 0.77 0.05; 0.18 0.55 0.34; 0.08 0.40 0.78; 0.70 0.70 0.70])
title('Daily Energy Mix — LP Optimal Dispatch','FontWeight','bold')


%% =========================================================
%% SAVE FULL RESULTS TO EXCEL
%% =========================================================
results_full = table(time, load_demand', ...
    solar_electric', windPower', power_from_H2', ...
    x1_opt', x2_opt', x3_opt', x4_opt', dispatch_cost', ...
    baseline_cost_ph', hybrid_cost_ph', cost_saved_ph', cost_red_pct', ...
    baseline_CO2_ph', hybrid_CO2_ph', CO2_saved_ph', CO2_red_pct', ESI_pct', ...
    'VariableNames',{ ...
        'Hour','Load_Demand_kW', ...
        'Solar_Electric_kWe','Wind_kWe','H2_FC_Available_kWe', ...
        'Solar_Dispatched_kWe','Wind_Dispatched_kWe','H2_Dispatched_kWe','Grid_Import_kWe', ...
        'Dispatch_Cost_USD_h', ...
        'Baseline_Cost_USD_h','Hybrid_Cost_USD_h','Cost_Saved_USD_h','Cost_Reduction_pct', ...
        'Baseline_CO2_kg_h','Hybrid_CO2_kg_h','CO2_Saved_kg_h','CO2_Reduction_pct', ...
        'Energy_Security_Index_pct'});
writetable(results_full,'Hybrid_MOO_Impact_Analysis.xlsx');
disp('Full results saved to Hybrid_MOO_Impact_Analysis.xlsx')


%% =========================================================
%% FUNCTIONS
%% =========================================================

%% Solar CSP — Heat Output (kWth)
function solar_thermal = solar_csp_thermal(DNI)
    A_dish    = 80;       % Dish aperture area (m^2)
    eta_solar = 0.75;     % Optical + receiver efficiency
    solar_thermal = DNI .* A_dish .* eta_solar / 1000;   % kWth
end

%% Thermal Storage Model (molten salt)
function [thermal_storage, storage_capacity] = thermal_storage_model(solar_thermal)
    m  = 2000;    % Molten-salt mass (kg)
    Cp = 1.5;     % Specific heat (kJ/kg·K)
    Th = 800;     % Maximum temperature (K)
    Tc = 300;     % Minimum temperature (K)
    storage_capacity = m * Cp * (Th - Tc) / 3600;   % kWh_th
    thermal_storage  = zeros(1, length(solar_thermal));
    for t = 2:length(solar_thermal)
        thermal_storage(t) = thermal_storage(t-1) + solar_thermal(t);
        if thermal_storage(t) > storage_capacity
            thermal_storage(t) = storage_capacity;
        end
    end
end

%% Wind Turbine Model (horizontal axis)
function wind_power = wind_turbine_model(wind_speed)
    rho = 1.225;           % Air density at sea level (kg/m^3)
    R   = 20;              % Rotor radius (m)
    A   = pi * R^2;        % Swept area (m^2)
    Cp  = 0.40;            % Power coefficient (practical Betz limit)
    wind_power = 0.5 * rho * A .* (wind_speed.^3) .* Cp / 1000;   % kWe
end

%% MOO Scalar Objective (weighted sum, normalized)
function F = moo_objective(x, P_sol, P_win, P_H2, demand, grid_cap, ...
                            c_s, c_w, c_h, c_g, ef_s, ef_w, ef_h, ef_g, ...
                            w1, w2, w3, ref_cost_day, ref_CO2_day)
    P_s = x(1) * P_sol;
    P_w = x(2) * P_win;
    P_h = x(3) * P_H2;
    P_g = min(max(0, demand - P_s - P_w - P_h), grid_cap);

    cost = c_s*P_s + c_w*P_w + c_h*P_h + c_g*P_g;
    CO2  = ef_s*P_s + ef_w*P_w + ef_h*P_h + ef_g*P_g;
    ESI  = (P_s + P_w + P_h) / max(demand, 1);

    % Normalize per-hour using daily reference / 24
    ref_c = max(ref_cost_day/24, 1);
    ref_e = max(ref_CO2_day/24,  1);
    F = w1*(cost/ref_c) + w2*(CO2/ref_e) - w3*ESI;
end

%% MOO Nonlinear Constraint: total supply >= demand
function [c, ceq] = moo_constraints(x, P_sol, P_win, P_H2, demand, grid_cap)
    P_s = x(1)*P_sol;
    P_w = x(2)*P_win;
    P_h = x(3)*P_H2;
    P_g = min(max(0, demand - P_s - P_w - P_h), grid_cap);
    c   = demand - (P_s + P_w + P_h + P_g);   % must satisfy c <= 0
    ceq = [];
end