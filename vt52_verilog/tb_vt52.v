`default_nettype none
`timescale 1ns/1ns

module tb_vt52;

	reg clk = 0;
	reg reset = 1;

	initial begin
		$dumpfile("dump.vcd");
		$dumpvars();

		#10000;
		reset <= 0;

//		#50000000;
		#100000000;
		$finish;
	end

	reg [6:0] charrom[0:1024-1];
	initial $readmemh("vt52char.rom", charrom);
	wire [9:0] charaddr = {do, ac[2:0]};
	wire [6:0] cd = charrom[charaddr];

	initial begin
		@(negedge vt52_time.vert);
		@(negedge vt52_time.vert);
		vt52_data.mem[0] <= 'o101;
		vt52_data.mem[1] <= 'o102;
	end
/*
	initial begin : initmem
		integer i;
		for(i = 0; i < 2048; i = i + 1)
			vt52_data.mem[i] <= 'o41;
	end
*/

	wire a;
	wire b;
	wire c;
	wire d;
	wire e;
	wire f;
	wire g;
	wire h;
	wire b_osc;
	wire t2;
	wire te;
	wire tf;
	wire tg;
	wire th;
	wire tj;
	wire tw;
	wire tsc;
	wire sync;
	wire auto_inc_x;
	wire [6:0] di;
	wire vsr_ld;
	wire cursor_ld;
	wire [6:0] breg;
	wire scff;
	wire zcav;
	wire svid;
	wire irom;
	wire m2b;
	wire flag;
	wire mode1;
	wire muxa;
	wire muxb;
	wire [6:0] ac;
	wire [6:0] do;
	vt52_data vt52_data(.clk(clk), .reset(reset),
		.a(a),
		.b(b),
		.c(c),
		.d(d),
		.e(e),
		.f(f),
		.g(g),
		.h(h),
		.b_osc(b_osc),
		.t2(t2),
		.te(te),
		.tf(tf),
		.tg(tg),
		.th(th),
		.tj(tj),
		.tw(tw),
		.tsc(tsc),
		.sync(sync),
		.auto_inc_x(auto_inc_x),
		.di(di),
		.vsr_ld(vsr_ld),
		.cursor_ld(cursor_ld),
		.breg(breg),
		.cd(cd),
		.scff(scff),
		.zcav(zcav),
		.svid(svid),
		.irom(irom),
		.m2b(m2b),
		.flag(flag),
		.mode1(mode1),
		.muxa(muxa),
		.muxb(muxb),
		.ac(ac),
		.do(do)
	);
	vt52_time vt52_time(.clk(clk), .reset(reset),
		.a(a),
		.b(b),
		.c(c),
		.d(d),
		.e(e),
		.f(f),
		.g(g),
		.h(h),
		.b_osc(b_osc),
		.t2(t2),
		.te(te),
		.tf(tf),
		.tg(tg),
		.th(th),
		.tj(tj),
		.tw(tw),
		.tsc(tsc),
		.sync(sync),
		.auto_inc_x(auto_inc_x),
		.di(di),
		.vsr_ld(vsr_ld),
		.cursor_ld(cursor_ld),
		.breg(breg),
		.scff(scff),
		.zcav(zcav),
		.svid(svid),
		.irom(irom),
		.m2b(m2b),
		.flag(flag),
		.mode1(mode1),
		.muxa(muxa),
		.muxb(muxb),
		.ac(ac),
		.do(do)
	);

	always
		#36 clk <= ~clk;

endmodule
