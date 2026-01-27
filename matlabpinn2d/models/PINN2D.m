classdef PINN2D < BasePINN
% PINN2D Physics-Informed Neural Network for 2D Localization
%
% Uses RSS (Received Signal Strength) measurements from anchors
% to estimate 2D position with physics-informed constraints.

    properties
        input_size          % Number of anchor measurements
        anchor_positions    % Nx2 matrix of anchor positions
    end

    methods
        function obj = PINN2D(config)
            % Constructor
            obj@BasePINN(config);

            % Validate dimension
            assert(config.dimension == 2, 'PINN2D requires dimension = 2');

            obj.anchor_positions = config.anchor_positions;
            obj.input_size = config.num_anchors;  % One RSS per anchor

            % Build the network
            obj.build_network();
        end

        function loss_phys = physics_loss(obj, predictions, inputs, ~)
            % PHYSICS_LOSS Enforces path-loss physics constraints
            %
            % The path-loss model states:
            %   RSS = RSS_0 - 10*n*log10(d/d_0)
            %
            % Rearranged:
            %   d = d_0 * 10^((RSS_0 - RSS) / (10*n))
            %
            % Physics constraint: predicted distance should match
            % the distance derived from RSS measurements

            cfg = obj.config;

            % Extract predicted positions (2 x batch_size)
            pred_x = predictions(1, :);
            pred_y = predictions(2, :);

            loss_phys = dlarray(0, 'like', predictions);

            for i = 1:cfg.num_anchors
                % Anchor position
                ax = cfg.anchor_positions(i, 1);
                ay = cfg.anchor_positions(i, 2);

                % Predicted distance from position to anchor
                d_pred = sqrt((pred_x - ax).^2 + (pred_y - ay).^2);
                d_pred = max(d_pred, 0.1);  % Avoid log(0)

                % RSS measurement for this anchor
                rss_measured = inputs(i, :);

                % Distance implied by RSS (path-loss inversion)
                d_rss = cfg.reference_distance * ...
                    10.^((cfg.reference_rss - rss_measured) / (10 * cfg.path_loss_exponent));

                % Physics residual: predicted distance should match RSS-derived distance
                residual = (d_pred - d_rss) ./ d_rss;  % Normalized residual
                loss_phys = loss_phys + mean(residual.^2);
            end

            loss_phys = loss_phys / cfg.num_anchors;
        end

        function points = generate_collocation_points(obj, num_points)
            % GENERATE_COLLOCATION_POINTS Generate random points in domain
            % Used for enforcing physics at non-training locations

            bounds = obj.config.area_bounds;

            x = bounds(1,1) + (bounds(1,2) - bounds(1,1)) * rand(1, num_points);
            y = bounds(2,1) + (bounds(2,2) - bounds(2,1)) * rand(1, num_points);

            points = [x; y];
        end

        function visualize(obj, X_test, Y_test, predictions)
            % VISUALIZE Plot results for 2D localization

            figure('Position', [100, 100, 1200, 500]);

            % Subplot 1: True vs Predicted positions
            subplot(1, 2, 1);
            hold on;

            % Plot anchors
            scatter(obj.anchor_positions(:,1), obj.anchor_positions(:,2), ...
                200, 'r', '^', 'filled', 'DisplayName', 'Anchors');

            % Plot true positions
            scatter(Y_test(1,:), Y_test(2,:), 50, 'b', 'o', ...
                'DisplayName', 'True Positions');

            % Plot predicted positions
            scatter(predictions(1,:), predictions(2,:), 50, 'g', 'x', ...
                'DisplayName', 'Predicted Positions');

            % Draw error lines
            for i = 1:size(Y_test, 2)
                plot([Y_test(1,i), predictions(1,i)], ...
                     [Y_test(2,i), predictions(2,i)], 'k-', 'LineWidth', 0.5);
            end

            xlabel('X (m)');
            ylabel('Y (m)');
            title('2D Localization Results');
            legend('Location', 'best');
            axis equal;
            xlim(obj.config.area_bounds(1,:));
            ylim(obj.config.area_bounds(2,:));
            grid on;
            hold off;

            % Subplot 2: Error distribution
            subplot(1, 2, 2);
            errors = sqrt(sum((predictions - Y_test).^2, 1));
            histogram(errors, 20);
            xlabel('Position Error (m)');
            ylabel('Count');
            title(sprintf('Error Distribution (Mean: %.2f m, Std: %.2f m)', ...
                mean(errors), std(errors)));
            grid on;

            drawnow;
        end
    end
end
