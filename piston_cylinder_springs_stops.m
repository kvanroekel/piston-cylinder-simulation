function piston_cylinder_springs_stops
% CLOSED-SYSTEM PISTON-CYLINDER LAB WITH OPTIONAL SPRINGS AND LOWER STOPS
clc; close all;

% Physical constants and numerical time step
R = 287;                   % Air gas constant (J/kg-K)
cv = 718;                  % Air specific heat (J/kg-K)
Patm = 101325;             % Atmospheric pressure (Pa)
Area = 0.010;              % Piston face area (m^2)
Vdead = 0.002;             % Geometric dead volume below x = 0 (m^3)
xLowerStop = 0.5;          % Lower-stop position (m)
xMax = 2.5;                % Maximum piston travel (m)
Vmin = Vdead + Area*xLowerStop;
Vmax = Vdead + Area*xMax;
mechanicsEnabled = true;   % Springs and lower stop can be toggled together

% Spring positions and stiffnesses
xSpring1 = 1.5;
xSpring2 = 2;
kSpring1 = 120;
kSpring2 = 180;
dt = 0.005;
stepsPerFrame = 10;

% Approximate ideal-gas properties near room temperature
gasNames = {'Air','Nitrogen','Helium','Carbon dioxide'};
gasR = [287.0, 296.8, 2077.1, 188.9];
gasCv = [718.0, 743.0, 3117.6, 657.0];
gasMolarMass = [0.02897, 0.028014, 0.0040026, 0.04401];
Mair = 0.02897;
moleculeBaseSpeed = 2.5;
moleculeTempExponent = 1.5;

% Main window
fig = figure('Name','Piston-Cylinder Lab: Optional Springs and Stops', ...
    'NumberTitle','off','Color',[1 1 1],'Position',[35 35 1450 900], ...
    'MenuBar','none','ToolBar','none','CloseRequestFcn',@closeApp);
set(findall(fig,'-property','FontName'),'FontName','Georgia');
set(groot,'defaultUicontrolFontName','Georgia');
set(groot,'defaultAxesFontName','Georgia');
set(groot,'defaultTextFontName','Georgia');
uicontrol(fig,'Style','text','String','CLOSED-SYSTEM PISTON–CYLINDER VIRTUAL LAB', ...
    'Units','normalized','Position',[.02 .94 .78 .045],'FontSize',18, ...
    'FontWeight','bold','BackgroundColor',get(fig,'Color'),'HorizontalAlignment','left');
uicontrol(fig,'Style','pushbutton','String','HELP / HOW TO USE', ...
    'Units','normalized','Position',[.82 .94 .16 .043],'FontSize',9, ...
    'FontWeight','bold','Callback',@showHelp);

% Left control panel
panel = uipanel(fig,'Title','Controls and Mission','FontSize',12, ...
    'Units','normalized','Position',[.015 .015 .235 .91]);
addText(panel,'Gas type',[.06 .93 .28 .045],10,'bold');
gasMenu = uicontrol(panel,'Style','popupmenu','String',gasNames,'Value',1, ...
    'Units','normalized','Position',[.36 .93 .56 .045],'FontSize',10, ...
    'Callback',@gasChanged);

P0Box = addField(panel,'Initial pressure (kPa)','120',[.06 .84 .88 .045]);
T0Box = addField(panel,'Initial temperature (K)','300',[.06 .77 .88 .045]);
V0Box = addField(panel,'Initial volume (m^3)','0.015',[.06 .70 .88 .045]);
loadBox = addField(panel,'External load (kg)','14.05',[.06 .63 .88 .045]);
pistonMassBox = addField(panel,'Piston mass (kg)','5',[.06 .56 .88 .045]);
frictionBox = addField(panel,'Viscous friction (N·s/m)','30',[.06 .49 .88 .045]);
heatBox = addField(panel,'Heating/cooling rate (W)','250',[.06 .42 .88 .045]);

