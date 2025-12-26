module AudDSP (
    input logic        i_rst_n,
    input logic        i_clk,       // I2S bit clock
    input logic        i_start,
    input logic        i_pause,
    input logic        i_stop,
    input logic [3:0]  i_speed,     // speed control signal
    input logic        i_slow_0,    // constant interpolation
    input logic        i_slow_1,    // linear interpolation
    input logic        i_daclrck,   // I2S left-right clock
    input logic [15:0] i_sram_data, // data from SRAM
    input logic [19:0] i_end_addr, // SRAM address to read
    output logic [15:0] o_dac_data,  // data to AudPlayer
    output logic [19:0] o_sram_addr,  // SRAM address to read
    output logic [5:0]  o_play_time, // played time in seconds
    output logic        o_valid
);

parameter speed = 1; // speed control

localparam S_IDLE = 2'b00;
localparam S_GET = 2'b01;
localparam S_SEND = 2'b10;
localparam S_PAUSE = 2'b11;

logic [1:0] state_r, state_w;
logic [20:0] addr_r, addr_w;
logic [15:0] dac_data_r, dac_data_w;
logic [15:0] dac_data_next_r, dac_data_next_w; // intermediate
logic [15:0] dac_data_now_r, dac_data_now_w; // intermediate
logic o_valid_r, o_valid_w;
logic [2:0] slow_ctr_r, slow_ctr_w;

assign o_sram_addr = addr_r[19:0];
assign o_dac_data = dac_data_r;
assign o_valid = o_valid_r;
assign o_play_time = addr_r[19:0] / 20'd32000; // assuming 32kHz sample rate

// Slow counter for constant interpolation
always@(*) begin
    slow_ctr_w = slow_ctr_r;
    if (state_r == S_GET && i_slow_0) begin
        if (i_daclrck) begin
            if (slow_ctr_r + 1 == i_speed) begin
                slow_ctr_w = 3'd0;
            end
            else begin
                slow_ctr_w = slow_ctr_r + 1;
            end
        end
    end
end

// State transition
always@(*) begin
    state_w = state_r;
    case (state_r)
        S_IDLE: begin
            if (i_start) begin
                state_w = S_GET;
            end
        end
        S_GET: begin
            if(i_pause) begin
                state_w = S_PAUSE;
            end
            else if (addr_r + i_speed > i_end_addr) begin
                state_w = S_IDLE;
            end
            else if (i_daclrck) begin
                state_w = S_SEND;
            end
        end
        S_SEND: begin
            if (i_pause) begin
                state_w = S_PAUSE;
            end
            else if (!i_daclrck) begin
                state_w = S_GET;
            end
        end
        S_PAUSE: begin
            if (i_pause) begin
                state_w = S_GET;
            end
        end
    endcase
end

// Address Logic
always@(*) begin
    addr_w = addr_r;
    case (state_r)
        S_IDLE: begin
            addr_w = 20'd0;
        end
        S_GET: begin
            if (i_daclrck) begin
                if (addr_r + i_speed >= i_end_addr) begin
                    addr_w = 20'd0;
                end
                else if (i_slow_0) begin
                    addr_w = (slow_ctr_r + 1 == i_speed) ? addr_r + 1 : addr_r;
                end
                else begin
                    addr_w = addr_r + i_speed;
                end
            end
        end
      
    endcase
end

// DAC Data Logic
always@(*) begin
    dac_data_w = dac_data_r;
    dac_data_next_w = dac_data_next_r;
    dac_data_now_w = dac_data_now_r;
    o_valid_w = o_valid_r;
    case (state_r)
        S_IDLE: begin
            dac_data_w = 16'd0;
            o_valid_w = 1'b0;
        end
        S_GET: begin
            o_valid_w = 1'b1;
            if (i_daclrck) begin
                dac_data_w = i_sram_data;
                dac_data_now_w = i_sram_data;
                if (i_slow_1) begin
                    dac_data_w = dac_data_now_r * (1-(slow_ctr_r/ i_speed)) + dac_data_next_r * (slow_ctr_r / i_speed);
                end
            end
        end
        S_SEND: begin
            o_valid_w = 1'b1;
            if (!i_daclrck) begin
                dac_data_next_w = i_sram_data;
            end
        end
        S_PAUSE: begin
            dac_data_w = 16'd0;
            o_valid_w = 1'b0;
        end
    endcase
end

always_ff @(negedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        addr_r <= 20'd0;
        dac_data_r <= 16'd0;
        dac_data_next_r <= 16'd0;
        dac_data_now_r <= 16'd0;
        state_r <= S_IDLE;
        o_valid_r <= 1'b0;
        slow_ctr_r <= 3'd0;
    end
    else begin
        addr_r <= addr_w;
        dac_data_r <= dac_data_w;
        dac_data_next_r <= dac_data_next_w;
        dac_data_now_r <= dac_data_now_w;
        state_r <= state_w;
        o_valid_r <= o_valid_w;
        slow_ctr_r <= slow_ctr_w;
    end
end

endmodule