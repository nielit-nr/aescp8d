// Chip top: AES128 core (aes128_syn.v) + SCL cp8d IO pads
// Inputs  -> IPAD00 (PADIN = bond pad, OUT1 = to core)
// Outputs -> OTPD01 (IN1 = from core, PAD = bond pad)
// Power pads (PVDD01/PVSS01) are added in pnr/chip_floorplan.tcl
module chip_top (
    input  wire       clk_pad,
    input  wire       rst_n_pad,
    input  wire [7:0] din_pad,
    input  wire       ld_data_pad,
    input  wire       ld_key_pad,
    input  wire       start_pad,
    input  wire       mode_pad,
    output wire [7:0] dout_pad,
    output wire       busy_pad,
    output wire       done_pad
);
    wire       clk, rst_n, ld_data, ld_key, start, mode, busy, done;
    wire [7:0] din, dout;

    // ---------------- input pads ----------------
    SPAD00 u_clk     (.PADIN(clk_pad),     .OUT1(clk));
    SPAD00 u_rst_n   (.PADIN(rst_n_pad),   .OUT1(rst_n));
    SPAD00 u_ld_data (.PADIN(ld_data_pad), .OUT1(ld_data));
    SPAD00 u_ld_key  (.PADIN(ld_key_pad),  .OUT1(ld_key));
    SPAD00 u_start   (.PADIN(start_pad),   .OUT1(start));
    SPAD00 u_mode    (.PADIN(mode_pad),    .OUT1(mode));
    SPAD00 u_din0 (.PADIN(din_pad[0]), .OUT1(din[0]));
    SPAD00 u_din1 (.PADIN(din_pad[1]), .OUT1(din[1]));
    SPAD00 u_din2 (.PADIN(din_pad[2]), .OUT1(din[2]));
    SPAD00 u_din3 (.PADIN(din_pad[3]), .OUT1(din[3]));
    SPAD00 u_din4 (.PADIN(din_pad[4]), .OUT1(din[4]));
    SPAD00 u_din5 (.PADIN(din_pad[5]), .OUT1(din[5]));
    SPAD00 u_din6 (.PADIN(din_pad[6]), .OUT1(din[6]));
    SPAD00 u_din7 (.PADIN(din_pad[7]), .OUT1(din[7]));

    // ---------------- output pads ----------------
    ASPAD00 u_busy  (.IN1(busy), .PAD(busy_pad));
    ASPAD00 u_done  (.IN1(done), .PAD(done_pad));
    ASPAD00 u_dout0 (.IN1(dout[0]), .PAD(dout_pad[0]));
    ASPAD00 u_dout1 (.IN1(dout[1]), .PAD(dout_pad[1]));
    ASPAD00 u_dout2 (.IN1(dout[2]), .PAD(dout_pad[2]));
    ASPAD00 u_dout3 (.IN1(dout[3]), .PAD(dout_pad[3]));
    ASPAD00 u_dout4 (.IN1(dout[4]), .PAD(dout_pad[4]));
    ASPAD00 u_dout5 (.IN1(dout[5]), .PAD(dout_pad[5]));
    ASPAD00 u_dout6 (.IN1(dout[6]), .PAD(dout_pad[6]));
    ASPAD00 u_dout7 (.IN1(dout[7]), .PAD(dout_pad[7]));

    // ---------------- core ----------------
    aes128_top u_core (
        .clk(clk), .rst_n(rst_n), .din(din),
        .ld_data(ld_data), .ld_key(ld_key), .start(start), .mode(mode),
        .dout(dout), .busy(busy), .done(done)
    );
endmodule
