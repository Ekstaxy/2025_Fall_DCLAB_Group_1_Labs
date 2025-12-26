module Top (
	input i_rst_n,
	input i_clk,
	input i_key_0,
	input i_key_1,
	input i_key_2,
	// input [3:0] i_speed, // design how user can decide mode on your own
	
	// AudDSP and SRAM
	output [19:0] o_SRAM_ADDR,
	inout  [15:0] io_SRAM_DQ,
	output        o_SRAM_WE_N,
	output        o_SRAM_CE_N,
	output        o_SRAM_OE_N,
	output        o_SRAM_LB_N,
	output        o_SRAM_UB_N,
	
	// I2C
	input  i_clk_100k,
	output o_I2C_SCLK,
	inout  io_I2C_SDAT,
	
	// AudPlayer
	input  i_AUD_ADCDAT,
	inout  i_AUD_ADCLRCK,
	inout  i_AUD_BCLK,
	inout  i_AUD_DACLRCK,
	output o_AUD_DACDAT,

	// SEVENDECODER (optional display)
	output [5:0] o_show_time,
	output [5:0] o_speed,
	output [5:0] o_mode,

	// LCD (optional display)
	// input        i_clk_800k,
	// inout  [7:0] o_LCD_DATA,
	// output       o_LCD_EN,
	// output       o_LCD_RS,
	// output       o_LCD_RW,
	// output       o_LCD_ON,
	// output       o_LCD_BLON,

	// LED
	output  [8:0] o_ledg,
	// output [17:0] o_ledr

	//speed
	input [3:0] i_speed, // speed control signal
	input i_slow_0, // constant interpolation
	input i_slow_1 // linear interpolation
);

// design the FSM and states as you like
parameter S_IDLE       = 0;
parameter S_I2C        = 1;
parameter S_RECD       = 2;
parameter S_PLAY       = 3;

logic [1:0] state_r, state_w;

// I2C 
logic i2c_oen, i2c_sdat;
logic i2c_start, i2c_done;
logic i2c_start_r, i2c_start_w;      

// SRAM and AudDSP
logic [19:0] addr_record, addr_play;
logic [15:0] data_record, data_play, dac_data;
//logic [15:0] recorder_out;
logic recorder_done, recorder_finish;
logic o_valid;

// Time display
logic [5:0] o_record_time, o_play_time;

// I2C
assign  i2c_start = i2c_start_r;
//assign io_I2C_SDAT = (i2c_oen) ? i2c_sdat : 1'bz;

assign o_SRAM_ADDR = (state_r == S_RECD) ? addr_record : addr_play[19:0];
//assign data_record = (recorder_done) ? recorder_out : 16'dz;
assign io_SRAM_DQ  = (state_r == S_RECD) ? data_record : 16'dz; // sram_dq as output
assign data_play   = (state_r != S_RECD) ? io_SRAM_DQ : 16'd0; // sram_dq as input

assign o_SRAM_WE_N = (state_r == S_RECD) ? 1'b0 : 1'b1;
assign o_SRAM_CE_N = 1'b0;
assign o_SRAM_OE_N = 1'b0;
assign o_SRAM_LB_N = 1'b0;
assign o_SRAM_UB_N = 1'b0;

assign o_ledg[0] = (state_r == S_IDLE);
assign o_ledg[1] = (state_r == S_I2C);
assign o_ledg[2] = (state_r == S_RECD);
assign o_ledg[3] = (state_r == S_PLAY);
assign o_ledg[8:4] = 5'd0;

// SevenHexDecoder
assign o_show_time = (state_r == S_PLAY) ? o_play_time : o_record_time;
assign o_speed= i_speed;
assign o_mode = (i_slow_1) ? 6'h22 : (i_slow_0) ? 6'h21 : 6'h20;

// === I2cInitializer ===
// sequentially sent out settings to initialize WM8731 with I2C protocal
I2cInitializer init0(
	.i_rst_n(i_rst_n),
	.i_clk(i_clk_100k),
	.i_start(i2c_start),
	.o_finished(i2c_done),
	.o_sclk(o_I2C_SCLK),
	.o_sdat(io_I2C_SDAT),
	.o_oen(i2c_oen) // you are outputing (you are not outputing only when you are "ack"ing.)
);

// === AudDSP ===
// responsible for DSP operations including fast play and slow play at different speed
// in other words, determine which data addr to be fetch for player 
AudDSP dsp0(
	.i_rst_n(i_rst_n),
	.i_clk(i_clk),
	.i_start(state_r == S_PLAY),
	.i_pause(i_key_1),
	.i_stop(i_key_2),
	.i_speed(i_speed), // speed control signal
	.i_slow_0(i_slow_0), // constant interpolation
	.i_slow_1(i_slow_1), // linear interpolation
	.i_daclrck(i_AUD_DACLRCK),
	.i_sram_data(data_play),
	.i_end_addr(addr_record),
	.o_dac_data(dac_data),
	.o_sram_addr(addr_play),
	.o_play_time(o_play_time),
	.o_valid(o_valid)
);

// === AudPlayer ===
// receive data address from DSP and fetch data to sent to WM8731 with I2S protocal
AudPlayer player0(
	.i_rst_n(i_rst_n),
	.i_bclk(i_AUD_BCLK),
	.i_daclrck(i_AUD_DACLRCK),
	.i_en(o_valid), 								// enable AudPlayer only when playing audio, work with AudDSP
	.i_dac_data(dac_data), 							//dac_data
	.o_aud_dacdat(o_AUD_DACDAT)
);

// === AudRecorder ===
// receive data from WM8731 with I2S protocal and save to SRAM
AudRecorder recorder0(
	.i_rst_n(i_rst_n), 
	.i_clk(i_AUD_BCLK),
	.i_lrc(i_AUD_ADCLRCK),
	.i_start(state_r == S_RECD),
	.i_pause(i_key_0),
	.i_stop(i_key_2),
	.i_data(i_AUD_ADCDAT),
	.o_address(addr_record),
	.o_data(data_record),
	.o_record_time(o_record_time),
	.o_done(recorder_done),
	.o_finish(recorder_finish)
);



// === Top FSM ===
always@(*)begin
	state_w = state_r;
	case (state_r)
		S_IDLE: begin
			state_w = S_I2C;
		end
		S_I2C: begin
			if (i2c_done) begin
				state_w = S_RECD;
			end
		end
		S_RECD: begin
			if (recorder_finish) begin
				state_w = S_PLAY;
			end
		end
		S_PLAY: begin
			state_w = S_PLAY;
		end
	endcase
end

// dataflow
always@(*) begin
	i2c_start_w = i2c_start_r;
	case(state_r)
		S_IDLE: begin
			// start I2C initialization
		end
		S_I2C: begin
			
		end
		S_RECD: begin
			i2c_start_w = 1'b0;
		end
		S_PLAY: begin
			
		end
	endcase	
end

always_ff @(posedge i_clk or negedge i_rst_n) begin
	if (!i_rst_n) begin
		state_r <= S_IDLE;
		i2c_start_r <= 1'b1;
	end
	else begin
		state_r <= state_w;
		i2c_start_r <= i2c_start_w;
	end
end
endmodule
