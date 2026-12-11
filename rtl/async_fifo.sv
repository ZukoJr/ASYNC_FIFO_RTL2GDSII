
module async_fifo #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 5
)(
    input  logic                  wclk,
    input  logic                  wrst_n,
    input  logic                  w_en,
    input  logic [DATA_WIDTH-1:0] wdata,
    output logic                  wfull,

    input  logic                  rclk,
    input  logic                  rrst_n,
    input  logic                  r_en,
    output logic [DATA_WIDTH-1:0] rdata,
    output logic                  rempty
);

    // Internal signals
    logic [ADDR_WIDTH-1:0] waddr, raddr;

    logic [ADDR_WIDTH:0] wgray, rgray;
    logic [ADDR_WIDTH:0] wgray_sync, rgray_sync;

    logic w_fire, r_fire;

    logic wreset_n, rreset_n;
    logic [1:0] wrst_sync, rrst_sync;

    // Write domain reset synchronizer
    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n)
            wrst_sync <= 2'b00;
        else
            wrst_sync <= {wrst_sync[0], 1'b1};
    end

    assign wreset_n = wrst_sync[1];

    // Read domain reset synchronizer
    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n)
            rrst_sync <= 2'b00;
        else
            rrst_sync <= {rrst_sync[0], 1'b1};
    end

    assign rreset_n = rrst_sync[1];

    // Accepted write and read operations
    assign w_fire = w_en && !wfull;
    assign r_fire = r_en && !rempty;

    // Write pointer
    wptr_full #(
        .ADDR_WIDTH(ADDR_WIDTH)
    ) write_pointer (
        .wclk       (wclk),
        .wrst_n     (wreset_n),
        .w_en       (w_en),
        .rgray_sync (rgray_sync),
        .waddr      (waddr),
        .wgray      (wgray),
        .wfull      (wfull)
    );

    // Read pointer
    rptr_empty #(
        .ADDR_WIDTH(ADDR_WIDTH)
    ) read_pointer (
        .rclk       (rclk),
        .rrst_n     (rreset_n),
        .r_en       (r_en),
        .wgray_sync (wgray_sync),
        .raddr      (raddr),
        .rgray      (rgray),
        .rempty     (rempty)
    );

    // Read pointer synchronization
    sync_r2w #(
        .ADDR_WIDTH(ADDR_WIDTH)
    ) read_to_write (
        .wclk       (wclk),
        .wrst_n     (wreset_n),
        .rgray      (rgray),
        .rgray_sync (rgray_sync)
    );

    // Write pointer synchronization
    sync_w2r #(
        .ADDR_WIDTH(ADDR_WIDTH)
    ) write_to_read (
        .rclk       (rclk),
        .rrst_n     (rreset_n),
        .wgray      (wgray),
        .wgray_sync (wgray_sync)
    );

    // FIFO memory
    fifo_mem #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) memory (
        .wclk  (wclk),
        .w_en  (w_fire),
        .waddr (waddr),
        .wdata (wdata),

        .rclk  (rclk),
        .r_en  (r_fire),
        .raddr (raddr),
        .rdata (rdata)
    );

endmodule

