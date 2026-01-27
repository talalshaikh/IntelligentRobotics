function rss = path_loss_model(positions, anchor_positions, cfg)
% PATH_LOSS_MODEL Compute RSS values using log-distance path loss model
%
% The log-distance path loss model:
%   RSS = RSS_0 - 10*n*log10(d/d_0) + noise
%
% Inputs:
%   positions        - DxN matrix of positions (D=2 or 3, N=num samples)
%   anchor_positions - MxD matrix of anchor positions (M=num anchors)
%   cfg              - Configuration struct with:
%                      .path_loss_exponent (n)
%                      .reference_distance (d_0)
%                      .reference_rss (RSS_0)
%                      .noise_std (standard deviation of noise)
%
% Outputs:
%   rss - MxN matrix of RSS values (one row per anchor)

    [D, N] = size(positions);
    M = size(anchor_positions, 1);

    rss = zeros(M, N);

    for i = 1:M
        % Compute distance from each position to anchor i
        anchor = anchor_positions(i, :)';  % Dx1

        % Euclidean distance
        diff = positions - anchor;  % DxN
        distances = sqrt(sum(diff.^2, 1));  % 1xN

        % Avoid log(0) for positions exactly at anchor
        distances = max(distances, 0.01);

        % Path loss model
        rss(i, :) = cfg.reference_rss - ...
            10 * cfg.path_loss_exponent * log10(distances / cfg.reference_distance);

        % Add noise
        rss(i, :) = rss(i, :) + cfg.noise_std * randn(1, N);
    end
end
