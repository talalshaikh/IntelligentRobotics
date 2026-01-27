classdef PINN3D < BasePINN
% PINN3D Physics-Informed Neural Network for 3D Localization
%
% Extends PINN2D to handle 3D positioning with additional
% physics constraints for the vertical dimension.
%
% Key differences from 2D:
% - Three coordinate outputs (x, y, z)
% - Modified anchor geometry considerations
% - Optional altitude-dependent path loss adjustments

    properties
        input_size          % Number of anchor measurements
        anchor_positions    % Nx3 matrix of anchor positions
    end

    methods
        function obj = PINN3D(config)
            % Constructor
            obj@BasePINN(config);

            % Validate dimension
            assert(config.dimension == 3, 'PINN3D requires dimension = 3');
            assert(size(config.anchor_positions, 2) == 3, ...
                'Anchor positions must be Nx3 for 3D');

            obj.anchor_positions = config.anchor_positions;
            obj.input_size = config.num_anchors;

            % Build the network
            obj.build_network();
        end

        function loss_phys = physics_loss(obj, predictions, inputs, ~)
            % PHYSICS_LOSS Enforces 3D path-loss physics constraints
            %
            % Same principle as 2D but with 3D distance calculation

            cfg = obj.config;

            % Extract predicted positions (3 x batch_size)
            pred_x = predictions(1, :);
            pred_y = predictions(2, :);
            pred_z = predictions(3, :);

            loss_phys = dlarray(0, 'like', predictions);

            for i = 1:cfg.num_anchors
                % Anchor position
                ax = cfg.anchor_positions(i, 1);
                ay = cfg.anchor_positions(i, 2);
                az = cfg.anchor_positions(i, 3);

                % Predicted 3D distance from position to anchor
                d_pred = sqrt((pred_x - ax).^2 + (pred_y - ay).^2 + (pred_z - az).^2);
                d_pred = max(d_pred, 0.1);  % Avoid log(0)

                % RSS measurement for this anchor
                rss_measured = inputs(i, :);

                % Distance implied by RSS (path-loss inversion)
                d_rss = cfg.reference_distance * ...
                    10.^((cfg.reference_rss - rss_measured) / (10 * cfg.path_loss_exponent));

                % Physics residual
                residual = (d_pred - d_rss) ./ d_rss;
                loss_phys = loss_phys + mean(residual.^2);
            end

            loss_phys = loss_phys / cfg.num_anchors;
        end

        function points = generate_collocation_points(obj, num_points)
            % GENERATE_COLLOCATION_POINTS Generate random 3D points in domain

            bounds = obj.config.area_bounds;

            x = bounds(1,1) + (bounds(1,2) - bounds(1,1)) * rand(1, num_points);
            y = bounds(2,1) + (bounds(2,2) - bounds(2,1)) * rand(1, num_points);
            z = bounds(3,1) + (bounds(3,2) - bounds(3,1)) * rand(1, num_points);

            points = [x; y; z];
        end

        function visualize(obj, X_test, Y_test, predictions)
            % VISUALIZE Plot results for 3D localization

            figure('Position', [100, 100, 1400, 500]);

            % Subplot 1: 3D scatter plot
            subplot(1, 3, 1);
            hold on;

            % Plot anchors
            scatter3(obj.anchor_positions(:,1), obj.anchor_positions(:,2), ...
                obj.anchor_positions(:,3), 200, 'r', '^', 'filled', ...
                'DisplayName', 'Anchors');

            % Plot true positions
            scatter3(Y_test(1,:), Y_test(2,:), Y_test(3,:), 50, 'b', 'o', ...
                'DisplayName', 'True Positions');

            % Plot predicted positions
            scatter3(predictions(1,:), predictions(2,:), predictions(3,:), ...
                50, 'g', 'x', 'DisplayName', 'Predicted Positions');

            xlabel('X (m)');
            ylabel('Y (m)');
            zlabel('Z (m)');
            title('3D Localization Results');
            legend('Location', 'best');
            grid on;
            view(45, 30);
            hold off;

            % Subplot 2: XY projection
            subplot(1, 3, 2);
            hold on;
            scatter(Y_test(1,:), Y_test(2,:), 50, 'b', 'o');
            scatter(predictions(1,:), predictions(2,:), 50, 'g', 'x');
            xlabel('X (m)'); ylabel('Y (m)');
            title('XY Projection');
            axis equal; grid on;
            hold off;

            % Subplot 3: Error distribution
            subplot(1, 3, 3);
            errors = sqrt(sum((predictions - Y_test).^2, 1));
            histogram(errors, 20);
            xlabel('Position Error (m)');
            ylabel('Count');
            title(sprintf('3D Error (Mean: %.2f m)', mean(errors)));
            grid on;

            drawnow;
        end
    end
end
