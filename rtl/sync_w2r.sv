
module sync_w2r #(
    parameter ADDR_WIDTH = 5
)(
    input  logic                  rclk,
    input  logic                  rrst_n,
    input  logic [ADDR_WIDTH:0]    wgray,
    output logic [ADDR_WIDTH:0]   wgray_sync
);

    logic [ADDR_WIDTH:0] sync_ff1;

    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            sync_ff1   <= '0;
            wgray_sync <= '0;
        end
        else begin
            sync_ff1   <= wgray;
            wgray_sync <= sync_ff1;
        end
    end

endmodule
