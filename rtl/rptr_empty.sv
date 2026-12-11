
module rptr_empty #(
    parameter ADDR_WIDTH = 5
)(
    input  logic                  rclk,
    input  logic                  rrst_n,
    input  logic                  r_en,
    input  logic [ADDR_WIDTH:0]   wgray_sync,

    output logic [ADDR_WIDTH-1:0] raddr,
    output logic [ADDR_WIDTH:0]   rgray,
    output logic                  rempty
);

    logic [ADDR_WIDTH:0] rbin;
    logic [ADDR_WIDTH:0] rbin_next;
    logic [ADDR_WIDTH:0] rgray_next;
    logic               rempty_next;

    // Increment read pointer only when FIFO is not empty
    always_comb begin
        rbin_next = rbin + {{ADDR_WIDTH{1'b0}}, (r_en && !rempty)};

        // Binary to Gray conversion
        rgray_next = (rbin_next >> 1) ^ rbin_next;

        // Empty detection
        rempty_next = (rgray_next == wgray_sync);
    end

    // Read pointer and empty flag registers
    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            rbin   <= '0;
            rgray  <= '0;
            rempty <= 1'b1;
        end
        else begin
            rbin   <= rbin_next;
            rgray  <= rgray_next;
            rempty <= rempty_next;
        end
    end

    // Memory read address
    assign raddr = rbin[ADDR_WIDTH-1:0];

endmodule

