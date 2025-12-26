`timescale 1us/1us
module I2cInitializer (
    input i_rst_n,
    input i_clk,
    input i_start,
    output o_finished,
    output o_sclk,
    inout o_sdat,
    output o_oen
);

// Command definitions
parameter command_number = 10;
parameter logic [23:0] commands [0:command_number-1] = '{
    24'b0011_0100_000_0000_0_1001_0111,
    24'b0011_0100_000_0001_0_1001_0111,
    24'b0011_0100_000_0010_0_0111_1001,
    24'b0011_0100_000_0011_0_0111_1001,
    24'b0011_0100_000_0100_0_0001_0101,
    24'b0011_0100_000_0101_0_0000_0000,
    24'b0011_0100_000_0110_0_0000_0000,
    24'b0011_0100_000_0111_0_0100_0010,
    24'b0011_0100_000_1000_0_0001_1001,
    24'b0011_0100_000_1001_0_0000_0001
};

// FSM States
localparam S_IDLE         = 0;
localparam S_START        = 1;
localparam S_SETUP        = 2;
localparam S_SEND_BEFORE  = 3;
localparam S_SEND         = 4;
localparam S_ACK_BEFORE   = 5;
localparam S_ACK          = 6;
localparam S_STOP_BEFORE  = 7;
localparam S_STOP         = 8;
localparam S_STOP_AFTER   = 9;

// Registers
logic [3:0] state_r, state_w;
logic [3:0] command_ctr_r, command_ctr_w;
logic [1:0] byte_ctr_r, byte_ctr_w;
logic [2:0] bit_ctr_r, bit_ctr_w;
logic [7:0] cur_byte;

logic o_sdat_r, o_sdat_w;
logic sclk_r, sclk_w;
logic oen_r, oen_w;
logic o_finished_r, o_finished_w;

// Output assignments
assign o_sclk = sclk_r;
assign o_sdat = oen_r ? o_sdat_r : 1'bz;
assign o_oen = oen_r;
assign o_finished = o_finished_r;

// Current byte selection
always_comb begin
    case(byte_ctr_r)
        0: cur_byte = commands[command_ctr_r][23:16];
        1: cur_byte = commands[command_ctr_r][15:8];
        2: cur_byte = commands[command_ctr_r][7:0];
        default: cur_byte = 8'h00;
    endcase
end

// FSM combinational logic
always_comb begin
    state_w = state_r;
    command_ctr_w = command_ctr_r;
    byte_ctr_w = byte_ctr_r;
    bit_ctr_w = bit_ctr_r;
    sclk_w = sclk_r;
    o_sdat_w = o_sdat_r;
    oen_w = oen_r;
    o_finished_w = o_finished_r;

    case(state_r)
        S_IDLE: begin
            sclk_w = 1'b1;
            o_sdat_w = 1'b1;
            oen_w = 1'b1;
            if(i_start || (command_ctr_r > 0 && command_ctr_r < command_number)) begin
                state_w = S_START;
                o_sdat_w = 1'b0; // Start condition
            end
        end
        S_START: begin
            sclk_w = 1'b0;
            byte_ctr_w = 0;
            bit_ctr_w = 7;
            state_w = S_SETUP;
        end
        S_SETUP: begin
            o_sdat_w = cur_byte[bit_ctr_r];
            oen_w = 1'b1;
            state_w = S_SEND_BEFORE;
        end
        S_SEND_BEFORE: begin
            sclk_w = 1'b1;
            state_w = S_SEND;
        end
        S_SEND: begin
            sclk_w = 1'b0;
            if(bit_ctr_r == 0) begin
                oen_w = 1'b0; // release SDA for ACK
                o_sdat_w = 1'b0;
                state_w = S_ACK_BEFORE;
            end else begin
                bit_ctr_w = bit_ctr_r - 1;
                o_sdat_w = 1'b0;
                state_w = S_SETUP;
            end
        end
        S_ACK_BEFORE: begin
            sclk_w = 1'b1;
            state_w = S_ACK;
        end
        S_ACK: begin
            oen_w = 1'b1;
            sclk_w = 1'b0;
            if(byte_ctr_r == 2) begin
                state_w = S_STOP_BEFORE;
            end else begin
                byte_ctr_w = byte_ctr_r + 1;
                bit_ctr_w = 7;
                state_w = S_SETUP;
            end
        end
        S_STOP_BEFORE: begin
            sclk_w = 1'b1;
            o_sdat_w = 1'b0;
            oen_w = 1'b1;
            state_w = S_STOP;
        end
        S_STOP: begin
            sclk_w = 1'b1;
            o_sdat_w = 1'b1; // Stop condition
            byte_ctr_w = 0;
            bit_ctr_w = 7;
            if(command_ctr_r < command_number - 1) begin
                command_ctr_w = command_ctr_r + 1;
                state_w = S_STOP_AFTER;
            end else begin
                command_ctr_w = command_ctr_r;
                o_finished_w = 1'b1;
                state_w = S_STOP_AFTER;
            end
        end
        S_STOP_AFTER: begin
            state_w = S_IDLE;
        end
    endcase
end

// Sequential update
always_ff @(posedge i_clk or negedge i_rst_n) begin
    if(!i_rst_n) begin
        state_r <= S_IDLE;
        command_ctr_r <= 0;
        byte_ctr_r <= 0;
        bit_ctr_r <= 0;
        o_sdat_r <= 1;
        sclk_r <= 1;
        oen_r <= 1;
        o_finished_r <= 0;
    end else begin
        state_r <= state_w;
        command_ctr_r <= command_ctr_w;
        byte_ctr_r <= byte_ctr_w;
        bit_ctr_r <= bit_ctr_w;
        o_sdat_r <= o_sdat_w;
        sclk_r <= sclk_w;
        oen_r <= oen_w;
        o_finished_r <= o_finished_w;
    end
end
 
endmodule