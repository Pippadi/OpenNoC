`timescale 1ns / 1ps
`default_nettype none

module conv_math
#(
    parameter PIX_WIDTH = 8,
    parameter KERN_FRAC_BITS = 4,
    parameter KERN_WIDTH = 3,
    parameter KERN_HEIGHT = 3
)
(
    input wire clk,
    input wire rst_n,
    input wire en,
    input wire [KERN_WIDTH*KERN_HEIGHT*PIX_WIDTH-1:0] kern,
    input wire [KERN_WIDTH*KERN_HEIGHT*PIX_WIDTH-1:0] img,
    output wire [PIX_WIDTH-1:0] pix_out,
    output wire pix_out_valid
);

reg [1:0] state;
localparam IDLE = 0, PROCESSING = 1, WAITING = 2;

reg [$clog2(KERN_WIDTH*KERN_HEIGHT+1)-1:0] i;

reg mac_ops_tvalid, mac_ops_tlast;
reg [PIX_WIDTH-1:0] op1, op2;
wire [2*PIX_WIDTH-1:0] mac_out;
wire mac_out_valid;

mac #(
    .IN1_SIZE(PIX_WIDTH+2),
    .IN2_SIZE(PIX_WIDTH+2),
    .OUT_SIZE(2*PIX_WIDTH)
) MACUnit (
    .clk(clk),
    .rst_n(rst_n),
    .s_axis_op_tvalid(mac_ops_tvalid),
    .s_axis_op_tlast(mac_ops_tlast),
    .s_axis_op1_tdata(op1),
    .s_axis_op2_tdata(op2),
    .m_axis_out_tdata(mac_out),
    .m_axis_out_tvalid(mac_out_valid)
);

// Adjust for fixed-point scaling
assign pix_out = mac_out >> KERN_FRAC_BITS;
assign pix_out_valid = mac_out_valid;

always @(posedge clk) begin
    if (~rst_n) begin
        state <= IDLE;
        i <= 0;
        mac_ops_tvalid <= 0;
        mac_ops_tlast <= 0;
        op1 <= 0;
        op2 <= 0;
    end else begin
        case (state)
            IDLE: begin
                state <= en ? PROCESSING : IDLE;
                mac_ops_tlast <= 0;
                mac_ops_tvalid <= en;
                i <= 0;
            end
            PROCESSING: begin
                mac_ops_tlast <= i == KERN_WIDTH*KERN_HEIGHT-1;
                op1 <= {{2{kern[(i+1)*PIX_WIDTH-1]}}, kern[(i*PIX_WIDTH)+:PIX_WIDTH]};
                op2 <= {2'b0, img[(i*PIX_WIDTH)+:PIX_WIDTH]};

                if (i == KERN_WIDTH*KERN_HEIGHT) begin
                    i <= 0;
                    state <= WAITING;
                    mac_ops_tvalid <= 0;
                end else begin
                    mac_ops_tvalid <= 1;
                    i <= i + 1;
                end
            end
            WAITING: state <= mac_out_valid ? IDLE : WAITING; // Wait for MACs to finish
        endcase
    end
end

endmodule
