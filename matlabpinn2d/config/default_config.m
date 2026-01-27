function cfg = default_config()
% DEFAULT_CONFIG Returns default configuration for PINN localization
%
% Configuration is dimension-agnostic where possible to support
% easy extension from 2D to 3D

    %% Environment Configuration
    cfg.dimension = 2;                    % 2 for 2D, 3 for 3D
    cfg.area_bounds = [0, 100; 0, 100];   % [xmin, xmax; ymin, ymax] meters
    % For 3D, add third row: [zmin, zmax]

    %% Anchor/Base Station Configuration
    cfg.num_anchors = 4;
    cfg.anchor_positions = [            % Each row is [x, y] or [x, y, z]
        10, 10;
        10, 90;
        90, 10;
        90, 90
    ];

    %% Signal Model Parameters (Path Loss)
    cfg.path_loss_exponent = 2.5;       % Environment-dependent (2-4 typical)
    cfg.reference_distance = 1.0;       % meters
    cfg.reference_rss = -40;            % dBm at reference distance
    cfg.noise_std = 2.0;                % RSS measurement noise (dB)

    %% Neural Network Architecture
    cfg.hidden_layers = [64, 64, 64];   % Neurons per hidden layer
    cfg.activation = 'tanh';            % 'tanh', 'relu', 'sigmoid'
    cfg.output_size = cfg.dimension;    % Position outputs (x,y) or (x,y,z)

    %% Training Parameters
    cfg.learning_rate = 1e-3;
    cfg.max_epochs = 5000;
    cfg.batch_size = 256;
    cfg.validation_split = 0.2;

    %% PINN Loss Weights
    cfg.lambda_data = 1.0;              % Weight for data loss
    cfg.lambda_physics = 0.1;           % Weight for physics loss
    cfg.lambda_boundary = 0.01;         % Weight for boundary constraints

    %% Data Generation
    cfg.num_training_points = 1000;
    cfg.num_test_points = 200;

    %% Visualization
    cfg.plot_interval = 100;            % Epochs between plots
    cfg.verbose = true;

end
