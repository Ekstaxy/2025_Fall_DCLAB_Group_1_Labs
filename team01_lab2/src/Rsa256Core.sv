module Rsa256Core (
	input          i_clk,
	input          i_rst,
	input          i_start,
	input  [255:0] i_a, // cipher text y
	input  [255:0] i_d, // private key
	input  [255:0] i_n,
	output [255:0] o_a_pow_d, // plain text x
	output         o_finished
);

	// operations for RSA256 decryption
	// namely, the Montgomery algorithm

	// ===== States =====
	parameter S_IDLE = 2'd0;
	parameter S_PREP = 2'd1;
	parameter S_MONT = 2'd2;
	parameter S_CALC = 2'd3;

	// parameter 


	// ===== Output Buffers =====


	// ===== Registers & Wires =====
	logic [1:0] state_r, state_w;
	logic [255:0] t_prep_r, t_prep_w;
	logic [255:0] m_prep_r, m_prep_w;
	logic [8:0]   counter_r, counter_w; // up to 256 iterations
	logic [255:0] o_a_pow_d_r, o_a_pow_d_w;
	logic o_finished_r, o_finished_w;

	// Signals from submodules
	logic [255:0] prep_result;
	logic        prep_done;
	logic [255:0] mont_result_m;
	logic [255:0] mont_result_t;
	logic  mont_done_m;
	logic  mont_done_t;
	logic [255:0] mont_in;
	logic d_bit;
	logic do_mont;


	// ===== Output Assignments =====

	// ===== Logic Assignments =====
	assign d_bit = i_d[counter_r-1];
	assign o_a_pow_d = o_a_pow_d_r;
	assign o_finished = o_finished_r;

	// Submodule instances
    RsaPrep u_prep (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_start(i_start),
        .i_y(i_a),
        .i_n(i_n),
        .o_result(prep_result),
        .o_done(prep_done)
    );

    RsaMont u_mont_m (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_start(do_mont),
        .i_a(m_prep_r),
        .i_b(t_prep_r),
        .i_n(i_n),
        .o_result(mont_result_m),
        .o_done(mont_done_m)
    );
	RsaMont u_mont_t (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_start(do_mont),
        .i_a(t_prep_r),
        .i_b(t_prep_r),
        .i_n(i_n),
        .o_result(mont_result_t),
        .o_done(mont_done_t)
    );
	// ===== FSM =====

	// ===== Combinational Circuits =====
	always @(*) begin
		counter_w = 9'd0;
		do_mont = 1'b0;
		state_w = state_r;
		o_finished_w = 1'b0;
		t_prep_w = t_prep_r;
		m_prep_w = m_prep_r;
        o_a_pow_d_w = o_a_pow_d_r;
		case(state_r)
			S_IDLE: begin
				if (i_start) begin
					state_w   = S_PREP;
				end
			end
			S_PREP: begin
				if (prep_done) begin
					t_prep_w  = prep_result;
					m_prep_w = 256'd1;
					state_w  = S_CALC;
				end
			end
			S_MONT: begin
				counter_w = counter_r;
				m_prep_w = (d_bit & mont_done_m) ? mont_result_m : m_prep_r;
				t_prep_w = (mont_done_t) ? mont_result_t : t_prep_r;
				if (mont_done_t & mont_done_m) begin
					state_w = S_CALC;
				end
			end
			S_CALC: begin
				counter_w = counter_r + 1;
				if (counter_r == 9'd256) begin
					o_finished_w = 1'b1;
					o_a_pow_d_w = m_prep_r;
					state_w      = S_IDLE;
				end else begin
					state_w = S_MONT;
					do_mont = 1'b1;
				end
			end
		endcase
	end
	// Sequential logic
	always_ff @(posedge i_clk or posedge i_rst) begin
			if (i_rst) begin
				state_r      <= S_IDLE;
				t_prep_r     <= 256'd0;
				m_prep_r      <= 256'd0;
				counter_r    <= 9'd0;
			end else begin
				state_r      <= state_w;
				t_prep_r      <= t_prep_w;
				m_prep_r      <= m_prep_w;
				counter_r    <= counter_w;
				o_a_pow_d_r  <= o_a_pow_d_w;
				o_finished_r <= o_finished_w;
			end
		end
endmodule

module RsaPrep (
    input          i_clk,
    input          i_rst,
    input          i_start,
    input  [255:0] i_y, // cipher text y
    input  [255:0] i_n,
    output [255:0] o_result, // prepared value yR mod n
    output         o_done
);


    // ===== States =====
    parameter S_IDLE = 1'd0;
    parameter S_CALC = 1'd1;

    // wire & reg
    logic state_r, state_w;
    logic o_done_r, o_done_w;
    logic [7:0]   counter_r, counter_w; // up to 256 iterations
    logic [256:0] t_reg_r, t_reg_w; // temporary register 

    // ===== FSM =====
    // ===== Combinational Circuits =====
    assign o_result = t_reg_r;
    assign o_done = o_done_r;

    always@(*) begin
        state_w = state_r;
        o_done_w = 1'b0;
        counter_w = 8'd0;
        t_reg_w = t_reg_r;
        case(state_r)
            S_IDLE: begin
                if (i_start) begin
                    state_w = S_CALC;
                    t_reg_w = i_y;
                end
            end
            S_CALC: begin
                counter_w = counter_r + 1;
                t_reg_w = ((t_reg_r << 1) >= i_n)? (t_reg_r << 1) - i_n : (t_reg_r << 1); // t = (t*2) mod n
                state_w = (counter_r == 8'd255)? S_IDLE : S_CALC;
                o_done_w = (counter_r == 8'd255)? 1'b1 : 1'b0;
            end
        endcase
    end
    // Sequential logic
    always @(posedge i_clk or posedge i_rst) begin
        if (i_rst) begin
            state_r   <= S_IDLE;
            o_done_r  <= 1'b0;
            counter_r <= 8'd0;
            t_reg_r   <= 256'd0; 
        end else begin
            state_r   <= state_w;
            o_done_r  <= o_done_w;
            counter_r <= counter_w;
            t_reg_r   <= t_reg_w;
        end
    end

endmodule

module RsaMont (
    input          i_clk,
    input          i_rst,
    input          i_start,
    input  [255:0] i_a,
    input  [255:0] i_b,
    input  [255:0] i_n,
    output [255:0] o_result, 
    output         o_done
);


    // ===== States =====
    parameter S_IDLE = 2'd0;
    parameter S_CALC = 2'd1;

    // wire & reg
    logic state_r, state_w;
    logic o_done_r, o_done_w;
    logic [7:0]   counter_r, counter_w; // up to 256 iterations
    logic [257:0] m_reg_r, m_reg_w;  
    logic [257:0] m_temp;

    // ===== FSM =====
    // ===== Combinational Circuits =====
    assign o_result = (m_reg_r >= i_n) ? m_reg_r - i_n : m_reg_r;
    assign o_done = o_done_r;

    always@(*) begin
        state_w = state_r;
        o_done_w = 1'b0;
        counter_w = 8'd0;
        m_reg_w = m_reg_r;
        case(state_r)
            S_IDLE: begin
                if (i_start) begin
                    state_w = S_CALC;
                    m_reg_w = 256'd0;
                end
            end
            S_CALC: begin
                counter_w = counter_r + 1;
                m_temp = (i_a[counter_r]) ? m_reg_r + i_b : m_reg_r;
                m_reg_w = (m_temp[0]) ? (m_temp + i_n) >> 1 : m_temp >> 1;
                state_w = (counter_r == 8'd255)? S_IDLE : S_CALC;
                o_done_w = (counter_r == 8'd255)? 1'b1 : 1'b0;
            end
        endcase
    end
    // Sequential logic
    always @(posedge i_clk or posedge i_rst) begin
        if (i_rst) begin
            state_r   <= S_IDLE;
            o_done_r  <= 1'b0;
            counter_r <= 8'd0;
            m_reg_r   <= 256'd0; 
        end else begin
            state_r   <= state_w;
            o_done_r  <= o_done_w;
            counter_r <= counter_w;
            m_reg_r   <= m_reg_w;
        end
    end

endmodule