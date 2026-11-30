module vt52_data(
	input wire clk,
	input wire reset,

	input wire a,
	input wire b,
	input wire c,
	input wire d,
	input wire e,
	input wire f,
	input wire g,
	input wire h,

	input wire b_osc,
	input wire t2,
	input wire te,
	input wire tf,
	input wire tg,
	input wire th,
	input wire tj,
	input wire tw,
	input wire tsc,
	input wire sync,
	input wire auto_inc_x,
	input wire [6:0] di,
	input wire vsr_ld,
	input wire cursor_ld,
	input wire [6:0] breg,

	input wire [6:0] cd,

	output wire scff,
	output wire zcav,
	output wire svid,
	output wire irom,
	output wire m2b,
	output reg flag,
	output wire mode1,
	output wire muxa,
	output wire muxb,
	output reg [6:0] ac,
	output wire [6:0] do
);
	// memory
	reg [6:0] mb;
	reg b_cursor;
	wire remap = y[2] & y[3] | x[6];
	wire [10:0] adr =
		remap ? {page, 2'b11, y[1:0], y[3:2], x[3:0]} : {page, y, x[5:0]};
	reg [6:0] mem[0:2048-1];
	wire [6:0] memout = mem[adr];
	always @(negedge t2) begin
		mb <= mem[adr];
		b_cursor <= cursor;
	end
	always @(ld_ram or t2) if(ld_ram) mem[adr] <= di;




	// decoding
	wire [2:0] bcd = {b, c, d};
	wire [3:0] abcd = {a, b, c, d};
	wire [3:0] efgh = {e, f, g, h};

	wire sel_e = te & ~a & e;
	wire sel_f = tf & ~a & f;
	wire sel_ga = ~a & g;
	wire sel_gb = th & ~a & g;
	wire sel_0 = tw & ~a & ~e & ~f & ~g & ~h;

	wire bcd0 = bcd == 0;
	wire bcd1 = bcd == 1;
	wire bcd2 = bcd == 2;
	wire bcd3 = bcd == 3;
	wire bcd4 = bcd == 4;
	wire bcd5 = bcd == 5;
	wire bcd6 = bcd == 6;
	wire bcd7 = bcd == 7;

	wire zxzy = sel_e & bcd0;
	wire cx8 = sel_e & bcd1;
	wire ixdy = sel_e & bcd2;
	wire ix = sel_e & bcd3 | ixdy | auto_inc_x;
	wire zac = sel_e & bcd4;
	wire m1 = sel_e & bcd5;
	wire zx = sel_e & bcd6 | zxzy;
	wire m0 = sel_e & bcd7;

	wire dxdy = sel_f & bcd0;
	wire ia = sel_f & bcd1;
	wire ia1 = sel_f & bcd2;
	wire iy = sel_f & bcd3;
	wire dy = sel_f & bcd4 | dxdy | ixdy;
	assign irom = sel_f & bcd5;
	wire dx = sel_f & bcd6 | dxdy;
	wire dac = sel_f & bcd7;

	wire m2ac = sel_gb & bcd0;
	wire ac2m = sel_ga & bcd1;
	wire m2u = sel_gb & bcd2;
	wire b2m = sel_ga & bcd3;
	wire m2x = sel_gb & bcd4;
	wire u2m = sel_ga & bcd5;
	assign m2b = sel_gb & bcd6;
	wire graphic = sel_ga & bcd7;

	assign scff = sel_0 & bcd0;
	assign svid = sel_0 & bcd1;
	wire b2y = sel_0 & bcd2;
	wire cbff = sel_0 & bcd3;
	assign zcav = sel_0 & bcd4;
	wire lpb = sel_0 & bcd5;
	wire epr = sel_0 & bcd6;
	wire hpr_zy = sel_0 & bcd7;

	wire zy = hpr_zy | zxzy;
	assign muxa = u2m | ac2m;
	assign muxb = u2m | b2m;

	reg m2u_ff;
	always @(*) begin
		if(m2u) m2u_ff <= 1;
		if(te) m2u_ff <= 0;
	end

	reg ruf;
	// TODO

	reg bell = 0;
	always @(posedge cbff)
		bell <= ~bell;

	reg done_ff;
	always @(*) begin
		if(ld_ram) done_ff <= 1;
		if(te & ~a) done_ff <= 0;
	end

	reg write_ff;
	always @(*) if(tg) write_ff <= 0;
	always @(posedge tw) write_ff <= muxa | muxb | ~done_ff&a&(mode1|~ac_lt_ram);
	wire ld_ram = write_ff;

	// TODO: check logic levels, input should be high for low output
	wire csf = 0;
	wire key_click = 0;
	wire x60hz = 1;
	wire ccfl = 0;
	wire cop = 1;	// no idea what this is
	wire eoc = 0;
	wire ut = 0;
	wire ur = 0;
	wire key_up = 0;
	always @(*)
		case({mode1,bcd})
		4'b0000: flag <= ~csf;
		4'b0001: flag <= tab;
		4'b0010: flag <= key_click;
		4'b0011: flag <= x60hz;
		4'b0100: flag <= ccfl;
		4'b0101: flag <= cop;
		4'b0110: flag <= eoc | ut;
		4'b0111: flag <= tsc;
		4'b1000: flag <= ur;
		4'b1001: flag <= ac2m | ac_eq_ram;
		4'b1010: flag <= ac_lt_ram;
		4'b1011: flag <= adx;
		4'b1100: flag <= ac_eq_ram;
		4'b1101: flag <= 1;
		4'b1110: flag <= ~sync;
		4'b1111: flag <= key_up;
		endcase

	reg mode;
	wire mode0 = ~mode;
	assign mode1 = mode;
	always @(*) begin
		if(m0) mode <= 0;
		if(m1) mode <= 1;
	end




	// data path
	wire iac = ia | ia1 | (te & a & mode0);
	assign do = mb;

	always @(*) begin
		if(m2ac) ac <= do;
		if(zac) ac <= 0;
	end
	always @(negedge iac) ac <= ac + 1;
	always @(negedge dac) ac <= ac - 1;
	always @(negedge zcav) ac <= ac - 7'b10000;

	reg [6:0] xreg;
	reg x8;
	always @(*) begin
		if(zx) begin
			xreg <= 0;
			x8 <= 0;
		end
		if(m2x) xreg <= do;
	end
	always @(negedge ix) xreg <= xreg + 1;
	always @(negedge dx) xreg <= xreg - 1;
	always @(negedge cx8) x8 <= ~x8;
	wire [6:0] x;
	assign x[2:0] = xreg;
	assign x[3] = xreg[3] ^ x8;
	assign x[6:4] = xreg[6:4];

	// Y register is one bit larger for 24 lines
	reg [4:0] yreg;
	always @(*) begin
		if(b2y) yreg <= breg;
		if(zy) yreg <= 0;
	end
	always @(negedge iy) yreg <= yreg + 1;
	always @(negedge dy) yreg <= yreg - 1;
	wire [3:0] y = yreg[4:1];
	wire page = yreg[0];

	wire ac_eq_ram = ac == do;
	wire ac_lt_ram = ac < do;
	wire cursor = ac == x;
	wire adx = ~cursor;
	wire tab = ~(&ac[2:0]);

	reg [7:0] vsr;
	wire vsr_in = cursor_ld & b_cursor;
	always @(posedge b_osc) begin
		if(vsr_ld)
			vsr <= {1'b0, cd};
		else
			vsr <= {vsr[6:0], vsr_in};
	end
	wire vid_z = vsr[7];
endmodule

module vt52_time(
	input wire clk,
	input wire reset,

	output wire a,
	output wire b,
	output wire c,
	output wire d,
	output wire e,
	output wire f,
	output wire g,
	output wire h,

	output wire b_osc,
	output wire t2,
	output wire te,
	output wire tf,
	output wire tg,
	output wire th,
	output wire tj,
	output wire tw,
	output reg tsc,
	output reg sync,
	output wire auto_inc_x,
	output reg [6:0] di,
	output wire vsr_ld,
	output wire cursor_ld,
	output reg [6:0] breg,

	input wire scff,
	input wire zcav,
	input wire svid,
	input wire irom,
	input wire m2b,
	input wire flag,
	input wire mode1,
	input wire muxa,
	input wire muxb,
	input wire [6:0] ac,
	input wire [6:0] do
);

	// TODO: DIS OSC and EXT
	assign b_osc = clk;
	wire init = reset;	// i guess this makes sense/

	// timing state shift reg
	reg [7:0] shiftreg;
	wire shift_in = ~(&shiftreg);
	always @(posedge b_osc) begin
		shiftreg <= {shiftreg[6:0], shift_in};
		if(init)
			shiftreg <= 0;
	end
	assign te = ~shiftreg[0] & ~en_cycle;
	assign tf = ~shiftreg[1] & ~en_cycle;
	assign tg = ~shiftreg[2] & en_cycle;
	assign th = ~shiftreg[3] & en_cycle;
	assign tj = ~shiftreg[5] & en_cycle;
	assign tw = ~shiftreg[6] & ~en_cycle;
	assign t2 = ~shiftreg[1];
	wire clk_cnt1 = ~shiftreg[7];
	wire en_cycle = cnt1[0];

	// top of screen flag
	always @(*) begin
		if(clk_cnt23) tsc <= 1;
		if(init) tsc <= 0;
	end
	always @(negedge cnt5[3]) tsc <= 0;

	// counter 1
	wire [3:0] cnt1;
	wire cnt1_ld = cnt1[3] & cnt1[0];
	wire b9600 = cnt1[2];
	wire clk_cnt23 = cnt1[3];
	bincnt_74161 xcnt1(.clr(init), .clk(clk_cnt1), .ld(cnt1_ld),
		.cnt_cry_en(1'b1),
		.d(4'b0), .r(cnt1));

	// counter 2,3,4
	// note that for these three counters
	// the bits are rotated in the schematic! 0,3,2,1 instead of 3,2,1,0
	// we don't do that here
	wire [3:0] cnt2;
	wire [3:0] cnt3;
	wire [3:0] cnt4;
	biquicnt xcnt2(.clk(clk_cnt23), 
		.clr(~tsc),
		.o(cnt2));
	wire horiz = cnt2[3];

	bincnt xcnt3(.clk(clk_cnt23), 
		.clr(~tsc),
		.o(cnt3));
	wire b4800 = cnt3[0];
	wire b2400 = cnt3[1];
	wire b1200 = cnt3[2];
	wire b600 = cnt3[3];

	wire clk_cnt4 = cnt3[3];
	bincnt xcnt4(.clk(clk_cnt4), 
		.clr(~tsc),
		.o(cnt4));
	wire b300 = cnt4[0];
	wire b150 = cnt4[1];
	wire b75 = cnt4[2];

	// counter 5
	wire [3:0] cnt5;
	wire cnt5_cryout;
	wire clk_cnt5 = ~cnt4[3];
	bincnt_74161 xcnt5(.clr(init), .clk(clk_cnt5), .ld(cnt5_cryout),
		.cnt_cry_en(1'b1),
		.d(4'b0110),	// 60hz
		.r(cnt5), .co(cnt5_cryout));

	// 110 baud counter
	wire [3:0] cnt6;
	wire cnt6_ld;
	wire clk_cnt6 = cnt3[2];
	bincnt_74161 xcnt6(.clr(init), .clk(clk_cnt6), .ld(cnt6_ld),
		.cnt_cry_en(1'b1),
		.d(4'b0101),
		.r(cnt6), .co(cnt6_ld));
	wire b110 = cnt6[3];

	always @(*) if(clk_cnt23) sync <= 0;
	always @(negedge horiz) sync <= 1;

	reg fly;
	always @(*)
		if(cnt1[1]) begin
			if(sync)
				fly <= 1;
			if(cnt2[1])
				fly <= 0;
		end

	// cursor flip flop
	reg cff;
	always @(*) begin
		if(scff) cff <= 1;
		if(zcav) cff <= 0;
	end

	// video flip flop
	reg vid;
	always @(*) begin
		if(svid) vid <= 1;
		if(zcav | init) vid <= 0;
	end

	assign auto_inc_x = ~fly & vid & t2;


	reg vsr_ld_ff;
	wire clk_vsr_ld = shiftreg[1];
	always @(posedge clk_vsr_ld or init) begin
		if(clk_vsr_ld)
			vsr_ld_ff <= ~fly & vid;
		if(init)
			vsr_ld_ff <= 0;
	end
	assign vsr_ld = ~cff & vsr_ld_ff & ~clk_vsr_ld;
	assign cursor_ld = cff & vsr_ld_ff;


	wire vert = ~cnt4[2] & cnt4[3] & cnt5_cryout;


	// UART, DI and B
	always @(posedge m2b)
		breg <= do;

wire ctrl_key = 0;
	wire [6:0] rd = 0;
	wire en_cd = ~cff | mode1;
	always @(*)
		case({muxb,muxa})
		2'b00: di <= {{2{en_cd}}&romdata[6:5], romdata[4:0]};
		2'b01: di <= {ac[6] & ~ctrl_key, ac[5:0]};
		2'b10: di <= breg;
		2'b11: di <= rd;
		endcase


	// ROM
	reg [7:0] rom[0:1023];
	wire [7:0] romdata = rom[pc];
	assign a = romdata[7];
	assign b = romdata[6];
	assign c = romdata[5];
	assign d = romdata[4];
	assign e = romdata[3];
	assign f = romdata[2];
	assign g = romdata[1];
	assign h = romdata[0];
	initial $readmemh("vt52.rom", rom);
	wire [9:0] pc;
	reg flag_test_ff;
	wire pc_clk = ~(th | tj&flag_test_ff);
	reg ld_pc;
	wire pc_co1, pc_co2;
	always @(posedge pc_clk) begin
		ld_pc <= flag;
		if(~flag_test_ff)
			ld_pc <= 0;
	end
	always @(*) begin
		if(init | te)
			flag_test_ff <= 0;
		if(tw & h & ~a)
			flag_test_ff <= 1;
		if(~flag_test_ff)
			ld_pc <= 0;
	end
	bincnt_74161 pc1(.clr(init), .clk(pc_clk), .ld(ld_pc),
		.cnt_cry_en(1'b1),
		.d(romdata[3:0]),
		.r(pc[3:0]), .co(pc_co1));
	bincnt_74161 pc2(.clr(init), .clk(pc_clk), .ld(ld_pc),
		.cnt_cry_en(pc_co1),
		.d(romdata[7:4]),
		.r(pc[7:4]), .co(pc_co2));
	reg pc_d8;
	reg pc_d9;
	wire cnt_bank = (pc_co2 & th) | irom;
	always @(init or cnt_bank) begin
		if(init) begin
			pc_d8 <= 0;
			pc_d9 <= 0;
		end
	end
	always @(posedge cnt_bank) pc_d8 <= ~pc_d8;
	always @(negedge pc_d8) pc_d9 <= ~pc_d9;

	wire [1:0] unused;
	bincnt_74161 pc3(.clr(init), .clk(pc_clk), .ld(ld_pc),
		.cnt_cry_en(pc_co2),
		.d({2'b0, pc_d9, pc_d8}),
		.r({unused, pc[9:8]}));
endmodule

// very inaccurate. good enough for me
module bincnt_74161(
	input wire clr,
	input wire clk,
	input wire ld,
	input wire [3:0] d,
	input wire cnt_cry_en,
	output reg [3:0] r,
	output wire co
);
	assign co = &r & cnt_cry_en;
	always @(posedge clk) begin
		if(cnt_cry_en)
			r <= r + 1;
		if(ld)
			r <= d;
	end
	always @(clr or clk) if(clr) r <= 0;
endmodule

module bincnt(input wire clk,
	input wire clr,
	output reg [3:0] o
);
	always @(negedge clk) o <= o + 1;
	always @(clr or clk) if(clr) o <= 0;
endmodule

module biquicnt(input wire clk,
	input wire clr,
	output reg [3:0] o
);
	always @(negedge clk) begin
		o <= 0;
		case(o)
		4'b0000: o <= 4'b0001;
		4'b0001: o <= 4'b0010;
		4'b0010: o <= 4'b0011;
		4'b0011: o <= 4'b0100;
		4'b0100: o <= 4'b1000;
		4'b1000: o <= 4'b1001;
		4'b1001: o <= 4'b1010;
		4'b1010: o <= 4'b1011;
		4'b1011: o <= 4'b1100;
		4'b1100: o <= 4'b0000;
		endcase
	end
	always @(clr or clk) if(clr) o <= 0;
endmodule
