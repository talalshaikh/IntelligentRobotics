% =========================================================================
% SINE WAVE GENERATOR APP - COMPLETE CALLBACK CODE
% =========================================================================
% This file contains all the callback code for SineWaveGeneratorApp.mlapp
%
% ITERATIVE REVIEW WITH CODEX + CONTEXT7 DOCUMENTATION:
% - Time vector: (0:N-1)/fs for exact sampling rate
% - Debouncing: 30ms threshold with tic/toc
% - Recursion protection: onCleanup pattern
% - Downsampling: 10k points for live updates
% - Validation: N >= 2, Nyquist warning
% - Reset: Default parameter struct
%
% Copy-paste each function into the appropriate callback in App Designer
% =========================================================================

%% ========== APP PROPERTIES ==========
% Add to: properties (Access = private)

properties (Access = private)
    PlotLine            % Handle to the main plot line
    UpdatePending       % Re-entrancy protection flag
    LastUpdateTime      % Timer for debouncing (tic handle)
    SuppressCallbacks   % Recursion protection for slider-editfield sync
    Defaults            % Default parameter struct
    MaxPlotPoints = 10000  % Downsample threshold for live preview
end


%% ========== STARTUP FUNCTION ==========
% Create by: Right-click app node → Add StartupFcn callback

function startupFcn(app)
    % Initialize default parameters
    app.Defaults = struct(...
        'Frequency', 5, ...
        'Amplitude', 1, ...
        'Phase', 0, ...
        'Duration', 2, ...
        'Fs', 1000);

    % Initialize timer for debouncing
    app.LastUpdateTime = tic;

    % Initialize flags
    app.UpdatePending = false;
    app.SuppressCallbacks = false;

    % Apply defaults and generate initial plot
    applyDefaults(app);
    updateWaveform(app, false);  % false = full resolution
end


%% ========== CORE UPDATE FUNCTION ==========
% This is a private method - add to "methods (Access = private)"

function updateWaveform(app, useDownsampling)
    % Prevent re-entrant updates
    if app.UpdatePending
        return;
    end
    app.UpdatePending = true;
    cleanup = onCleanup(@() setfield(app, 'UpdatePending', false)); %#ok<SFLD>

    % 1. Get parameter values from UI controls
    freq = app.FrequencyEditField.Value;
    amp = app.AmplitudeEditField.Value;
    phase = app.PhaseEditField.Value;
    duration = app.DurationEditField.Value;
    fs = app.SamplingFreqEditField.Value;

    % 2. Validate inputs (basic checks)
    if ~isfinite(freq) || freq <= 0 || ...
       ~isfinite(amp) || amp <= 0 || ...
       ~isfinite(phase) || ...
       ~isfinite(duration) || duration <= 0 || ...
       ~isfinite(fs) || fs <= 0
        uialert(app.UIFigure, 'All parameters must be positive finite numbers', 'Invalid Input');
        return;
    end

    % 3. Compute sample count and validate
    N = round(fs * duration);
    if N < 2
        app.NyquistLabel.Text = '⚠ Duration too short for current sampling rate';
        app.NyquistLabel.FontColor = [0.85, 0.2, 0.2];
        return;
    end

    % 4. Check Nyquist criterion BEFORE generation (educational warning)
    if fs <= 2 * freq
        app.NyquistLabel.Text = sprintf('⚠ Aliasing will occur! (fs=%.1f Hz, f=%.1f Hz, need fs > %.1f Hz)', ...
                                        fs, freq, 2*freq);
        app.NyquistLabel.FontColor = [0.85, 0.2, 0.2];
        % Continue anyway for educational value
    else
        app.NyquistLabel.Text = sprintf('✓ Nyquist criterion satisfied (fs=%.1f Hz > 2×%.1f Hz)', fs, freq);
        app.NyquistLabel.FontColor = [0, 0.6, 0];
    end

    % 5. Generate waveform with FIXED time vector (0:N-1)/fs
    t = (0:N-1) / fs;
    y = amp * sin(2 * pi * freq * t + phase);

    % 6. Downsample for preview if needed (live updates only)
    if useDownsampling && N > app.MaxPlotPoints
        % Use unique to avoid duplicate indices
        idx = unique(round(linspace(1, N, app.MaxPlotPoints)));
        tPlot = t(idx);
        yPlot = y(idx);
    else
        tPlot = t;
        yPlot = y;
    end

    % 7. Update plot
    try
        if isempty(app.PlotLine) || ~isvalid(app.PlotLine)
            % First plot - create new line object
            app.PlotLine = plot(app.UIAxes, tPlot, yPlot, 'b-', 'LineWidth', 2);
            xlabel(app.UIAxes, 'Time (seconds)');
            ylabel(app.UIAxes, 'Amplitude');
            grid(app.UIAxes, 'on');
        else
            % Update existing line (faster, maintains zoom)
            app.PlotLine.XData = tPlot;
            app.PlotLine.YData = yPlot;
        end

        % Update axes limits (calculated for stability)
        app.UIAxes.YLim = [-1.1 * amp, 1.1 * amp];
        app.UIAxes.XLim = [0, duration];

        % Update title with current parameters
        title(app.UIAxes, sprintf('Sine Wave: f=%.2f Hz, A=%.2f, φ=%.3f rad (N=%d samples)', ...
                                  freq, amp, phase, N));
    catch ME
        uialert(app.UIFigure, ME.message, 'Plot Update Error');
    end
