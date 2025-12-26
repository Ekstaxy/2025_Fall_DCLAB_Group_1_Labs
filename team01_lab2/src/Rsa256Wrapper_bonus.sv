module Rsa256Wrapper (
    input         avm_rst,
    input         avm_clk,
    output  [4:0] avm_address,
    output        avm_read,
    input  [31:0] avm_readdata,
    output        avm_write,
    output [31:0] avm_writedata,
    input         avm_waitrequest
);

localparam RX_BASE     = 0*4;
localparam TX_BASE     = 1*4;
localparam STATUS_BASE = 2*4;
localparam TX_OK_BIT   = 6;
localparam RX_OK_BIT   = 7;

// Feel free to design your own FSM!
localparam S_QUERY_RX = 0;
localparam S_READ = 1;
localparam S_CALCULATE = 2;
localparam S_QUERY_TX = 3;
localparam S_WRITE = 4;

logic [255:0] n_r, n_w, d_r, d_w, enc_r, enc_w, dec_r, dec_w;
logic [255:0] mess_r, mess_w;
logic [7:0] mess_ctr_r, mess_ctr_w;
logic mess_ctr_valid_r, mess_ctr_valid_w;
logic [2:0] state_r, state_w;
logic [6:0] bytes_counter_r, bytes_counter_w;
logic [4:0] avm_address_r, avm_address_w;
logic avm_read_r, avm_read_w, avm_write_r, avm_write_w;

logic rsa_start_r, rsa_start_w;
logic rsa_finished;
logic [255:0] rsa_dec;


assign avm_address = avm_address_r;
assign avm_read = avm_read_r;
assign avm_write = avm_write_r;
assign avm_writedata = dec_r[247-:8];

Rsa256Core rsa256_core(
    .i_clk(avm_clk),
    .i_rst(avm_rst),
    .i_start(rsa_start_r),
    .i_a(enc_r),
    .i_d(d_r),
    .i_n(n_r),
    .o_a_pow_d(rsa_dec),
    .o_finished(rsa_finished)
);

task StartRead;
    input [4:0] addr;
    begin
        avm_read_w = 1;
        avm_write_w = 0;
        avm_address_w = addr;
    end
endtask
task StartWrite;
    input [4:0] addr;
    begin
        avm_read_w = 0;
        avm_write_w = 1;
        avm_address_w = addr;
    end
endtask

// ===== State machine =====
always @(*) begin
    state_w = state_r;
    case(state_r)
        S_QUERY_RX: begin
            if (!avm_waitrequest && avm_readdata[RX_OK_BIT]) begin
                state_w = S_READ;
            end
            else begin
                state_w = S_QUERY_RX;
            end
        end
        S_READ: begin
            if (!avm_waitrequest && bytes_counter_r == 127) begin
                state_w = S_CALCULATE;
            end
            else if (!avm_waitrequest && bytes_counter_r < 127) begin
                state_w = S_QUERY_RX;
            end
            else begin
                state_w = S_READ;
            end
        end
        S_CALCULATE: begin
            if (rsa_finished) begin
                state_w = S_QUERY_TX;
            end
            else begin
                state_w = S_CALCULATE;
            end
        end
        S_QUERY_TX: begin
            if (!avm_waitrequest && avm_readdata[TX_OK_BIT]) begin
                state_w = S_WRITE;
            end
            else begin
                state_w = S_QUERY_TX;
            end
        end
        S_WRITE: begin
            if (!avm_waitrequest && bytes_counter_r == 30) begin
                state_w = S_QUERY_RX;
            end
            else if (!avm_waitrequest && bytes_counter_r < 30) begin
                state_w = S_QUERY_TX;
            end
            else begin
                state_w = S_WRITE;
            end
        end
        default: state_w = S_QUERY_RX;
    endcase
end

