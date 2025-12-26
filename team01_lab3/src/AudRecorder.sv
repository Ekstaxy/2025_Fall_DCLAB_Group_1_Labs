module AudRecorder (
	input logic        i_rst_n,
	input logic        i_clk,       // I2S bit clock
	input logic        i_lrc,       // I2S left-right clock
	input logic        i_start,
	input logic        i_pause,
	input logic        i_stop,
	input logic        i_data,      // I2S data input
	output logic [19:0] o_address,   // SRAM address to write
	output logic [15:0] o_data,      // data to write into SRAM
	output logic [5:0]  o_record_time, // recorded time in seconds
	output logic        o_done,
	output logic        o_finish
);

localparam S_IDLE = 3'd0;
localparam S_LEFT = 3'd1;
localparam S_RIGHT = 3'd2;
localparam S_PAUSE = 3'd3;
localparam S_STOP = 3'd4;

localparam STOP_ADDR = 20'hfffff;

logic [2:0] state_r, state_w;
logic [19:0] addr_r, addr_w;
logic done_r, done_w;
logic finish_r, finish_w;
logic [4:0] ctr_r, ctr_w;
logic [15:0] data_r, data_w;


// port assignments
assign o_address = addr_r;
assign o_data    = data_r;
assign o_done = done_r;
assign o_finish = finish_r;

// record time
assign o_record_time = addr_r / 20'd32000; // assuming 32kHz sample rate

// FSM
always@(*) begin
	state_w = state_r;
	addr_w = addr_r;
	done_w = 1'b0;
	ctr_w = ctr_r;
	finish_w = finish_r;
	case (state_r)
		S_IDLE: begin
			if (i_start) begin
				state_w = S_LEFT;
			end
		end
		S_LEFT: begin
			if (i_stop) begin
				state_w = S_STOP;
				done_w = 1'b1;
			end
			else if (i_pause) begin
				state_w = S_PAUSE;
				ctr_w = 5'd16;
			end
			else if (i_lrc) begin
				state_w = S_RIGHT;
				addr_w = addr_r + 1;
				ctr_w = 5'd0;
			end
		end
		S_RIGHT: begin
			if (i_stop || addr_r == STOP_ADDR) begin
				state_w = S_STOP;
				done_w = 1'b1;
			end
			else if (i_pause) begin
				state_w = S_PAUSE;
				ctr_w = 5'd16;
			end
			else if (!i_lrc) begin
				state_w = S_LEFT;
			end
			else if (!ctr_r[4]) begin
				ctr_w = ctr_r + 1;
			end
		end
		S_PAUSE: begin
			if (i_stop) begin
				state_w = S_STOP;
				done_w = 1'b1;
			end
			else if (i_pause) begin
				state_w = (i_lrc) ? S_RIGHT : S_LEFT;
			end
		end
		S_STOP: begin
			done_w = 1'b0;
			finish_w = 1'b1;
		end
	endcase
end

// state == S_RIGHT
always @(*) begin
	data_w = data_r;
	if (state_r == S_RIGHT && !ctr_r[4]) begin
		data_w = {data_r[14:0], i_data};
	end
end

always_ff @(negedge i_clk or negedge i_rst_n) begin
	if (!i_rst_n) begin
		state_r <= S_IDLE;
		addr_r <= 20'b0;
		done_r <= 1'b0;
		ctr_r <= 5'b0;
		data_r <= 16'b0;
		finish_r <= 1'b0;
	end
	else begin
		state_r <= state_w;
		addr_r <= addr_w;
		done_r <= done_w;
		ctr_r <= ctr_w;
		data_r <= data_w;
		finish_r <= finish_w;
	end
end

endmodule