end


%% ========== HELPER FUNCTIONS ==========

function applyDefaults(app)
    % Apply default parameter values to all controls
    d = app.Defaults;
    app.FrequencyEditField.Value = d.Frequency;
    app.FrequencySlider.Value = d.Frequency;
    app.AmplitudeEditField.Value = d.Amplitude;
    app.AmplitudeSlider.Value = d.Amplitude;
    app.PhaseEditField.Value = d.Phase;
    app.PhaseSlider.Value = d.Phase;
    app.DurationEditField.Value = d.Duration;
    app.SamplingFreqEditField.Value = d.Fs;
end


%% ========== SLIDER CALLBACKS (ValueChangingFcn) ==========
% Create by: Right-click slider → Add ValueChangingFcn callback

function FrequencySliderValueChanging(app, event)
    % Debounce: skip if too soon since last update
    if toc(app.LastUpdateTime) < 0.03
        return;
    end
    app.LastUpdateTime = tic;

    % Sync to editfield
    currentValue = event.Value;
    app.FrequencyEditField.Value = currentValue;

    % Update plot if auto-update enabled (with downsampling)
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, true);
    end
end

function AmplitudeSliderValueChanging(app, event)
    % Debounce
    if toc(app.LastUpdateTime) < 0.03
        return;
    end
    app.LastUpdateTime = tic;

    % Sync to editfield
    currentValue = event.Value;
    app.AmplitudeEditField.Value = currentValue;

    % Update plot if auto-update enabled (with downsampling)
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, true);
    end
end

function PhaseSliderValueChanging(app, event)
    % Debounce
    if toc(app.LastUpdateTime) < 0.03
        return;
    end
    app.LastUpdateTime = tic;

    % Sync to editfield
    currentValue = event.Value;
    app.PhaseEditField.Value = currentValue;

    % Update plot if auto-update enabled (with downsampling)
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, true);
    end
end


%% ========== EDIT FIELD CALLBACKS (ValueChangedFcn) ==========
% Create by: Right-click editfield → Add ValueChangedFcn callback

function FrequencyEditFieldValueChanged(app, event)
    % Recursion protection
    if app.SuppressCallbacks
        return;
    end
    app.SuppressCallbacks = true;
    cleanup = onCleanup(@() setfield(app, 'SuppressCallbacks', false)); %#ok<SFLD>

    % Sync back to slider
    newValue = app.FrequencyEditField.Value;
    app.FrequencySlider.Value = newValue;

    % Update plot if auto-update enabled (full resolution)
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, false);
    end
end

function AmplitudeEditFieldValueChanged(app, event)
    % Recursion protection
    if app.SuppressCallbacks
        return;
    end
    app.SuppressCallbacks = true;
    cleanup = onCleanup(@() setfield(app, 'SuppressCallbacks', false)); %#ok<SFLD>

    % Sync back to slider
    newValue = app.AmplitudeEditField.Value;
    app.AmplitudeSlider.Value = newValue;

    % Update plot if auto-update enabled (full resolution)
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, false);
    end
end

function PhaseEditFieldValueChanged(app, event)
    % Recursion protection
    if app.SuppressCallbacks
        return;
    end
    app.SuppressCallbacks = true;
    cleanup = onCleanup(@() setfield(app, 'SuppressCallbacks', false)); %#ok<SFLD>

    % Sync back to slider
    newValue = app.PhaseEditField.Value;
    app.PhaseSlider.Value = newValue;

    % Update plot if auto-update enabled (full resolution)
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, false);
    end
end

function DurationEditFieldValueChanged(app, event)
    % No slider to sync, just update plot if auto-update enabled
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, false);
    end
end

function SamplingFreqEditFieldValueChanged(app, event)
    % No slider to sync, just update plot if auto-update enabled
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, false);
    end
end


