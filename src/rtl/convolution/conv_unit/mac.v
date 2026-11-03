`timescale 1ns / 1ps
`default_nettype none

module mac
#(
    parameter IN1_SIZE = 8,
    parameter IN2_SIZE = 8,
    parameter OUT_SIZE = 16
)
(
    input wire rst_n,
    input wire clk,
    input wire s_axis_op_tvalid,
    input wire s_axis_op_tlast,
    input wire [IN1_SIZE-1:0] s_axis_op1_tdata,
    input wire [IN2_SIZE-1:0] s_axis_op2_tdata,
    output reg m_axis_out_tvalid,
    output reg [OUT_SIZE-1:0] m_axis_out_tdata
);

reg [OUT_SIZE-1:0] aggregator, product;

reg [IN1_SIZE-1:0] op1;
reg [IN2_SIZE-1:0] op2;
reg tlast_reg, tvalid_reg, clr;

always @(posedge clk) begin
    if (~rst_n) begin
        m_axis_out_tvalid <= 0;
        m_axis_out_tdata <= 0;
        aggregator <= 0;
        op1 <= 0;
        op2 <= 0;
        tlast_reg <= 0;
        tvalid_reg <= 0;
        clr <= 0;
    end else begin
        tvalid_reg <= s_axis_op_tvalid;
        tlast_reg <= s_axis_op_tlast & s_axis_op_tvalid;

        if (s_axis_op_tvalid) begin
            op1 <= s_axis_op1_tdata;
            op2 <= s_axis_op2_tdata;
        end
        product <= $signed(op1) * $signed(op2);

        m_axis_out_tvalid <= tlast_reg;
        if (tvalid_reg) begin
            m_axis_out_tdata <= clr ? product : m_axis_out_tdata + product;
            clr <= tlast_reg;
        end
    end
end

endmodule
