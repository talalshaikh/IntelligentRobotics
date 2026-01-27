classdef (Abstract) BasePINN < handle
% BASEPINN Abstract base class for Physics-Informed Neural Networks
%
% This class provides the common interface and functionality for
% PINN-based localization in any dimension.

    properties
        config              % Configuration struct
        net                 % dlnetwork object
        dimension           % Spatial dimension (2 or 3)
        training_history    % Loss history during training
    end

    properties (Abstract)
        input_size          % Number of inputs (measurements)
    end

    methods (Abstract)
        % Compute physics-based loss term
        loss_phys = physics_loss(obj, predictions, inputs, targets)

        % Generate collocation points for physics constraints
        points = generate_collocation_points(obj, num_points)
    end

    methods
        function obj = BasePINN(config)
            % Constructor
            obj.config = config;
            obj.dimension = config.dimension;
            obj.training_history = struct('total', [], 'data', [], 'physics', []);
        end

        function build_network(obj)
            % BUILD_NETWORK Constructs the neural network architecture

            layers = [
                featureInputLayer(obj.input_size, 'Name', 'input')
            ];

            % Add hidden layers
            for i = 1:length(obj.config.hidden_layers)
                layers = [layers
                    fullyConnectedLayer(obj.config.hidden_layers(i), ...
                        'Name', sprintf('fc%d', i))
                ];

                % Add activation
                switch obj.config.activation
                    case 'tanh'
                        layers = [layers
                            tanhLayer('Name', sprintf('tanh%d', i))
                        ];
                    case 'relu'
                        layers = [layers
                            reluLayer('Name', sprintf('relu%d', i))
                        ];
                    case 'sigmoid'
                        layers = [layers
                            sigmoidLayer('Name', sprintf('sigmoid%d', i))
                        ];
                end
            end

            % Output layer (position coordinates)
            layers = [layers
                fullyConnectedLayer(obj.dimension, 'Name', 'output')
            ];

            lgraph = layerGraph(layers);
            obj.net = dlnetwork(lgraph);
        end

        function [loss, gradients, state] = compute_loss(obj, net, X, Y)
            % COMPUTE_LOSS Combined data and physics loss
            %
            % Inputs:
            %   net - dlnetwork
            %   X   - Input measurements (dlarray)
            %   Y   - Target positions (dlarray)
            %
            % Outputs:
            %   loss      - Total weighted loss
            %   gradients - Gradients for network parameters
            %   state     - Updated network state

            % Forward pass
            [predictions, state] = forward(net, X);

            % Data loss (MSE)
            loss_data = mean((predictions - Y).^2, 'all');

            % Physics loss
            loss_phys = obj.physics_loss(predictions, X, Y);

            % Boundary loss (keep predictions within bounds)
            loss_boundary = obj.boundary_loss(predictions);

            % Total weighted loss
            loss = obj.config.lambda_data * loss_data + ...
                   obj.config.lambda_physics * loss_phys + ...
                   obj.config.lambda_boundary * loss_boundary;

            % Compute gradients
            gradients = dlgradient(loss, net.Learnables);
        end

        function loss = boundary_loss(obj, predictions)
            % BOUNDARY_LOSS Penalizes predictions outside valid area

            loss = 0;
            for d = 1:obj.dimension
                lower = obj.config.area_bounds(d, 1);
                upper = obj.config.area_bounds(d, 2);

                % Penalize predictions below lower bound
                loss = loss + mean(max(0, lower - predictions(d,:)).^2);
                % Penalize predictions above upper bound
                loss = loss + mean(max(0, predictions(d,:) - upper).^2);
            end
        end

        function [net, history] = train(obj, X_train, Y_train, X_val, Y_val)
            % TRAIN Training loop for the PINN
            %
            % Inputs:
            %   X_train, Y_train - Training data
            %   X_val, Y_val     - Validation data

            % Convert to dlarray
            X_train = dlarray(X_train, 'CB');
            Y_train = dlarray(Y_train, 'CB');
            X_val = dlarray(X_val, 'CB');
            Y_val = dlarray(Y_val, 'CB');

            % Initialize optimizer state
            avg_grad = [];
            avg_sq_grad = [];

            % Training loop
            for epoch = 1:obj.config.max_epochs
                % Compute loss and gradients
                [loss, gradients, obj.net.State] = dlfeval(@obj.compute_loss, ...
                    obj.net, X_train, Y_train);

                % Update network using Adam optimizer
                [obj.net, avg_grad, avg_sq_grad] = adamupdate(obj.net, gradients, ...
                    avg_grad, avg_sq_grad, epoch, obj.config.learning_rate);

                % Record history
                obj.training_history.total(end+1) = extractdata(loss);

                % Validation and logging
                if mod(epoch, obj.config.plot_interval) == 0 && obj.config.verbose
                    val_loss = obj.evaluate_loss(X_val, Y_val);
                    fprintf('Epoch %d/%d - Train Loss: %.4f, Val Loss: %.4f\n', ...
                        epoch, obj.config.max_epochs, extractdata(loss), val_loss);
                end
            end

            net = obj.net;
            history = obj.training_history;
        end

        function loss = evaluate_loss(obj, X, Y)
            % EVALUATE_LOSS Compute loss on given data without gradients
            predictions = predict(obj.net, X);
            loss = mean((predictions - Y).^2, 'all');
            loss = extractdata(loss);
        end

        function predictions = predict_positions(obj, X)
            % PREDICT_POSITIONS Predict positions from measurements
            X_dl = dlarray(X, 'CB');
            predictions = predict(obj.net, X_dl);
            predictions = extractdata(predictions);
        end
    end
end
