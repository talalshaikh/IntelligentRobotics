% Generate and plot a sine wave
clear; clc;

% Parameters
fs = 1000;          % Sampling frequency (Hz)
t_duration = 2;     % Duration (seconds)
frequency = 5;      % Sine wave frequency (Hz)
amplitude = 1;      % Amplitude

% Time vector
t = 0:1/fs:t_duration;

% Generate sine wave
y = amplitude * sin(2 * pi * frequency * t);

% Plot the sine wave
figure;
plot(t, y, 'b-', 'LineWidth', 2);
xlabel('Time (seconds)');
ylabel('Amplitude');
title(['Sine Wave - Frequency: ' num2str(frequency) ' Hz']);
grid on;