%% ========== BUTTON CALLBACKS (ButtonPushedFcn) ==========
% Create by: Right-click button → Add ButtonPushedFcn callback

function GenerateButtonPushed(app, event)
    % Always generate full resolution when button is clicked
    updateWaveform(app, false);
end

function ExportButtonPushed(app, event)
    % Export full-resolution data to base workspace
    % Regenerate from current parameters for accuracy

    % Get current parameters
    freq = app.FrequencyEditField.Value;
    amp = app.AmplitudeEditField.Value;
    phase = app.PhaseEditField.Value;
    duration = app.DurationEditField.Value;
    fs = app.SamplingFreqEditField.Value;

    % Generate full-resolution waveform
    N = round(fs * duration);
    if N < 2
        uialert(app.UIFigure, 'Duration too short for current sampling rate', 'Export Error');
        return;
    end

    t = (0:N-1) / fs;
    y = amp * sin(2 * pi * freq * t + phase);

    % Create parameter struct for export
    params = struct(...
        'frequency', freq, ...
        'amplitude', amp, ...
        'phase', phase, ...
        'duration', duration, ...
        'samplingFreq', fs, ...
        'numSamples', N);

    % Export to base workspace
    assignin('base', 't', t);
    assignin('base', 'y', y);
    assignin('base', 'sineParams', params);

    % Confirmation dialog
    uialert(app.UIFigure, ...
           sprintf('Exported %d samples:\n• t (time vector)\n• y (waveform)\n• sineParams (parameters)', N), ...
           'Export Successful', ...
           'Icon', 'success');
end

function SavePlotButtonPushed(app, event)
    % Save current plot to file

    % Prompt user for file name and format
    [file, path] = uiputfile(...
        {'*.png', 'PNG Image'; ...
         '*.jpg', 'JPEG Image'; ...
         '*.fig', 'MATLAB Figure'}, ...
        'Save Plot As');

    if file == 0
        return;  % User cancelled
    end

    fullPath = fullfile(path, file);
    [~, ~, ext] = fileparts(file);

    try
        if strcmp(ext, '.fig')
            % Save as MATLAB figure
            fig = figure('Visible', 'off');
            newAx = copyobj(app.UIAxes, fig);
            newAx.Position = [0.1, 0.1, 0.8, 0.8];
            savefig(fig, fullPath);
            close(fig);
        else
            % Save as image using exportgraphics
            exportgraphics(app.UIAxes, fullPath, 'Resolution', 300);
        end

        % Confirmation dialog
        uialert(app.UIFigure, ...
               ['Plot saved to: ' newline fullPath], ...
               'Save Successful', ...
               'Icon', 'success');
    catch ME
        uialert(app.UIFigure, ...
               ['Error saving plot: ' newline ME.message], ...
               'Save Error', ...
               'Icon', 'error');
    end
end

function ResetButtonPushed(app, event)
    % Reset all parameters to default values
    applyDefaults(app);
    updateWaveform(app, false);

    % Optional: confirmation
    app.NyquistLabel.Text = 'Parameters reset to defaults';
    app.NyquistLabel.FontColor = [0, 0, 0];
end


%% ========== CHECKBOX CALLBACK (ValueChangedFcn) ==========
% Create by: Right-click checkbox → Add ValueChangedFcn callback

function AutoUpdateCheckBoxValueChanged(app, event)
    % Toggle auto-update mode
    % No action needed - the slider and editfield callbacks check this value

    % Optional: If auto-update is turned ON and there are pending changes,
    % trigger an update
    if app.AutoUpdateCheckBox.Value
        updateWaveform(app, false);
    end
end


%% ========== USAGE NOTES ==========
%
% TO IMPLEMENT IN APP DESIGNER:
% 1. Create UI components as specified in Implementation Guide
% 2. Add properties section with the properties listed above
% 3. Right-click each component to add callbacks as indicated
% 4. Copy-paste the corresponding function code above
% 5. Copy the helper functions to "methods (Access = private)"
% 6. Save and run!
%
% KEY IMPROVEMENTS FROM CODEX + CONTEXT7 REVIEW:
% - Time vector: (0:N-1)/fs preserves exact sampling rate
% - Debouncing with 30ms threshold reduces computation load
% - onCleanup ensures flags are reset even if errors occur
% - Downsampling to 10k points for smooth live updates
% - Full resolution on commit and export
% - Comprehensive validation with educational warnings
% - Defaults struct for easy reset
%
% PERFORMANCE:
% - Live updates: ~30 FPS with downsampling
% - Full resolution: Limited only by MATLAB plotting
% - Re-entrancy protected: No overlapping updates
% - Recursion protected: No infinite callback loops
%
% =========================================================================
