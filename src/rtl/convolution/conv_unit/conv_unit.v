`timescale 1ns / 1ps

// conv_unit performs convolution on pixel data from line buffers.
// `line_req` is asserted when the top line buffer is empty and ready to
// accept new data. `latch_line_in` should be asserted until `line_req` is
// deasserted. `pix_out` is the result of the convolution, and `pix_out_valid`
// is asserted for one cycle when `pix_out` is valid.
module conv_unit
#(
    parameter PIX_WIDTH = 8,
    parameter LINE_WIDTH = 16,
    parameter KERN_FRAC_BITS = 4,
    parameter KERN_WIDTH = 3,
    parameter KERN_HEIGHT = 3
)
(
    input clk,
    input rst_n,
    input [KERN_WIDTH*KERN_HEIGHT*PIX_WIDTH-1:0] kern,
    input [LINE_WIDTH*PIX_WIDTH-1:0] line_in,
    input latch_line_in,
    output wire line_req,
    output wire pix_out_valid,
    output wire [PIX_WIDTH-1:0] pix_out
);

reg conv_en, shift_en;
wire [KERN_WIDTH*KERN_HEIGHT*PIX_WIDTH-1:0] frame_to_conv;
wire top_linebuf_empty;
wire [PIX_WIDTH-1:0] linebuf_pix_outs [0:KERN_HEIGHT-1];

assign line_req = top_linebuf_empty;

reg [1:0] state;
localparam IDLE = 0, CONV = 1, SHIFT = 2;

always @ (posedge clk) begin
    if (~rst_n) begin
        state <= IDLE;
        conv_en <= 0;
        shift_en <= 0;
    end else begin
        case (state)
            IDLE: begin
                state <= top_linebuf_empty ? IDLE : CONV;
                conv_en <= ~top_linebuf_empty;
                shift_en <= 0;
            end
            CONV: begin
                if (pix_out_valid) begin
                    state <= SHIFT;
                    conv_en <= 0;
                    shift_en <= 1;
                end
            end
            SHIFT: begin
                state <= IDLE;
                shift_en <= 0;
            end
        endcase
    end
end

linebuf_parallel_load #(
    .PIX_WIDTH(PIX_WIDTH),
    .LINE_WIDTH(LINE_WIDTH),
    .KERN_WIDTH(KERN_WIDTH)
) TopLinebuf (
    .clk(clk),
    .rst_n(rst_n),
    .shift_en(shift_en),
    .latch_line_in(latch_line_in),
    .line_in(line_in),
    .pix_out(linebuf_pix_outs[0]),
    .section_out(frame_to_conv[0 +: KERN_WIDTH*PIX_WIDTH]),
    .buf_empty(top_linebuf_empty)
);

genvar i;
generate
    for (i = 1; i < KERN_HEIGHT; i = i + 1) begin
        linebuf #(
            .PIX_WIDTH(PIX_WIDTH),
            .LINE_WIDTH(LINE_WIDTH),
            .KERN_WIDTH(KERN_WIDTH)
        ) ALowerLinebuf (
            .clk(clk),
            .rst_n(rst_n),
            .shift_en(shift_en),
            .pix_in(linebuf_pix_outs[i-1]),
            .pix_out(linebuf_pix_outs[i]),
            .section_out(frame_to_conv[i*KERN_WIDTH*PIX_WIDTH +: KERN_WIDTH*PIX_WIDTH])
        );
    end
endgenerate

conv_math #(
    .PIX_WIDTH(PIX_WIDTH),
    .KERN_FRAC_BITS(KERN_FRAC_BITS),
    .KERN_WIDTH(KERN_WIDTH),
    .KERN_HEIGHT(KERN_HEIGHT)
) ConvolutionMath (
    .clk(clk),
    .rst_n(rst_n),
    .en(conv_en),
    .kern(kern),
    .img(frame_to_conv),
    .pix_out(pix_out),
    .pix_out_valid(pix_out_valid)
);

endmodule
