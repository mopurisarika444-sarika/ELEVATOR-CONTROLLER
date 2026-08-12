module elevator_controller (
    input  logic        clk,
    input  logic        reset,

    // Floor request
    input  logic [3:0]  requested_floor,

    // Safety inputs
    input  logic        emergency_stop,
    input  logic        overload,
    input  logic        door_obstruction,

    // Safety door interlock
    input  logic        safety_door_closed,

    // Outputs
    output logic [3:0]  current_floor,
    output logic        moving_up,
    output logic        moving_down,
    output logic        door_open,
    output logic        emergency_active,
    output logic        overload_active,

    output logic [2:0]  state
);

    // ------------------------------------------------------------
    // State definitions
    // ------------------------------------------------------------

    typedef enum logic [2:0] {
        IDLE        = 3'b000,
        MOVING_UP   = 3'b001,
        MOVING_DOWN = 3'b010,
        DOOR_OPEN   = 3'b011,
        EMERGENCY   = 3'b100
    } state_t;

    state_t current_state, next_state;

    // Door timer
    logic [2:0] door_timer;

    // ------------------------------------------------------------
    // State register and floor counter
    // ------------------------------------------------------------

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            current_state <= IDLE;
            current_floor <= 4'd1;
            door_timer    <= 3'd0;
        end
        else begin
            current_state <= next_state;

            // Door timer
            if (current_state == DOOR_OPEN) begin
                if (door_timer < 3'd5)
                    door_timer <= door_timer + 1'b1;
            end
            else begin
                door_timer <= 3'd0;
            end

            // Elevator movement
            if (current_state == MOVING_UP) begin
                if (current_floor < 4'd10)
                    current_floor <= current_floor + 1'b1;
            end

            else if (current_state == MOVING_DOWN) begin
                if (current_floor > 4'd1)
                    current_floor <= current_floor - 1'b1;
            end
        end
    end

    // ------------------------------------------------------------
    // Next-state logic
    // ------------------------------------------------------------

    always_comb begin

        next_state = current_state;

        case (current_state)

            // ----------------------------------------------------
            // IDLE
            // ----------------------------------------------------

            IDLE: begin

                if (emergency_stop || overload) begin
                    next_state = EMERGENCY;
                end

                else if (requested_floor == current_floor) begin
                    next_state = DOOR_OPEN;
                end

                else if (requested_floor > current_floor) begin
                    if (safety_door_closed)
                        next_state = MOVING_UP;
                end

                else if (requested_floor < current_floor) begin
                    if (safety_door_closed)
                        next_state = MOVING_DOWN;
                end

            end

            // ----------------------------------------------------
            // MOVING UP
            // ----------------------------------------------------

            MOVING_UP: begin

                if (emergency_stop || overload) begin
                    next_state = EMERGENCY;
                end

                else if (!safety_door_closed) begin
                    next_state = EMERGENCY;
                end

                else if (requested_floor == current_floor) begin
                    next_state = DOOR_OPEN;
                end

            end

            // ----------------------------------------------------
            // MOVING DOWN
            // ----------------------------------------------------

            MOVING_DOWN: begin

                if (emergency_stop || overload) begin
                    next_state = EMERGENCY;
                end

                else if (!safety_door_closed) begin
                    next_state = EMERGENCY;
                end

                else if (requested_floor == current_floor) begin
                    next_state = DOOR_OPEN;
                end

            end

            // ----------------------------------------------------
            // DOOR OPEN
            // ----------------------------------------------------

            DOOR_OPEN: begin

                // Keep door open when obstruction is detected
                if (door_obstruction) begin
                    next_state = DOOR_OPEN;
                end

                else if (emergency_stop || overload) begin
                    next_state = EMERGENCY;
                end

                else if (door_timer >= 3'd5) begin
                    next_state = IDLE;
                end

            end

            // ----------------------------------------------------
            // EMERGENCY
            // ----------------------------------------------------

            EMERGENCY: begin

                // Elevator remains stopped until safety conditions
                // are restored and emergency signal is removed.

                if (!emergency_stop &&
                    !overload &&
                    safety_door_closed) begin

                    next_state = IDLE;
                end

            end

            default: begin
                next_state = EMERGENCY;
            end

        endcase

    end

    // ------------------------------------------------------------
    // Output logic
    // ------------------------------------------------------------

    always_comb begin

        moving_up       = 1'b0;
        moving_down     = 1'b0;
        door_open       = 1'b0;
        emergency_active = 1'b0;
        overload_active  = 1'b0;

        case (current_state)

            MOVING_UP: begin
                moving_up = 1'b1;
            end

            MOVING_DOWN: begin
                moving_down = 1'b1;
            end

            DOOR_OPEN: begin
                door_open = 1'b1;
            end

            EMERGENCY: begin
                emergency_active = 1'b1;
            end

            default: begin
                // No special outputs
            end

        endcase

        if (overload)
            overload_active = 1'b1;

    end

    // Convert internal state to output
    always_comb begin
        state = current_state;
    end

endmodule