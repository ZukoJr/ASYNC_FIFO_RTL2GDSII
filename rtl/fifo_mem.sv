
module fifo_mem #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 5
)(
    input  logic                  wclk,
    input  logic                  w_en,
    input  logic [ADDR_WIDTH-1:0] waddr,
    input  logic [DATA_WIDTH-1:0] wdata,

    input  logic                  rclk,
    input  logic                  r_en,
    input  logic [ADDR_WIDTH-1:0] raddr,
    output logic [DATA_WIDTH-1:0] rdata
);

    // FIFO storage: 2^ADDR_WIDTH locations
    logic [DATA_WIDTH-1:0] mem [0:(1<<ADDR_WIDTH)-1];

    // Write operation
    always_ff @(posedge wclk) begin
        if (w_en)
            mem[waddr] <= wdata;
    end

    // Registered read operation
    always_ff @(posedge rclk) begin
        if (r_en)
            rdata <= mem[raddr];
    end

endmodule

