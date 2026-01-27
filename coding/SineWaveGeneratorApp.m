classdef SineWaveGeneratorApp < handle
    % SINEWAVEGENERATORAPP Interactive sine wave generator with real-time visualization
    %
    %   app = SineWaveGeneratorApp() launches an interactive GUI for exploring
    %   sine wave parameters with real-time visualization.
    %
    %   FEATURES:
    %   - Real-time slider updates with debouncing (30ms)
    %   - Bidirectional slider-editfield synchronization
    %   - Nyquist criterion validation
    %   - Downsampling for performance (10k points for live updates)
    %   - Export to workspace (full resolution)
    %   - Save plot (PNG/JPG/FIG)
    %   - Reset to defaults
    %
    %   IMPLEMENTATION NOTES:
    %   - Handle class for persistent state across callbacks
    %   - Time vector: (0:N-1)/fs for exact sampling rate
    %   - onCleanup pattern for robust flag management
    %   - Calculated axes limits with zoom respect
    %   - Educational mode: Warns about aliasing but allows it
    %
    %   USAGE:
    %   app = SineWaveGeneratorApp();        % Create and display app
    %   app = SineWaveGeneratorApp.run();    % Alternative static method
    %
    %   Developed through iterative review with Codex + Context7 verification

    properties (Access = public)
        UIFigure
        UIAxes

        % Wave parameter controls
        FrequencySlider
        FrequencyEditField
        AmplitudeSlider
        AmplitudeEditField
        PhaseSlider
        PhaseEditField

        % Sampling parameter controls
        DurationEditField
        SamplingFreqEditField
        NyquistLabel

        % Action controls
        AutoUpdateCheckBox
        GenerateButton
        ExportButton
        SavePlotButton
        ResetButton
    end

    properties (Access = private)
        % State variables
        PlotLine            % Handle to the main plot line
        UpdatePending       % Re-entrancy protection flag
        LastUpdateTime      % Timer for debouncing (tic handle)
        SuppressCallbacks   % Recursion protection for slider-editfield sync
        Defaults            % Default parameter struct
        MaxPlotPoints = 10000  % Downsample threshold for live preview
    end

    methods (Access = public)
        function app = SineWaveGeneratorApp()
            % Constructor - create UI and initialize

            % Create main figure
            app.UIFigure = uifigure('Name', 'Sine Wave Generator', ...
                                   'Position', [100, 100, 800, 700], ...
                                   'CloseRequestFcn', @app.closeFigure);

            % Initialize default parameters
            app.Defaults = struct('Frequency', 5, 'Amplitude', 1, 'Phase', 0, ...
                                 'Duration', 2, 'Fs', 1000);

            % Initialize state variables
            app.UpdatePending = false;
            app.SuppressCallbacks = false;
            app.LastUpdateTime = tic;

            % Create all UI components
            app.createComponents();

            % Apply defaults and generate initial plot
            app.applyDefaults();
            app.updateWaveform(false);
        end
    end

    methods (Static)
        function app = run()
            % Static factory method for convenience
            % Usage: app = SineWaveGeneratorApp.run();
            app = SineWaveGeneratorApp();
        end
    end

    methods (Access = private)
        function createComponents(app)
            %% Main Axes (60% height at top)
            app.UIAxes = uiaxes(app.UIFigure, ...
                'Position', [50, 400, 700, 270], ...
                'XGrid', 'on', 'YGrid', 'on');
            xlabel(app.UIAxes, 'Time (seconds)');
            ylabel(app.UIAxes, 'Amplitude');
            title(app.UIAxes, 'Sine Wave');

            %% Wave Parameters Panel
            wavePanel = uipanel(app.UIFigure, ...
                'Title', 'Wave Parameters', ...
                'Position', [50, 250, 700, 130], ...
                'FontWeight', 'bold');

            % Frequency controls
            uilabel(wavePanel, 'Position', [10, 85, 100, 22], 'Text', 'Frequency (Hz):');
            app.FrequencySlider = uislider(wavePanel, ...
                'Position', [120, 95, 350, 3], ...
                'Limits', [0.1, 100], 'Value', 5, ...
                'ValueChangingFcn', @app.frequencySliderChanging);
            app.FrequencyEditField = uieditfield(wavePanel, 'numeric', ...
                'Position', [490, 85, 80, 22], ...
                'Value', 5, 'Limits', [0.1, 100], ...
                'ValueChangedFcn', @app.frequencyEditFieldChanged);
            uilabel(wavePanel, 'Position', [580, 85, 30, 22], 'Text', 'Hz');

            % Amplitude controls
            uilabel(wavePanel, 'Position', [10, 50, 100, 22], 'Text', 'Amplitude:');
            app.AmplitudeSlider = uislider(wavePanel, ...
                'Position', [120, 60, 350, 3], ...
                'Limits', [0.1, 10], 'Value', 1, ...
                'ValueChangingFcn', @app.amplitudeSliderChanging);
            app.AmplitudeEditField = uieditfield(wavePanel, 'numeric', ...
                'Position', [490, 50, 80, 22], ...
                'Value', 1, 'Limits', [0.1, 10], ...
                'ValueChangedFcn', @app.amplitudeEditFieldChanged);

            % Phase controls
            uilabel(wavePanel, 'Position', [10, 15, 100, 22], 'Text', 'Phase (rad):');
            app.PhaseSlider = uislider(wavePanel, ...
                'Position', [120, 25, 350, 3], ...
                'Limits', [0, 2*pi], 'Value', 0, ...
                'ValueChangingFcn', @app.phaseSliderChanging);
            app.PhaseEditField = uieditfield(wavePanel, 'numeric', ...
                'Position', [490, 15, 80, 22], ...
                'Value', 0, 'Limits', [0, 2*pi], ...
                'ValueChangedFcn', @app.phaseEditFieldChanged);
            uilabel(wavePanel, 'Position', [580, 15, 30, 22], 'Text', 'rad');

            %% Sampling Parameters Panel
            samplingPanel = uipanel(app.UIFigure, ...
                'Title', 'Sampling Parameters', ...
                'Position', [50, 130, 700, 100], ...
                'FontWeight', 'bold');

            % Duration
            uilabel(samplingPanel, 'Position', [10, 50, 150, 22], 'Text', 'Duration (s):');
            app.DurationEditField = uieditfield(samplingPanel, 'numeric', ...
                'Position', [170, 50, 100, 22], ...
                'Value', 2, 'Limits', [0.1, 10], ...
                'ValueChangedFcn', @app.durationEditFieldChanged);

            % Sampling Frequency
            uilabel(samplingPanel, 'Position', [350, 50, 180, 22], 'Text', 'Sampling Frequency (Hz):');
            app.SamplingFreqEditField = uieditfield(samplingPanel, 'numeric', ...
                'Position', [540, 50, 100, 22], ...
                'Value', 1000, 'Limits', [100, 10000], ...
                'ValueChangedFcn', @app.samplingFreqEditFieldChanged);

            % Nyquist Status Label
            app.NyquistLabel = uilabel(samplingPanel, ...
                'Position', [10, 15, 680, 22], ...
                'Text', 'Nyquist criterion: Not checked', ...
                'FontColor', [0, 0, 0]);

            %% Actions Panel
            actionsPanel = uipanel(app.UIFigure, ...
                'Title', 'Actions', ...
                'Position', [50, 20, 700, 90], ...
                'FontWeight', 'bold');

            % Auto-update checkbox
            app.AutoUpdateCheckBox = uicheckbox(actionsPanel, ...
                'Position', [10, 45, 200, 22], ...
                'Text', 'Auto-update on change', ...
                'Value', true, ...
                'ValueChangedFcn', @app.autoUpdateCheckBoxChanged);

            % Buttons
            app.GenerateButton = uibutton(actionsPanel, ...
                'Position', [10, 10, 120, 30], ...
                'Text', 'Generate Wave', ...
                'BackgroundColor', [0.3, 0.5, 0.9], ...
                'FontColor', [1, 1, 1], ...
                'ButtonPushedFcn', @app.generateButtonPushed);

            app.ExportButton = uibutton(actionsPanel, ...
                'Position', [150, 10, 150, 30], ...
                'Text', 'Export to Workspace', ...
                'ButtonPushedFcn', @app.exportButtonPushed);

            app.SavePlotButton = uibutton(actionsPanel, ...
                'Position', [320, 10, 120, 30], ...
                'Text', 'Save Plot', ...
                'ButtonPushedFcn', @app.savePlotButtonPushed);

            app.ResetButton = uibutton(actionsPanel, ...
                'Position', [460, 10, 120, 30], ...
                'Text', 'Reset', ...
                'ButtonPushedFcn', @app.resetButtonPushed);
        end

        %% Core Update Function
        function updateWaveform(app, useDownsampling)
            % Prevent re-entrant updates
            if app.UpdatePending
                return;
            end
            app.UpdatePending = true;
            cleanup = onCleanup(@() app.setUpdatePendingFalse());

            % Get parameter values
            freq = app.FrequencyEditField.Value;
            amp = app.AmplitudeEditField.Value;
            phase = app.PhaseEditField.Value;
            duration = app.DurationEditField.Value;
            fs = app.SamplingFreqEditField.Value;

            % Validate inputs
            if ~isfinite(freq) || freq <= 0 || ...
               ~isfinite(amp) || amp <= 0 || ...
               ~isfinite(phase) || ...
               ~isfinite(duration) || duration <= 0 || ...
               ~isfinite(fs) || fs <= 0
                uialert(app.UIFigure, 'All parameters must be positive finite numbers', ...
                        'Invalid Input');
                return;
            end

            % Compute sample count and validate
            N = round(fs * duration);
            if N < 2
                app.NyquistLabel.Text = '⚠ Duration too short for current sampling rate';
                app.NyquistLabel.FontColor = [0.85, 0.2, 0.2];
                return;
            end

            % Check Nyquist criterion BEFORE generation
            if fs <= 2 * freq
                app.NyquistLabel.Text = sprintf(...
                    '⚠ Aliasing will occur! (fs=%.1f Hz, f=%.1f Hz, need fs > %.1f Hz)', ...
                    fs, freq, 2*freq);
                app.NyquistLabel.FontColor = [0.85, 0.2, 0.2];
            else
                app.NyquistLabel.Text = sprintf(...
                    '✓ Nyquist criterion satisfied (fs=%.1f Hz > 2×%.1f Hz)', fs, freq);
                app.NyquistLabel.FontColor = [0, 0.6, 0];
            end

            % Generate waveform with FIXED time vector (0:N-1)/fs
            t = (0:N-1) / fs;
            y = amp * sin(2 * pi * freq * t + phase);

            % Downsample for preview if needed
            if useDownsampling && N > app.MaxPlotPoints
                idx = unique(round(linspace(1, N, app.MaxPlotPoints)));
                tPlot = t(idx);
                yPlot = y(idx);
            else
                tPlot = t;
                yPlot = y;
            end

            % Update plot
            try
                if isempty(app.PlotLine) || ~isvalid(app.PlotLine)
                    app.PlotLine = plot(app.UIAxes, tPlot, yPlot, 'b-', 'LineWidth', 2);
                    grid(app.UIAxes, 'on');
                else
                    app.PlotLine.XData = tPlot;
                    app.PlotLine.YData = yPlot;
                end

                % Update axes limits only if not in manual zoom mode (Codex feedback)
                if strcmp(app.UIAxes.YLimMode, 'auto')
                    app.UIAxes.YLim = [-1.1 * amp, 1.1 * amp];
                end
                if strcmp(app.UIAxes.XLimMode, 'auto')
                    app.UIAxes.XLim = [0, duration];
                end

                % Update title
                title(app.UIAxes, sprintf(...
                    'Sine Wave: f=%.2f Hz, A=%.2f, φ=%.3f rad (N=%d samples)', ...
                    freq, amp, phase, N));
            catch ME
                uialert(app.UIFigure, ME.message, 'Plot Update Error');
            end
        end

        %% Helper Functions
        function applyDefaults(app)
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

        function setUpdatePendingFalse(app)
            % Helper for onCleanup - proper handle class pattern
            app.UpdatePending = false;
        end

        function setSuppressCallbacksFalse(app)
            % Helper for onCleanup - proper handle class pattern
            app.SuppressCallbacks = false;
        end

        %% Slider Callbacks (ValueChangingFcn)
        function frequencySliderChanging(app, src, event)
            % Debounce: skip if too soon since last update
            if toc(app.LastUpdateTime) < 0.03
                return;
            end
            app.LastUpdateTime = tic;

            % Sync to editfield
            app.FrequencyEditField.Value = event.Value;

            % Update plot if auto-update enabled (with downsampling)
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(true);
            end
        end

        function amplitudeSliderChanging(app, src, event)
            % Debounce
            if toc(app.LastUpdateTime) < 0.03
                return;
            end
            app.LastUpdateTime = tic;

            % Sync to editfield
            app.AmplitudeEditField.Value = event.Value;

            % Update plot if auto-update enabled (with downsampling)
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(true);
            end
        end

        function phaseSliderChanging(app, src, event)
            % Debounce
            if toc(app.LastUpdateTime) < 0.03
                return;
            end
            app.LastUpdateTime = tic;

            % Sync to editfield
            app.PhaseEditField.Value = event.Value;

            % Update plot if auto-update enabled (with downsampling)
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(true);
            end
        end

        %% Edit Field Callbacks (ValueChangedFcn)
        function frequencyEditFieldChanged(app, src, event)
            % Recursion protection
            if app.SuppressCallbacks
                return;
            end
            app.SuppressCallbacks = true;
            cleanup = onCleanup(@() app.setSuppressCallbacksFalse());

            % Sync back to slider
            app.FrequencySlider.Value = app.FrequencyEditField.Value;

            % Update plot if auto-update enabled (full resolution)
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(false);
            end
        end

        function amplitudeEditFieldChanged(app, src, event)
            % Recursion protection
            if app.SuppressCallbacks
                return;
            end
            app.SuppressCallbacks = true;
            cleanup = onCleanup(@() app.setSuppressCallbacksFalse());

            % Sync back to slider
            app.AmplitudeSlider.Value = app.AmplitudeEditField.Value;

            % Update plot if auto-update enabled (full resolution)
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(false);
            end
        end

        function phaseEditFieldChanged(app, src, event)
            % Recursion protection
            if app.SuppressCallbacks
                return;
            end
            app.SuppressCallbacks = true;
            cleanup = onCleanup(@() app.setSuppressCallbacksFalse());

            % Sync back to slider
            app.PhaseSlider.Value = app.PhaseEditField.Value;

            % Update plot if auto-update enabled (full resolution)
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(false);
            end
        end

        function durationEditFieldChanged(app, src, event)
            % No slider to sync, just update plot if auto-update enabled
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(false);
            end
        end

        function samplingFreqEditFieldChanged(app, src, event)
            % No slider to sync, just update plot if auto-update enabled
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(false);
            end
        end

        %% Button Callbacks
        function generateButtonPushed(app, src, event)
            % Always generate full resolution when button is clicked
            app.updateWaveform(false);
        end

        function exportButtonPushed(app, src, event)
            % Export full-resolution data to base workspace

            % Get current parameters
            freq = app.FrequencyEditField.Value;
            amp = app.AmplitudeEditField.Value;
            phase = app.PhaseEditField.Value;
            duration = app.DurationEditField.Value;
            fs = app.SamplingFreqEditField.Value;

            % Generate full-resolution waveform
            N = round(fs * duration);
            if N < 2
                uialert(app.UIFigure, 'Duration too short for current sampling rate', ...
                        'Export Error');
                return;
            end

            t = (0:N-1) / fs;
            y = amp * sin(2 * pi * freq * t + phase);

            % Create parameter struct
            params = struct('frequency', freq, 'amplitude', amp, 'phase', phase, ...
                           'duration', duration, 'samplingFreq', fs, 'numSamples', N);

            % Export to base workspace
            assignin('base', 't', t);
            assignin('base', 'y', y);
            assignin('base', 'sineParams', params);

            % Confirmation
            uialert(app.UIFigure, ...
                   sprintf('Exported %d samples:\n• t (time vector)\n• y (waveform)\n• sineParams (parameters)', N), ...
                   'Export Successful', 'Icon', 'success');
        end

        function savePlotButtonPushed(app, src, event)
            % Save current plot to file

            [file, path] = uiputfile(...
                {'*.png', 'PNG Image'; '*.jpg', 'JPEG Image'; '*.fig', 'MATLAB Figure'}, ...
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

                % Confirmation
                uialert(app.UIFigure, ['Plot saved to: ' newline fullPath], ...
                       'Save Successful', 'Icon', 'success');
            catch ME
                uialert(app.UIFigure, ['Error saving plot: ' newline ME.message], ...
                       'Save Error', 'Icon', 'error');
            end
        end

        function resetButtonPushed(app, src, event)
            % Reset all parameters to default values
            app.applyDefaults();
            app.updateWaveform(false);
            app.NyquistLabel.Text = 'Parameters reset to defaults';
            app.NyquistLabel.FontColor = [0, 0, 0];
        end

        %% Checkbox Callback
        function autoUpdateCheckBoxChanged(app, src, event)
            % Toggle auto-update mode
            if app.AutoUpdateCheckBox.Value
                app.updateWaveform(false);
            end
        end

        %% Close Function
        function closeFigure(app, src, event)
            % Clean up on close
            delete(app.UIFigure);
        end
    end
end
