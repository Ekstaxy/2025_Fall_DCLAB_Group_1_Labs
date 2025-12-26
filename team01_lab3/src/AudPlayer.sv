module AudPlayer (
    input i_rst_n,
    input i_bclk,
    input i_daclrck,
    input i_en, // enable AudPlayer only when playing audio, work with AudDSP
    input [15:0] i_dac_data, //dac_data
    output o_aud_dacdat
);

localparam S_IDLE = 2'b00;
localparam S_TRANSMIT = 2'b01;
localparam S_WAIT = 2'b10;

logic [1:0] state_w, state_r;
logic [4:0] counter_w, counter_r;
logic [15:0] dac_data_w, dac_data_r;
logic o_aud_dacdat_w, o_aud_dacdat_r;
assign o_aud_dacdat = o_aud_dacdat_r;

// State transition
always@(*) begin
    state_w = state_r;
    case (state_r)
        S_IDLE: begin
            // When playing, only receive data at the falling edge of i_daclrck
            if (i_en && !i_daclrck) begin
                state_w = S_TRANSMIT;
            end 
        end
        S_TRANSMIT: begin
            if (counter_r == 5'd15) begin
                state_w = S_WAIT;
            end
        end
        S_WAIT: begin
            if (!i_en || i_daclrck) begin
                state_w = S_IDLE;
            end
        end
    endcase
end

always@(*) begin
    counter_w = counter_r;
    o_aud_dacdat_w = o_aud_dacdat_r;
    dac_data_w = dac_data_r;

    case (state_r)
        S_IDLE: begin
            counter_w = 5'd0;
            o_aud_dacdat_w = 1'b0;
            dac_data_w = i_dac_data;
            if (i_en && !i_daclrck) begin
                o_aud_dacdat_w = dac_data_r[15];
                dac_data_w = {dac_data_r[14:0], 1'b0};
            end
        end
        S_TRANSMIT: begin
            counter_w = counter_r + 5'd1;
            o_aud_dacdat_w = dac_data_r[15];
            dac_data_w = {dac_data_r[14:0], 1'b0};
        end
        S_WAIT: begin
            counter_w = counter_r;
            o_aud_dacdat_w = 1'b0;         
            dac_data_w = i_dac_data;  
        end
    endcase
end

always_ff @(negedge i_bclk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        state_r <= S_IDLE;
        counter_r <= 5'd0;
        o_aud_dacdat_r <= 1'b0;
        dac_data_r <= 16'd0;
    end
    else begin
        state_r <= state_w;
        counter_r <= counter_w;
        o_aud_dacdat_r <= o_aud_dacdat_w;
        dac_data_r <= dac_data_w;
    end
end

endmodule