springStopButton = uicontrol(panel,'Style','pushbutton','String','SPRING / STOP SETTINGS', ...
    'Units','normalized','Position',[.06 .36 .86 .045],'FontSize',9, ...
    'FontWeight','bold','Callback',@editSpringStopSettings);
mechanicsBox = uicontrol(panel,'Style','checkbox', ...
    'String','Enable springs and lower stops','Value',1,'Units','normalized', ...
    'Position',[.06 .315 .86 .04],'FontSize',9, ...
    'BackgroundColor',get(panel,'BackgroundColor'),'Callback',@mechanicsChanged);

addText(panel,'MISSION TARGET',[.06 .28 .88 .03],10,'bold');
targetType = uicontrol(panel,'Style','popupmenu','String', ...
    {'Temperature >= (K)','Temperature <= (K)','Pressure >= (kPa)', ...
     'Pressure <= (kPa)','Volume >= (m^3)','Volume <= (m^3)'}, ...
    'Value',1,'Units','normalized','Position',[.06 .225 .65 .05], ...
    'FontSize',10,'Callback',@targetChanged);
targetBox = uicontrol(panel,'Style','edit','String','500','Units','normalized', ...
    'Position',[.74 .225 .18 .05],'FontSize',10);

uicontrol(panel,'Style','pushbutton','String','HEAT','Units','normalized', ...
    'Position',[.06 .16 .27 .055],'FontSize',10,'FontWeight','bold', ...
    'BackgroundColor',[1.0 .78 .54],'Callback',@(s,e)setMode('Heat'));
uicontrol(panel,'Style','pushbutton','String','COOL','Units','normalized', ...
    'Position',[.365 .16 .27 .055],'FontSize',10,'FontWeight','bold', ...
    'BackgroundColor',[.65 .84 1.0],'Callback',@(s,e)setMode('Cool'));
uicontrol(panel,'Style','pushbutton','String','OFF','Units','normalized', ...
    'Position',[.67 .16 .25 .055],'FontSize',10,'FontWeight','bold', ...
    'Callback',@(s,e)setMode('Off'));

uicontrol(panel,'Style','pushbutton','String','START / RESUME', ...
    'Units','normalized','Position',[.06 .105 .42 .05],'FontSize',10, ...
    'FontWeight','bold','BackgroundColor',[.65 .88 .67], ...
    'Callback',@startSimulation);
uicontrol(panel,'Style','pushbutton','String','PAUSE','Units','normalized', ...
    'Position',[.53 .105 .39 .05],'FontSize',10,'FontWeight','bold', ...
    'BackgroundColor',[1.0 .88 .55],'Callback',@pauseSimulation);
uicontrol(panel,'Style','pushbutton','String','RESET','Units','normalized', ...
    'Position',[.06 .055 .86 .045],'FontSize',10,'FontWeight','bold', ...
    'Callback',@resetSimulation);
statusText = uicontrol(panel,'Style','text', ...
    'String','Paused. Choose Heat or Cool, then Start.', ...
    'Units','normalized','Position',[.06 .005 .88 .045],'FontSize',8, ...
    'FontWeight','bold','BackgroundColor',get(panel,'BackgroundColor'), ...
    'HorizontalAlignment','left','Max',2);

% Animation, live readout, and plots
axPiston = axes('Parent',fig,'Position',[.285 .58 .28 .32]);
axReadout = axes('Parent',fig,'Position',[.60 .63 .37 .32]);
axis(axReadout,'off');
axPT = axes('Parent',fig,'Position',[.30 .33 .30 .19]);
axTT = axes('Parent',fig,'Position',[.64 .33 .33 .19]);
axVT = axes('Parent',fig,'Position',[.30 .07 .30 .19]);
axPV = axes('Parent',fig,'Position',[.64 .07 .33 .19]);
allAxes = [axPiston axReadout axPT axTT axVT axPV];
for k = 1:numel(allAxes)
    disableDefaultInteractivity(allAxes(k));
end