// ===== Wrapper Registers =====
always @(*) begin
    n_w = n_r;
    d_w = d_r;
    enc_w = enc_r;
    dec_w = dec_r;
    rsa_start_w = 0;
    mess_ctr_w = mess_ctr_r;
    mess_w = mess_r;
    mess_ctr_valid_w= mess_ctr_valid_r;
    case (state_r)
        S_QUERY_RX: begin
        end
        S_READ: begin
            if (!avm_waitrequest && bytes_counter_r == 127) begin
                enc_w = {enc_r[247:0], avm_readdata[7:0]};
                rsa_start_w = 1;
                mess_ctr_valid_w = 0;
            end
            else if (!avm_waitrequest) begin
                if (bytes_counter_r >= 96)       enc_w = {enc_r[247:0], avm_readdata[7:0]};
                else if (bytes_counter_r >= 64)  d_w = {d_r[247:0], avm_readdata[7:0]};
                else if (bytes_counter_r >= 32)   n_w = {n_r[247:0], avm_readdata[7:0]};
                else if (bytes_counter_r >= 0)   mess_w = {mess_r[247:0], avm_readdata[7:0]};
                rsa_start_w = 0;
                mess_ctr_valid_w = 0;
            end
            if (bytes_counter_r == 127 || bytes_counter_r == 95 || bytes_counter_r == 63) begin
                if (!mess_ctr_valid_r) begin
                    mess_ctr_w = mess_ctr_r + 1;
                end
                mess_ctr_valid_w = 1;
            end
        end
        S_CALCULATE: begin
            if (rsa_finished) begin
                dec_w = rsa_dec;
                rsa_start_w = 0;
            end
            else begin
                rsa_start_w = 0;
            end
        end
        S_QUERY_TX: begin
        end
        S_WRITE: begin
            if (!avm_waitrequest && bytes_counter_r < 30) begin
                dec_w = {dec_r[247:0], 8'b0};  // Shift left by 8 bits (1 byte) after writing

            end
            else if (!avm_waitrequest && bytes_counter_r == 30) begin
                enc_w = 0;
                dec_w = 0;
            end
        end
    endcase
end

// ===== Bytes Counter =====
always @(*) begin
    bytes_counter_w = bytes_counter_r;
    case (state_r)
        S_QUERY_RX: begin
            bytes_counter_w = bytes_counter_r;
        end
        S_READ: begin
            if (avm_waitrequest) begin
                bytes_counter_w = bytes_counter_r;
            end
            else if (!avm_waitrequest && bytes_counter_r == 127) begin
                bytes_counter_w = 0;
            end
            else if (!avm_waitrequest) begin
                bytes_counter_w = bytes_counter_r + 1;
            end
        end
        S_CALCULATE: begin
            if (rsa_finished)       bytes_counter_w = 0;
            else                    bytes_counter_w = bytes_counter_r;
        end
        S_QUERY_TX: begin
            bytes_counter_w = bytes_counter_r;
        end
        S_WRITE: begin
            if (!avm_waitrequest && bytes_counter_r == 30) begin
                bytes_counter_w = (mess_r[mess_ctr_r])? 7'd96 : 7'd32;
            end
            else if (!avm_waitrequest) begin
                bytes_counter_w = bytes_counter_r + 1;
            end
            else begin
                bytes_counter_w = bytes_counter_r;
            end

        end
    endcase
end

// ===== AVM Interface =====
always @(*) begin
    avm_address_w = avm_address_r;
    avm_read_w = avm_read_r;
    avm_write_w = avm_write_r;
    case (state_r)
        S_QUERY_RX: begin
            if (!avm_waitrequest && avm_readdata[RX_OK_BIT])    StartRead(RX_BASE);
            else                                                StartRead(STATUS_BASE);
        end
        S_READ: begin
            if (avm_waitrequest)    StartRead(RX_BASE);
            else                    StartRead(STATUS_BASE);
        end
        S_CALCULATE: begin
            if (rsa_finished)       StartRead(STATUS_BASE);
            else                    StartRead(STATUS_BASE);
        end
        S_QUERY_TX: begin
            if (!avm_waitrequest && avm_readdata[TX_OK_BIT])    StartWrite(TX_BASE);
            else                                                StartRead(STATUS_BASE);
        end
        S_WRITE: begin
            if (avm_waitrequest)    StartWrite(TX_BASE);
            else                    StartRead(STATUS_BASE);
        end
        default: StartRead(STATUS_BASE);
    endcase
end

always_ff @(posedge avm_clk or posedge avm_rst) begin
    if (avm_rst) begin
        n_r <= 0;
        d_r <= 0;
        enc_r <= 0;
        dec_r <= 0;
        avm_address_r <= STATUS_BASE;
        avm_read_r <= 1;
        avm_write_r <= 0;
        state_r <= S_QUERY_RX;
        bytes_counter_r <= 0;
        rsa_start_r <= 0;
        mess_ctr_r <= 0;
        mess_r <= 0;
        mess_ctr_valid_r <= 0;
    end else begin
        n_r <= n_w;
        d_r <= d_w;
        enc_r <= enc_w;
        dec_r <= dec_w;
        avm_address_r <= avm_address_w;
        avm_read_r <= avm_read_w;
        avm_write_r <= avm_write_w;
        state_r <= state_w;
        bytes_counter_r <= bytes_counter_w;
        rsa_start_r <= rsa_start_w;
        mess_ctr_r <= mess_ctr_w;
        mess_r <= mess_w;
        mess_ctr_valid_r <= mess_ctr_valid_w;
    end
end

endmodule
