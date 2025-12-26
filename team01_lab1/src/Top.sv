module Top (
	input        i_clk,
	input        i_rst_n,
	input        i_start,
	input   	 i_sw,
	output [3:0] o_random_out,
	output [3:0] prev_o_out,
	output [15:0] repeat_table     
);

// please check out the working example in lab1 README (or Top_exmaple.sv) first
// ===== States =====
parameter S_IDLE = 2'd0;
parameter S_PROC1 = 2'd1;
parameter S_PROC2 = 2'd2;
parameter S_PROC3 = 2'd3;


// parameter mul = 4'd13;
parameter add = 4'd11;

parameter state_period =  32'd100000000;

parameter i = 0;


// ===== Output Buffers =====
logic [3:0] o_random_out_r, o_random_out_w;

// ===== Registers & Wires =====
logic [1:0] state_r, state_w;
logic [31:0] ctr_r, ctr_w; 
logic [3:0] previous_out_r, previous_out_w;
logic [15:0] repeat_table_r, repeat_table_w;
logic table_valid_r, table_valid_w;
logic [3:0] mul;

logic [3:0] time_ctr_r, time_ctr_w;       


// ===== Output Assignments =====
assign o_random_out = o_random_out_r;
assign prev_o_out = previous_out_r;
assign repeat_table = repeat_table_r; 

// ===== Logic Assignments =====
assign mul = (i_sw) ? 4'd13 : 4'd11;
assign time_ctr_w = time_ctr_r + 1'd1;

// ===== FSM =====

// ===== Combinational Circuits =====
always_comb begin
	// Default Values
	o_random_out_w = o_random_out_r;
	state_w        = state_r;
	previous_out_w = previous_out_r;
	ctr_w = state_period;
	repeat_table_w = repeat_table_r;
	table_valid_w = table_valid_r;
	// FSM
	case(state_r)
		S_IDLE: begin
			if (i_start) begin
				state_w = S_PROC1;
				o_random_out_w = o_random_out_r + previous_out_r;
				previous_out_w = o_random_out_r;
				table_valid_w = 1'b1;
			end
			else begin
				state_w = S_IDLE;
				if (table_valid_r==1) begin
					repeat_table_w[o_random_out_r] = 1'b1;
				end
			end
		end
		S_PROC1: begin
			if (i_start) begin
				state_w = S_IDLE;
			end
			else if (ctr_r == 0) begin
				state_w = S_PROC2;
			end
			else if (ctr_r % 5000000 == 0) begin
				state_w = state_r;
				o_random_out_w = o_random_out_r * mul + add;
				ctr_w = ctr_r - 1;
			end
			else begin
				state_w = state_r;
				ctr_w = ctr_r - 1;
			end
		end
		S_PROC2: begin
			if (i_start) begin
				state_w = S_IDLE;
			end
			else if (ctr_r == 0) begin
				state_w = S_PROC3;
				o_random_out_w = o_random_out_r * mul + add;
			end
			else if (ctr_r % 10000000 == 0) begin
				state_w = state_r;
				o_random_out_w = o_random_out_r * mul + add;
				ctr_w = ctr_r - 1;
			end
			else begin
				state_w = state_r;
				o_random_out_w = o_random_out_r;
				ctr_w = ctr_r - 1;
			end
		end
		S_PROC3: begin
			if (i_start) begin
				state_w = S_IDLE;
				o_random_out_w = o_random_out_r;
			end
			else if (ctr_r == 7'b0) begin // end generation
				state_w = S_IDLE;
				o_random_out_w = o_random_out_r + time_ctr_r;
			end
			else if (ctr_r % 20000000 == 0) begin
				state_w = state_w;
				o_random_out_w = o_random_out_r * mul + add;
				ctr_w = ctr_r - 1;
			end
			else begin
				state_w = state_w;
				o_random_out_w = o_random_out_r;
				ctr_w = ctr_r - 1;
			end
		end

	endcase
end

// ===== Sequential Circuits =====
always_ff @(posedge i_clk or negedge i_rst_n) begin
	// reset
	if (!i_rst_n) begin
		o_random_out_r <= 4'd0;
		state_r        <= S_IDLE;
		ctr_r          <= 32'd100000000;
		previous_out_r <= 4'd0;
		repeat_table_r <= 16'b0;
		table_valid_r <= 1'b0;
		time_ctr_r <= 4'd0;
	end
	else begin
		o_random_out_r <= o_random_out_w;
		state_r        <= state_w;
		ctr_r          <= ctr_w;
		previous_out_r <= previous_out_w;
		repeat_table_r <= repeat_table_w;
		table_valid_r <= table_valid_w;
		time_ctr_r <= time_ctr_w;
	end
end

endmodule

