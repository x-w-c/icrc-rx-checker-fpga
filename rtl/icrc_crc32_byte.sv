`timescale 1ns/1ps

module icrc_crc32_byte #(
    parameter logic [31:0] INIT_VALUE = 32'hFFFF_FFFF,
    parameter logic [31:0] POLY_REV   = 32'hEDB8_8320
) (
    input  logic        clk,
    input  logic        rst_n,

    input  logic        init,
    input  logic [7:0]  in_data,
    input  logic        in_valid,
    input  logic        in_last,

    output logic [31:0] icrc,
    output logic        icrc_valid,
    output logic [31:0] crc_state
);

    logic [31:0] crc_q;

    function automatic logic [31:0] crc32_next_byte(
        input logic [31:0] crc_in,
        input logic [7:0]  data
    );
        logic [31:0] c;
        begin
            c = crc_in ^ {24'h0, data};
            for (int i = 0; i < 8; i++) begin
                if (c[0]) begin
                    c = (c >> 1) ^ POLY_REV;
                end else begin
                    c = c >> 1;
                end
            end
            return c;
        end
    endfunction

    assign crc_state = crc_q;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            crc_q     <= INIT_VALUE;
            icrc      <= 32'h0;
            icrc_valid <= 1'b0;
        end else begin
            icrc_valid <= 1'b0;

            if (init) begin
                crc_q <= INIT_VALUE;
            end else if (in_valid) begin
                crc_q <= crc32_next_byte(crc_q, in_data);

                if (in_last) begin
                    icrc       <= ~crc32_next_byte(crc_q, in_data);
                    icrc_valid <= 1'b1;
                end
            end
        end
    end

endmodule
