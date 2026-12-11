
module sync_r2w #(
    parameter ADDR_WIDTH = 5
)(
    input  logic                  wclk,
    input  logic                  wrst_n,
    input  logic [ADDR_WIDTH:0]    rgray,
    output logic [ADDR_WIDTH:0]   rgray_sync
);

    logic [ADDR_WIDTH:0] sync_ff1;

    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            sync_ff1   <= '0;
            rgray_sync <= '0;
        end
        else begin
            sync_ff1   <= rgray;
            rgray_sync <= sync_ff1;
        end
    end

endmodule