% Run state and illustrative particle animation
S = struct();
mode = 'Off';
simTime = 0;
history = struct('t',[],'P',[],'T',[],'V',[]);
nMolecules = 45;
moleculePositions = zeros(nMolecules,2);
moleculeVelocities = zeros(nMolecules,2);
moleculeSpeedFactors = ones(nMolecules,1);
timerObj = timer('ExecutionMode','fixedSpacing','Period',0.05, ...
    'BusyMode','drop','TimerFcn',@advanceFrame);
resetSimulation([],[]);

    function h = addField(parent,label,value,pos)
        uicontrol(parent,'Style','text','String',label,'Units','normalized', ...
            'Position',[pos(1) pos(2)+.050 pos(3) .020],'FontSize',9, ...
            'BackgroundColor',get(parent,'BackgroundColor'), ...
            'HorizontalAlignment','left');
        h = uicontrol(parent,'Style','edit','String',value,'Units','normalized', ...
            'Position',pos,'FontSize',10,'BackgroundColor','white');
    end

    function addText(parent,str,pos,fontsize,weight)
        uicontrol(parent,'Style','text','String',str,'Units','normalized', ...
            'Position',pos,'FontSize',fontsize,'FontWeight',weight, ...
            'BackgroundColor',get(parent,'BackgroundColor'), ...
            'HorizontalAlignment','left','Max',2);
    end

    function showHelp(~,~)
        guide = {
            'PURPOSE AND HOW TO USE'
            'This simulation models a fixed mass of gas beneath a movable piston. '
            'Choose a gas and set the initial pressure, temperature, and volume, '
            'then set the load, piston mass, friction, and heating/cooling rate.'
            'Choose a mission target and threshold. Select Heat or Cool, then '
            'press Start / Resume. Pause holds the run; Reset returns to the '
            'selected initial conditions. The app stops automatically when the '
            'mission target is reached.'
            ''
            'OPTIONAL SPRINGS AND LOWER STOPS'
            'Check Enable springs and lower stops to include the two springs and '
            'the lower compression stop. Use Spring / Stop Settings to change '
            'spring stiffness or stop position. Uncheck the box for a standard '
            'piston-cylinder run without those added features. A small numerical '
            'minimum volume remains to prevent zero or negative gas volume.'
            ''
            'MODEL EQUATIONS'
            ''
            'Initial gas mass'
            '    m = (P0 * V0) / (R * T0)'
            ''
            'Gas pressure'
            '    P = (m * R * T) / V'
            ''
            'Internal energy and energy balance'
            '    U = m * cv * T'
            '    Delta U = Q - W'
            ''
            'Volume from piston position'
            '    V = Vdead + A * x'
            ''
            'Piston force balance'
            '    mp * a = A * (P - Patm) - (mload + mp) * g - c * v - Fspring'
            ''
            'Spring force after contact'
            '    Fspring = k1 * max(0, x - x1) + k2 * max(0, x - x2)'
            ''
            'REASONING AND INTERPRETATION'
            'Heating raises internal energy and usually expands the gas. Cooling '
            'removes energy and usually contracts it. Piston inertia can cause '
            'pressure and volume oscillations; viscous friction damps them. '
            'Greater load resists expansion. Engaged springs add resistance as '
            'the piston rises, while the lower stop limits compression.'
            ''
            'NUMERICAL DETAILS AND LIMITATIONS'
            'The model uses a fixed 0.005 s integration step. Pressure is '
            'calculated from the ideal-gas relation, and heat and boundary work '
            'update internal energy at each step. Properties are treated as '
            'constant, gas temperature is uniform, and the particle display is '
            'illustrative rather than a molecular calculation. The target check '
            'occurs at discrete steps, so a final value may slightly pass the '
            'requested threshold.'};
        helpFig = figure('Name','Piston-Cylinder Lab Guide','NumberTitle','off', ...
            'Color',[1 1 1],'MenuBar','none','ToolBar','none', ...
            'Position',[220 120 820 700],'Resize','on');
        helpText = sprintf('%s\n',guide{:});
        uicontrol(helpFig,'Style','edit','String',helpText,'Units','normalized', ...
            'Position',[.035 .035 .93 .93],'FontName','Georgia','FontSize',11, ...
            'HorizontalAlignment','left','Max',2,'Min',0,'Enable','inactive', ...
            'BackgroundColor','white');
    end

    function editSpringStopSettings(~,~)
        prompts = {'Spring 1 stiffness (N/m):', ...
                   'Spring 2 stiffness (N/m):', ...
                   'Lower stop position (m):'};
        defaults = {num2str(kSpring1), num2str(kSpring2), num2str(xLowerStop)};
        answer = inputdlg(prompts,'Spring and Stop Settings',[1 34],defaults);
        if isempty(answer), return; end
        newK1 = str2double(answer{1});
        newK2 = str2double(answer{2});
        newStop = str2double(answer{3});
        currentV0 = str2double(get(V0Box,'String'));
        [existingInputsOK,~] = readInputs();
        newVmin = Vdead + Area*newStop;
        valid = existingInputsOK && all(isfinite([newK1 newK2 newStop currentV0])) && ...
            newK1 > 0 && newK2 > 0 && newStop >= 0.05 && ...
            newStop < min(xSpring1,xSpring2) && currentV0 > newVmin && currentV0 < Vmax;
        if ~valid
            errordlg(sprintf(['Enter positive spring stiffnesses. The lower stop must be at least 0.05 m, below %.2f m, ', ...
                'and below the current initial piston position.'],min(xSpring1,xSpring2)), ...
                'Invalid spring/stop settings');
            return
        end
        kSpring1 = newK1;
        kSpring2 = newK2;
        xLowerStop = newStop;
        Vmin = newVmin;
        resetSimulation([],[]);
        set(statusText,'String','Spring stiffnesses and lower stop updated. Simulation reset.');
    end

    function mechanicsChanged(~,~)
        requestedState = logical(get(mechanicsBox,'Value'));
        if requestedState
            requestedV0 = str2double(get(V0Box,'String'));
            if ~isfinite(requestedV0) || requestedV0 <= Vmin
                set(mechanicsBox,'Value',0);
                errordlg('Enter a valid initial volume above the selected lower-stop volume before enabling springs and stops.', ...
                    'Initial volume too small');
                return
            end
        end
        mechanicsEnabled = requestedState;
        if mechanicsEnabled
            set(springStopButton,'Enable','on');
            resetSimulation([],[]);
            set(statusText,'String','Springs and lower stop enabled. Simulation reset.');
        else
            set(springStopButton,'Enable','off');
            resetSimulation([],[]);
            set(statusText,'String','Standard piston-cylinder selected. Springs and lower stop removed.');
        end
    end

    function targetChanged(~,~)
        choices = get(targetType,'String');
        switch choices{get(targetType,'Value')}
            case 'Temperature >= (K)', set(targetBox,'String','500');
            case 'Temperature <= (K)', set(targetBox,'String','100');
            case 'Pressure >= (kPa)', set(targetBox,'String','150');
            case 'Pressure <= (kPa)', set(targetBox,'String','100');
            case 'Volume >= (m^3)', set(targetBox,'String','0.025');
            otherwise, set(targetBox,'String','0.015');
        end
        drawReadout();
    end

    function [ok,values] = readInputs()
        values = struct();
        values.P0 = str2double(get(P0Box,'String'))*1000;
        values.T0 = str2double(get(T0Box,'String'));
        values.V0 = str2double(get(V0Box,'String'));
        values.loadKg = str2double(get(loadBox,'String'));
        values.pistonMass = str2double(get(pistonMassBox,'String'));
        values.friction = str2double(get(frictionBox,'String'));
        values.heatRate = str2double(get(heatBox,'String'));
        values.target = str2double(get(targetBox,'String'));
        gasIndex = get(gasMenu,'Value');
        values.gasName = gasNames{gasIndex};
        values.R = gasR(gasIndex);
        values.cv = gasCv(gasIndex);
        values.molarMass = gasMolarMass(gasIndex);
        if mechanicsEnabled
            minVolume = Vmin;
        else
            minVolume = Vdead + Area*0.05; % numerical safeguard only; no displayed stop
        end
        raw = [values.P0 values.T0 values.V0 values.loadKg values.pistonMass ...
            values.friction values.heatRate values.target];
        ok = all(isfinite(raw)) && values.P0>0 && values.T0>0 && ...
            values.V0>minVolume && values.V0<Vmax && values.loadKg>=0 && ...
            values.pistonMass>0 && values.friction>=0 && ...
            values.heatRate>0 && values.target>0;
    end

    function resetSimulation(~,~)
        if strcmp(get(timerObj,'Running'),'on'), stop(timerObj); end
        [ok,a] = readInputs();
        if ~ok
            set(statusText,'String','Check inputs: volume must be within the cylinder limits and other values valid.');
            return
        end
        R = a.R;
        cv = a.cv;
        gasMass = a.P0*a.V0/(R*a.T0);
        x0 = (a.V0-Vdead)/Area;
        initialU = gasMass*cv*a.T0;
        S = struct('m',gasMass,'U',initialU,'U0',initialU,'x',x0,'v',0, ...
            'V',a.V0,'T',a.T0,'P',a.P0,'Q',0,'W',0,'P0',a.P0, ...
            'T0',a.T0,'V0',a.V0,'gasName',a.gasName,'molarMass',a.molarMass);
        simTime = 0;
        history = struct('t',0,'P',a.P0,'T',a.T0,'V',a.V0);
        initializeMolecules();
        mode = 'Off';
        drawAll();
        set(statusText,'String','Reset complete. Select Heat or Cool, then Start.');
    end

    function gasChanged(~,~)
        resetSimulation([],[]);
        if isfield(S,'gasName')
            set(statusText,'String',sprintf('Gas set to %s. Simulation reset.',S.gasName));
        end
    end

    function setMode(newMode)
        mode = newMode;
        set(statusText,'String',['Mode: ' mode '. Press Start / Resume to run.']);
        drawReadout();
    end

    function startSimulation(~,~)
        [ok,~] = readInputs();
        if ~ok
            errordlg('Please correct the input values before starting.','Invalid input');
            return
        end
        if strcmp(mode,'Off')
            set(statusText,'String','Select Heat or Cool before starting.');
            return
        end
        if strcmp(get(timerObj,'Running'),'off'), start(timerObj); end
    end

    function pauseSimulation(~,~)
        if strcmp(get(timerObj,'Running'),'on'), stop(timerObj); end
        set(statusText,'String',sprintf('Paused at %.2f s. Resume or reset.',simTime));
    end

    function advanceFrame(~,~)
        if ~ishandle(fig), return; end
        [ok,a] = readInputs();
        if ~ok
            stop(timerObj);
            set(statusText,'String','Invalid live input. Correct values, then Start / Resume.');
            return
        end
        if strcmp(mode,'Heat')
            Qdot = a.heatRate;
        elseif strcmp(mode,'Cool')
            Qdot = -a.heatRate;
        else
            Qdot = 0;
        end
        Pexternal = Patm + (a.loadKg+a.pistonMass)*9.81/Area;
        if mechanicsEnabled, xMin = xLowerStop; else, xMin = 0.05; end

        for j = 1:stepsPerFrame
            Pnow = S.m*R*S.T/S.V;
            springForce = 0;
            if mechanicsEnabled
                springForce = kSpring1*max(0,S.x-xSpring1) + ...
                    kSpring2*max(0,S.x-xSpring2);
            end
            force = (Pnow-Pexternal)*Area - a.friction*S.v - springForce;
            accel = force/a.pistonMass;
            vNew = S.v + accel*dt;
            xNew = S.x + vNew*dt;
            if xNew < xMin, xNew = xMin; vNew = max(vNew,0); end
            if xNew > xMax, xNew = xMax; vNew = min(vNew,0); end
            Vnew = Vdead + Area*xNew;
            dV = Vnew-S.V;
            dW = Pnow*dV;
            Unew = S.U + Qdot*dt-dW;
            minU = S.m*cv*50;
            Unew = max(Unew,minU);
            S.U = Unew;
            S.T = Unew/(S.m*cv);
            S.P = S.m*R*S.T/Vnew;
            S.V = Vnew; S.x = xNew; S.v = vNew;
            S.Q = S.Q+Qdot*dt; S.W = S.W+dW;
            simTime = simTime+dt;
        end
        updateMolecules();
        history.t(end+1) = simTime;
        history.P(end+1) = S.P;
        history.T(end+1) = S.T;
        history.V(end+1) = S.V;
        drawAll();
        checkMission();
    end

    function checkMission()
        choices = get(targetType,'String');
        goalType = choices{get(targetType,'Value')};
        goal = str2double(get(targetBox,'String'));
        reached = false;
        if isfinite(goal)
            switch goalType
                case 'Temperature >= (K)', reached = S.T >= goal;
                case 'Temperature <= (K)', reached = S.T <= goal;
                case 'Pressure >= (kPa)', reached = S.P/1000 >= goal;
                case 'Pressure <= (kPa)', reached = S.P/1000 <= goal;
                case 'Volume >= (m^3)', reached = S.V >= goal;
                case 'Volume <= (m^3)', reached = S.V <= goal;
            end
        end
        if reached
            if strcmp(get(timerObj,'Running'),'on'), stop(timerObj); end
            set(statusText,'String',sprintf('MISSION COMPLETE: %s target reached at %.2f s.',goalType,simTime));
        else
            set(statusText,'String',sprintf('%s active | time %.2f s | Q = %.0f J | W = %.0f J',mode,simTime,S.Q,S.W));
        end
    end

    function drawAll()
        drawPiston(); drawReadout(); drawPlots();
        txt = findall(fig,'Type','text');
        if ~isempty(txt) && isprop(txt(1),'Interactions'), set(txt,'Interactions',[]); end
        drawnow limitrate;
    end

    function initializeMolecules()
        pistonY = 1.3 + 7.0*(S.x/xMax);
        xLow = 3.36; xHigh = 6.64; yLow = 1.22;
        yHigh = max(yLow+0.05,pistonY-0.14);
        moleculePositions(:,1) = xLow+(xHigh-xLow)*rand(nMolecules,1);
        moleculePositions(:,2) = yLow+(yHigh-yLow)*rand(nMolecules,1);
        moleculeSpeedFactors = 0.65+0.7*rand(nMolecules,1);
        angles = 2*pi*rand(nMolecules,1);
        speeds = moleculeBaseSpeed*(S.T/300)^moleculeTempExponent ...
            *sqrt(Mair/S.molarMass).*moleculeSpeedFactors;
        moleculeVelocities(:,1) = speeds.*cos(angles);
        moleculeVelocities(:,2) = speeds.*sin(angles);
    end

    function updateMolecules()
        pistonY = 1.3 + 7.0*(S.x/xMax);
        xLow = 3.36; xHigh = 6.64; yLow = 1.22;
        yHigh = max(yLow+0.05,pistonY-0.14);
        frameDt = stepsPerFrame*dt;
        speeds = moleculeBaseSpeed*(S.T/300)^moleculeTempExponent ...
            *sqrt(Mair/S.molarMass).*moleculeSpeedFactors;
        currentSpeeds = sqrt(sum(moleculeVelocities.^2,2));
        currentSpeeds(currentSpeeds<eps) = 1;
        moleculeVelocities = bsxfun(@times,moleculeVelocities,speeds./currentSpeeds);
        moleculePositions = moleculePositions+moleculeVelocities*frameDt;
        for q = 1:nMolecules
            if moleculePositions(q,1)<xLow
                moleculePositions(q,1)=2*xLow-moleculePositions(q,1);
                moleculeVelocities(q,1)=abs(moleculeVelocities(q,1));
            elseif moleculePositions(q,1)>xHigh
                moleculePositions(q,1)=2*xHigh-moleculePositions(q,1);
                moleculeVelocities(q,1)=-abs(moleculeVelocities(q,1));
            end
            if moleculePositions(q,2)<yLow
                moleculePositions(q,2)=2*yLow-moleculePositions(q,2);
                moleculeVelocities(q,2)=abs(moleculeVelocities(q,2));
            elseif moleculePositions(q,2)>yHigh
                moleculePositions(q,2)=yHigh;
                moleculeVelocities(q,2)=-abs(moleculeVelocities(q,2));
            end
        end
    end

    function drawPiston()
        cla(axPiston); hold(axPiston,'on');
        axis(axPiston,[0 10 0 10]); axis(axPiston,'off');
        plot(axPiston,[3.2 3.2],[1.1 8.7],'k-','LineWidth',2);
        plot(axPiston,[6.8 6.8],[1.1 8.7],'k-','LineWidth',2);
        plot(axPiston,[3.2 6.8],[1.1 1.1],'k-','LineWidth',2);
        pistonY = 1.3 + 7.0*(S.x/xMax);
        pistonY = min(8.35,max(1.4,pistonY));
        rectangle(axPiston,'Position',[3.25 1.1 3.50 pistonY-1.1], ...
            'FaceColor',[.75 .86 1.0],'EdgeColor','none');
        scatter(axPiston,moleculePositions(:,1),moleculePositions(:,2),18,'filled', ...
            'MarkerFaceColor',[0.05 .15 .45],'MarkerEdgeColor',[0.02 .05 .2]);
        rectangle(axPiston,'Position',[3.22 pistonY 3.56 .42], ...
            'FaceColor',[.45 .46 .49],'EdgeColor','k','LineWidth',1.3);
        plot(axPiston,[5 5],[pistonY+.42 pistonY+1.0],'k-','LineWidth',2);
        rectangle(axPiston,'Position',[4.2 pistonY+1.0 1.6 .75], ...
            'FaceColor',[1 .76 .44],'EdgeColor','k');

        if mechanicsEnabled
            % Short floating stop blocks wholly within the cylinder. Their top
            % surfaces align with the piston underside at the stop position.
            stopY = 1.3 + 7.0*(xLowerStop/xMax);
            stopHeight = 0.28;
            stopWidth = 0.30;
            rectangle(axPiston,'Position',[3.22 stopY-stopHeight stopWidth stopHeight], ...
                'FaceColor',[.35 .35 .38],'EdgeColor','k');
            rectangle(axPiston,'Position',[6.48 stopY-stopHeight stopWidth stopHeight], ...
                'FaceColor',[.35 .35 .38],'EdgeColor','k');

            springAnchorY = 8.72;
            spring1ContactY = 1.3+7.0*(xSpring1/xMax)+.42;
            spring2ContactY = 1.3+7.0*(xSpring2/xMax)+.42;
            if S.x>=xSpring1, spring1Bottom=pistonY+.42; else, spring1Bottom=spring1ContactY; end
            if S.x>=xSpring2, spring2Bottom=pistonY+.42; else, spring2Bottom=spring2ContactY; end
            drawSpring(axPiston,3.39,springAnchorY,spring1Bottom,[.85 .25 .15]);
            drawSpring(axPiston,6.61,springAnchorY,spring2Bottom,[.15 .45 .75]);
            text(axPiston,3.55,9.25,'Spring 1','HorizontalAlignment','center', ...
                'FontSize',8,'Color',[.7 .2 .1]);
            text(axPiston,6.45,9.25,'Spring 2','HorizontalAlignment','center', ...
                'FontSize',8,'Color',[.1 .3 .65]);
            title(axPiston,'Piston-Cylinder with Springs and Stops');
        else
            title(axPiston,'Standard Piston-Cylinder');
        end
        text(axPiston,5,2.1,'GAS','HorizontalAlignment','center', ...
            'FontWeight','bold','Color',[.15 .25 .5]);
        text(axPiston,5,pistonY+2.0,'Load / piston', ...
            'HorizontalAlignment','center','FontSize',9);
        hold(axPiston,'off');
    end

    function drawSpring(ax,xc,yTop,yBottom,color)
        nPoints = 15;
        ys = linspace(yTop,yBottom,nPoints);
        xs = xc*ones(size(ys));
        for q = 2:nPoints-1, xs(q)=xc+0.16*(-1)^q; end
        plot(ax,xs,ys,'-','Color',color,'LineWidth',1.5);
        plot(ax,[xc-.22 xc+.22],[yTop yTop],'-','Color',[.2 .2 .2],'LineWidth',1.3);
    end

    function state = springStatus(position,contactPosition)
        if position>=contactPosition, state='engaged'; else, state='clear'; end
    end

    function drawReadout()
        cla(axReadout); axis(axReadout,'off');
        forceLoad = (str2double(get(loadBox,'String')) + ...
            str2double(get(pistonMassBox,'String')))*9.81;
        if mechanicsEnabled
            springForceReadout = kSpring1*max(0,S.x-xSpring1) + ...
                kSpring2*max(0,S.x-xSpring2);
            mechLines = {sprintf('Lower stop: %.2f m (%.4f m^3)',xLowerStop,Vmin), ...
                sprintf('Spring force total: %.1f N',springForceReadout), ...
                sprintf('Spring contact: S1 %s | S2 %s', ...
                springStatus(S.x,xSpring1),springStatus(S.x,xSpring2))};
        else
            mechLines = {'Springs and lower stop: Disabled'};
        end
        values = [{'LIVE THERMODYNAMIC PROPERTIES', ...
            sprintf('Selected gas: %s',S.gasName), ...
            sprintf('Pressure: %.2f kPa',S.P/1000), ...
            sprintf('Temperature: %.2f K (%.1f °C)',S.T,S.T-273.15), ...
            sprintf('Volume: %.5f m^3',S.V), ...
            sprintf('Piston position: %.3f m',S.x), ...
            sprintf('Gas mass (fixed this run): %.4f kg',S.m), ...
            sprintf('Internal energy: %.1f J',S.U), ...
            sprintf('Heat transfer: %.1f J',S.Q), ...
            sprintf('Boundary work: %.1f J',S.W), ...
            sprintf('Energy balance residual: %.3g J',S.U-S.U0-S.Q+S.W), ...
            sprintf('External + piston weight: %.1f N',forceLoad)}, ...
            mechLines, {sprintf('Elapsed time: %.2f s | Heating mode: %s',simTime,mode)}];
        text(axReadout,.04,.94,strjoin(values,newline),'Units','normalized', ...
            'VerticalAlignment','top','FontSize',12,'Interpreter','none');
    end

    function drawPlots()
        cla(axPT); plot(axPT,history.t,history.P/1000,'b-','LineWidth',1.6); grid(axPT,'on');
        xlabel(axPT,'Time (s)'); ylabel(axPT,'Pressure (kPa)'); title(axPT,'Pressure vs. Time');
        cla(axTT); plot(axTT,history.t,history.T,'r-','LineWidth',1.6); grid(axTT,'on');
        xlabel(axTT,'Time (s)'); ylabel(axTT,'Temperature (K)'); title(axTT,'Temperature vs. Time');
        cla(axVT); plot(axVT,history.t,history.V,'g-','LineWidth',1.6); grid(axVT,'on');
        xlabel(axVT,'Time (s)'); ylabel(axVT,'Volume (m^3)'); title(axVT,'Volume vs. Time');
        cla(axPV); plot(axPV,history.V,history.P/1000,'m-','LineWidth',1.6); grid(axPV,'on');
        xlabel(axPV,'Volume (m^3)'); ylabel(axPV,'Pressure (kPa)'); title(axPV,'Pressure-Volume Diagram');
    end

    function closeApp(~,~)
        try
            if isvalid(timerObj), stop(timerObj); delete(timerObj); end
        catch
        end
        delete(fig);
    end
end
