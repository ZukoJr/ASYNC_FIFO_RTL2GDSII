
module wptr_full #(
    parameter ADDR_WIDTH = 5
)(
    input  logic                  wclk,
    input  logic                  wrst_n,
    input  logic                  w_en,
    input  logic [ADDR_WIDTH:0]   rgray_sync,

    output logic [ADDR_WIDTH-1:0] waddr,
    output logic [ADDR_WIDTH:0]   wgray,
    output logic                  wfull
);

    logic [ADDR_WIDTH:0] wbin;
    logic [ADDR_WIDTH:0] wbin_next;
    logic [ADDR_WIDTH:0] wgray_next;
    logic               wfull_next;

    // Increment write pointer only when FIFO is not full
    always_comb begin
        wbin_next = wbin + {{ADDR_WIDTH{1'b0}}, (w_en && !wfull)};

        // Binary to Gray conversion
        wgray_next = (wbin_next >> 1) ^ wbin_next;

        // Full detection: invert the two MSBs
        wfull_next = (wgray_next ==
                    {~rgray_sync[ADDR_WIDTH:ADDR_WIDTH-1],
                      rgray_sync[ADDR_WIDTH-2:0]});
    end

    // Write pointer and full flag registers
    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            wbin  <= '0;
            wgray <= '0;
            wfull <= 1'b0;
        end
        else begin
            wbin  <= wbin_next;
            wgray <= wgray_next;
            wfull <= wfull_next;
        end
    end

    // Memory write address
    assign waddr = wbin[ADDR_WIDTH-1:0];

endmodule
