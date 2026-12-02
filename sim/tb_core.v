`timescale 1ns/1ps
module tb;
  reg clk=0, rst_n=0, ld_data=0, ld_key=0, start=0, mode=0; reg [7:0] din=0;
  wire [7:0] dout; wire busy, done;
  aes128_core dut(.clk(clk),.rst_n(rst_n),.din(din),.ld_data(ld_data),.ld_key(ld_key),
                  .start(start),.mode(mode),.dout(dout),.busy(busy),.done(done));
  always #5 clk = ~clk;
  integer i, errs=0, cyc;
  reg [127:0] r;
  task ldk(input [127:0] k); begin
    for (i=0;i<16;i=i+1) begin @(negedge clk); din=k[127-8*i -: 8]; ld_key=1; @(negedge clk); ld_key=0; end end endtask
  task run(input [127:0] blk, input m, output [127:0] res); begin
    for (i=0;i<16;i=i+1) begin @(negedge clk); din=blk[127-8*i -: 8]; ld_data=1; @(negedge clk); ld_data=0; end
    @(negedge clk); mode=m; start=1; @(negedge clk); start=0; cyc=1;
    while(!done) begin @(negedge clk); cyc=cyc+1; end
    for (i=0;i<16;i=i+1) begin res[127-8*i -: 8]=dout; @(negedge clk); din=0; ld_data=1; @(negedge clk); ld_data=0; end
  end endtask
  task chk(input [127:0] k, input [127:0] p, input [127:0] c); reg [127:0] o; begin
    ldk(k);
    run(p,0,o); if (o!==c) begin errs=errs+1; $display("ENC FAIL %h -> %h exp %h",p,o,c); end else $display("enc ok  cycles=%0d",cyc);
    run(c,1,o); if (o!==p) begin errs=errs+1; $display("DEC FAIL %h -> %h exp %h",c,o,p); end else $display("dec ok  cycles=%0d",cyc);
  end endtask
  initial begin
    #23 rst_n=1;
    chk(128'h000102030405060708090a0b0c0d0e0f,128'h00112233445566778899aabbccddeeff,128'h69c4e0d86a7b0430d8cdb78070b4c55a);
    chk(128'h2b7e151628aed2a6abf7158809cf4f3c,128'h3243f6a8885a308d313198a2e0370734,128'h3925841d02dc09fbdc118597196a0b32);
    chk(128'h2b7e151628aed2a6abf7158809cf4f3c,128'h6bc1bee22e409f96e93d7e117393172a,128'h3ad77bb40d7a3660a89ecaf32466ef97);
    chk(128'h00000000000000000000000000000000,128'h00000000000000000000000000000000,128'h66e94bd4ef8a2c3b884cfa59ca342b2e);
    if (errs==0) $display("ALL PASS"); else $display("FAILURES: %0d",errs);
    $finish;
  end
endmodule
