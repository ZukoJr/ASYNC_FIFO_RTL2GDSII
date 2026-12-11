`timescale 1ns/1ps
// Self-checking testbench for async_fifo (plain SystemVerilog, runs on iverilog + GTKWave)
//   * queue-style reference model (data + order), flag safety/liveness checks
//   * directed + random tests, manual coverage counters printed at the end
// Run:  iverilog -g2012 -o sim.vvp -f files.f tb_async_fifo.sv && vvp sim.vvp
//       gtkwave async_fifo.vcd
module tb_async_fifo;

  localparam DW = 32;
  localparam AW = 5;
  localparam DEPTH = 1 << AW;
  localparam STALE_MAX = 8;
  localparam SPEC_BURST = 120;

  // ---------------- clocks (override: +WCLK_MHZ=50 +RCLK_MHZ=200) ----------------
  real wmhz = 100.0, rmhz = 75.0;
  reg wclk = 0, rclk = 0;
  initial begin
    if ($value$plusargs("WCLK_MHZ=%f", wmhz)) ;
    if ($value$plusargs("RCLK_MHZ=%f", rmhz)) ;
    $display("Clocks: wclk=%0.1f MHz  rclk=%0.1f MHz", wmhz, rmhz);
    fork
      forever #(500.0/wmhz) wclk = ~wclk;
      forever #(500.0/rmhz) rclk = ~rclk;
    join_none
  end

  // ---------------- DUT ----------------
  reg              wrst_n = 0, rrst_n = 0;
  reg              w_en = 0, r_en = 0;
  reg  [DW-1:0]    wdata = 0;
  wire [DW-1:0]    rdata;
  wire             wfull, rempty;

  async_fifo #(.DATA_WIDTH(DW), .ADDR_WIDTH(AW)) dut (
    .wclk(wclk), .wrst_n(wrst_n), .w_en(w_en), .wdata(wdata), .wfull(wfull),
    .rclk(rclk), .rrst_n(rrst_n), .r_en(r_en), .rdata(rdata), .rempty(rempty));

  // waveform only on request (full-hierarchy VCD makes long runs very slow): vvp sim.vvp +VCD
  initial if ($test$plusargs("VCD")) begin
    $dumpfile("async_fifo.vcd");
    $dumpvars(0, tb_async_fifo);
  end

  // ---------------- bookkeeping ----------------
  integer errors = 0;
  integer n_pass = 0;
  task err(input [8*64-1:0] msg);
    begin
      errors = errors + 1;
      if (errors <= 20) $display("[%0t] ERROR: %0s", $time, msg);
    end
  endtask
  task check(input cond, input [8*64-1:0] msg);
    begin if (!cond) err(msg); end
  endtask

  // reference model: circular buffer of everything written but not yet read
  reg [DW-1:0] mdl [0:255];
  integer m_wr = 0, m_rd = 0;          // running counters
  integer wr_total = 0, rd_total = 0;
  function integer occ_f(input integer dummy);
    occ_f = m_wr - m_rd;
  endfunction

  // ---------------- coverage counters ----------------
  integer hist [0:DEPTH];
  integer c_ovf = 0, c_udf = 0;
  integer c_t01 = 0, c_t10 = 0, c_t3132 = 0, c_t3231 = 0;
  integer c_wwrap = 0, c_rwrap = 0;
  integer c_wc_ne = 0, c_wc_mid = 0, c_wc_nf = 0;     // write accepted while reader active, by fill level
  integer c_rc_ne = 0, c_rc_mid = 0, c_rc_nf = 0;     // read accepted while writer active
  integer b120_min_stall = 9999;
  integer c_b120 = 0, c_b120_nostall = 0, c_b32 = 0, c_rb32 = 0;
  integer c_d_zero = 0, c_d_ones = 0, c_d_a5 = 0, c_d_5a = 0, c_d_w1 = 0, c_d_w0 = 0, c_d_rnd = 0;
  integer c_rst_empty = 0, c_rst_part = 0, c_rst_full = 0;
  integer c_rate [0:8];
  integer prev_occ = 0;
  integer w_idle = 100, r_idle = 100, w_cls = 2, r_cls = 2;   // idle gap / rate class tracking
  integer k;
  initial begin
    for (k = 0; k <= DEPTH; k = k + 1) hist[k] = 0;
    for (k = 0; k < 9; k = k + 1) c_rate[k] = 0;
  end

  function integer popcnt(input [DW-1:0] v);
    integer i;
    begin popcnt = 0; for (i = 0; i < DW; i = i + 1) popcnt = popcnt + v[i]; end
  endfunction

  task note_occ;                       // call after every model push/pop
    integer o;
    begin
      o = m_wr - m_rd;
      if (o >= 0 && o <= DEPTH) hist[o] = hist[o] + 1;
      if (prev_occ == 0 && o == 1)          c_t01   = c_t01 + 1;
      if (prev_occ == 1 && o == 0)          c_t10   = c_t10 + 1;
      if (prev_occ == DEPTH-1 && o == DEPTH) c_t3132 = c_t3132 + 1;
      if (prev_occ == DEPTH && o == DEPTH-1) c_t3231 = c_t3231 + 1;
      prev_occ = o;
    end
  endtask

  function integer gap_cls(input integer idle);
    gap_cls = (idle == 0) ? 0 : (idle <= 3) ? 1 : 2;
  endfunction

  // ---------------- write side: driver + monitor + checks ----------------
  integer w_left = 0, w_prob = 100, w_pat = 0, w_retry = 1, w_idx = 0;
  reg [DW-1:0] w_base = 0;
  integer wgood = 0, w_stale = 0;
  integer w_run_acc = 0, w_run_stall = 0;
  reg w_run = 0;
  reg [AW:0] prev_wgray = 0;

  function [DW-1:0] gen_data(input integer pat, input integer idx, input [DW-1:0] base);
    begin
      case (pat)
        1: gen_data = 32'h0;
        2: gen_data = 32'hFFFFFFFF;
        3: gen_data = 32'hA5A5A5A5;
        4: gen_data = 32'h5A5A5A5A;
        5: gen_data = 32'h1 << (idx % DW);
        6: gen_data = ~(32'h1 << (idx % DW));
        7: gen_data = base + idx;
        default: gen_data = $urandom;
      endcase
    end
  endfunction

  reg w_acc;
  integer wocc;
  always @(posedge wclk) begin : wr_side
    if (!wrst_n) begin
      wgood = 0; w_stale = 0; w_run = 0; w_run_acc = 0; w_run_stall = 0; w_idle = 100;
      if (wfull === 1'b1) err("wfull not 0 while wrst_n low");
      prev_wgray = 0;
      w_en <= #1 1'b0;
    end else begin
      if (wgood < 2) begin                 // DUT releases its internal reset 2 clocks after wrst_n
        wgood = wgood + 1;
        prev_wgray = dut.wgray;
        w_en <= #1 1'b0;
      end else begin
        // ---------- monitor (values sampled just before this edge) ----------
        wocc  = m_wr - m_rd;
        w_acc = (w_en === 1'b1) && !wfull;
        if (wfull !== 1'b0 && wfull !== 1'b1) err("wfull is X");
        if (w_en && wfull) c_ovf = c_ovf + 1;
        if (wocc >= DEPTH && !wfull) err("wfull=0 although FIFO is full (overflow)");
        if (wocc < DEPTH && wfull) begin
          w_stale = w_stale + 1;
          if (w_stale > STALE_MAX) err("wfull stuck at 1 although FIFO not full");
        end else w_stale = 0;
        if (popcnt(dut.wgray ^ prev_wgray) > 1) err("write Gray pointer moved more than 1 bit");
        prev_wgray = dut.wgray;

        if (w_en) begin
          w_run = 1;
          if (w_acc) w_run_acc = w_run_acc + 1; else w_run_stall = w_run_stall + 1;
        end else if (w_run) begin
          if (w_run_acc == SPEC_BURST) begin
            c_b120 = c_b120 + 1;
            if (w_run_stall == 0) c_b120_nostall = c_b120_nostall + 1;
            if (w_run_stall < b120_min_stall) b120_min_stall = w_run_stall;
          end
          if (w_run_acc >= DEPTH) c_b32 = c_b32 + 1;
          w_run = 0; w_run_acc = 0; w_run_stall = 0;
        end

        if (w_acc) begin
          if      (r_idle < 3) begin
            if (wocc >= DEPTH-1) c_wc_nf = c_wc_nf + 1; else if (wocc <= 2) c_wc_ne = c_wc_ne + 1; else c_wc_mid = c_wc_mid + 1;
          end
          w_cls = gap_cls(w_idle); w_idle = 0;
          mdl[m_wr % 256] = wdata;
          m_wr = m_wr + 1; wr_total = wr_total + 1;
          if (wr_total >= 3*DEPTH) c_wwrap = c_wwrap + 1;
          if      (wdata == 32'h0)         c_d_zero = c_d_zero + 1;
          else if (wdata == 32'hFFFFFFFF)  c_d_ones = c_d_ones + 1;
          else if (wdata == 32'hA5A5A5A5)  c_d_a5 = c_d_a5 + 1;
          else if (wdata == 32'h5A5A5A5A)  c_d_5a = c_d_5a + 1;
          else if (popcnt(wdata) == 1)     c_d_w1 = c_d_w1 + 1;
          else if (popcnt(~wdata) == 1)    c_d_w0 = c_d_w0 + 1;
          else                             c_d_rnd = c_d_rnd + 1;
          note_occ;
          c_rate[w_cls*3 + r_cls] = c_rate[w_cls*3 + r_cls] + 1;
        end else w_idle = w_idle + 1;

        // ---------- driver (takes effect for next edge) ----------
        if (w_en && wfull && w_retry) begin
          // not accepted: hold w_en / wdata
        end else if (w_left > 0 && (($urandom % 100) < w_prob)) begin
          w_en  <= #1 1'b1;
          wdata <= #1 gen_data(w_pat, w_idx, w_base);
          w_idx  = w_idx + 1;
          w_left = w_left - 1;
        end else begin
          w_en <= #1 1'b0;
        end
      end
    end
  end

  // ---------------- read side: driver + monitor + data check ----------------
  integer r_left = 0, r_prob = 100, r_retry = 1;
  integer rgood = 0, r_stale = 0;
  integer r_run_acc = 0;
  reg r_run = 0;
  reg rd_pend = 0;
  reg [DW-1:0] rd_exp = 0;
  reg [AW:0] prev_rgray = 0;
  reg r_acc;
  integer rocc;

  always @(posedge rclk) begin : rd_side
    if (!rrst_n) begin
      rgood = 0; r_stale = 0; r_run = 0; r_run_acc = 0; r_idle = 100; rd_pend = 0;
      if (rempty === 1'b0) err("rempty not 1 while rrst_n low");
      prev_rgray = 0;
      r_en <= #1 1'b0;
    end else begin
      // data of the previous accepted read (registered read: valid one clock later)
      if (rd_pend) begin
        if (rdata !== rd_exp) begin
          err("DATA MISMATCH");
          if (errors <= 20) $display("          rdata=%h expected=%h", rdata, rd_exp);
        end else n_pass = n_pass + 1;
        rd_pend = 0;
      end
      if (rgood < 2) begin
        rgood = rgood + 1;
        prev_rgray = dut.rgray;
        r_en <= #1 1'b0;
      end else begin
        // ---------- monitor ----------
        rocc  = m_wr - m_rd;
        r_acc = (r_en === 1'b1) && !rempty;
        if (rempty !== 1'b0 && rempty !== 1'b1) err("rempty is X");
        if (r_en && rempty) c_udf = c_udf + 1;
        if (rocc == 0 && !rempty) err("rempty=0 although FIFO is empty (underflow)");
        if (rocc > 0 && rempty) begin
          r_stale = r_stale + 1;
          if (r_stale > STALE_MAX) err("rempty stuck at 1 although FIFO not empty");
        end else r_stale = 0;
        if (popcnt(dut.rgray ^ prev_rgray) > 1) err("read Gray pointer moved more than 1 bit");
        prev_rgray = dut.rgray;

        if (r_en) begin
          r_run = 1;
          if (r_acc) r_run_acc = r_run_acc + 1;
        end else if (r_run) begin
          if (r_run_acc >= DEPTH) c_rb32 = c_rb32 + 1;
          r_run = 0; r_run_acc = 0;
        end

        if (r_acc && rocc > 0) begin
          if      (w_idle < 3) begin
            if (rocc >= DEPTH-1) c_rc_nf = c_rc_nf + 1; else if (rocc <= 2) c_rc_ne = c_rc_ne + 1; else c_rc_mid = c_rc_mid + 1;
          end
          r_cls = gap_cls(r_idle); r_idle = 0;
          rd_exp  = mdl[m_rd % 256];
          rd_pend = 1;
          m_rd = m_rd + 1; rd_total = rd_total + 1;
          if (rd_total >= 3*DEPTH) c_rwrap = c_rwrap + 1;
          note_occ;
          c_rate[w_cls*3 + r_cls] = c_rate[w_cls*3 + r_cls] + 1;
        end else r_idle = r_idle + 1;

        // ---------- driver ----------
        if (r_en && rempty && r_retry) begin
          // not accepted: keep r_en
        end else if (r_left > 0 && (($urandom % 100) < r_prob)) begin
          r_en   <= #1 1'b1;
          r_left  = r_left - 1;
        end else begin
          r_en <= #1 1'b0;
        end
      end
    end
  end

  // ---------------- test helper tasks ----------------
  task wr_start(input integer n, input integer prob, input integer pat, input integer retry, input [DW-1:0] base);
    begin w_prob = prob; w_pat = pat; w_retry = retry; w_idx = 0; w_base = base; w_left = n; end
  endtask
  task rd_start(input integer n, input integer prob, input integer retry);
    begin r_prob = prob; r_retry = retry; r_left = n; end
  endtask
  task wr_wait;
    begin while (w_left != 0 || w_en) @(posedge wclk); end
  endtask
  task rd_wait;
    begin while (r_left != 0 || r_en) @(posedge rclk); repeat (3) @(posedge rclk); end
  endtask
  task settle;                          // let flags propagate through the synchronizers
    begin repeat (8) @(posedge wclk); repeat (8) @(posedge rclk); end
  endtask

  task wr_n(input integer n, input integer prob, input integer pat, input [DW-1:0] base);
    begin wr_start(n, prob, pat, 1, base); wr_wait; end
  endtask
  task rd_n(input integer n, input integer prob);
    begin rd_start(n, prob, 1); rd_wait; end
  endtask
  task both(input integer n, input integer wprob, input integer rprob, input integer pat);
    begin
      wr_start(n, wprob, pat, 1, 32'h4000);
      rd_start(n, rprob, 1);
      wr_wait; rd_wait;
    end
  endtask
  task drain;
    integer n, tries;
    begin
      for (tries = 0; tries < 3; tries = tries + 1) begin
        #200;
        n = m_wr - m_rd;
        if (n > 0) rd_n(n, 100);
      end
      settle;
    end
  endtask

  task do_reset(input integer cycles);
    integer o;
    begin
      @(negedge wclk);
      o = m_wr - m_rd;
      if (o == 0) c_rst_empty = c_rst_empty + 1;
      else if (o >= DEPTH) c_rst_full = c_rst_full + 1;
      else c_rst_part = c_rst_part + 1;
      m_wr = 0; m_rd = 0; rd_pend = 0; prev_occ = 0; wr_total = 0; rd_total = 0;
      wrst_n = 0; rrst_n = 0;
      repeat (cycles) @(posedge wclk);
      #1 wrst_n = 1;
      @(posedge rclk);
      #1 rrst_n = 1;
      repeat (6) @(posedge wclk);
      repeat (6) @(posedge rclk);
    end
  endtask

  // ---------------- tests ----------------
  integer i, j, w_modes [0:3], r_modes [0:3];
  integer prob_t [0:3];
  initial begin
    prob_t[0] = 100; prob_t[1] = 60; prob_t[2] = 25; prob_t[3] = 10;
    w_en = 0; r_en = 0; wdata = 0;
    wrst_n = 0; rrst_n = 0;
    #100;
    @(negedge wclk); #1 wrst_n = 1;
    @(posedge rclk); #1 rrst_n = 1;
    repeat (8) @(posedge wclk); repeat (8) @(posedge rclk);

    $display("[T1] reset state");
    check(wfull === 1'b0 && rempty === 1'b1, "flags wrong after reset (expect wfull=0 rempty=1)");

    $display("[T2] single write / read, small transfers");
    wr_n(1, 100, 0, 0); rd_n(1, 100);
    wr_n(4, 50, 7, 32'h100); rd_n(4, 50);
    drain;

    $display("[T3] fill to full, overflow attempts, drain to empty, underflow attempts");
    for (j = 0; j < 2; j = j + 1) begin
      wr_n(DEPTH, 100, 7, 32'h1000);
      settle;
      check(wfull === 1'b1, "wfull not asserted after 32 writes");
      check(rempty === 1'b0, "rempty still 1 with 32 entries");
      wr_start(6, 100, 0, 0, 0); wr_wait;                 // writes while full must be ignored
      settle;
      check(m_wr - m_rd == DEPTH, "model occupancy changed by write attempts while full");
      rd_n(DEPTH, 100);
      settle;
      check(rempty === 1'b1, "rempty not asserted after draining");
      check(wfull  === 1'b0, "wfull not released after draining");
      rd_start(6, 100, 0); rd_wait;                       // reads while empty must be ignored
    end

    $display("[T4] boundaries: 31/32 and 1/0");
    wr_n(DEPTH-1, 100, 0, 0); settle;
    for (j = 0; j < 4; j = j + 1) begin
      wr_n(1, 100, 0, 0); settle;
      rd_n(1, 100);       settle;
    end
    wr_n(1, 100, 0, 0); settle;
    rd_n(DEPTH-1, 100); settle;
    for (j = 0; j < 4; j = j + 1) begin
      rd_n(1, 100); settle;
      wr_n(1, 100, 0, 0); settle;
    end
    wr_n(DEPTH-1, 100, 0, 0);                              // thrash around full
    both(60, 100, 100, 0);
    drain;
    for (j = 0; j < 8; j = j + 1) begin wr_n(1, 100, 0, 0); rd_n(1, 100); end
    drain;

    if ($test$plusargs("QUICK")) begin report; $finish; end   // +QUICK: only T1-T4 (good for waveforms)

    $display("[T5] concurrent traffic, 4 write rates x 4 read rates");
    for (i = 0; i < 4; i = i + 1)
      for (j = 0; j < 4; j = j + 1) begin
        both(80, prob_t[i], prob_t[j], 0);
        #100;
      end
    both(150, 40, 100, 0);                                  // reader faster: stays near empty with writer active
    drain;

    $display("[T6] %0d-word burst vs different read rates, then late reader", SPEC_BURST);
    both(SPEC_BURST, 100, 100, 7);
    both(SPEC_BURST, 100, 60, 7);
    both(SPEC_BURST, 100, 25, 7);
    wr_start(SPEC_BURST, 100, 0, 1, 0);
    repeat (40) @(posedge rclk);
    rd_start(SPEC_BURST, 100, 1);
    wr_wait; rd_wait;
    drain;

    $display("[T7] pointer wrap-around");
    for (j = 0; j < 5; j = j + 1) begin wr_n(DEPTH, 100, 0, 0); rd_n(DEPTH, 100); end
    both(5*DEPTH + 7, 70, 70, 0);
    drain;

    $display("[T8] data patterns");
    for (j = 1; j <= 6; j = j + 1) begin
      wr_n(DW, 50, j, 0); settle; rd_n(DW, 50);
    end
    drain;

    $display("[T9] random single-shot traffic (writes while full / reads while empty happen live)");
    for (i = 0; i < 4; i = i + 1)
      for (j = 0; j < 4; j = j + 1) begin
        wr_start(300, prob_t[i], 0, 0, 0);
        rd_start(300, prob_t[j], 0);
        wr_wait; rd_wait;
      end
    drain;

    $display("[T10] resets: empty, partial, full, during traffic");
    do_reset(5);
    wr_n(10, 100, 0, 0); settle; do_reset(5);
    wr_n(6, 100, 0, 0); rd_n(6, 100); drain;
    wr_n(DEPTH, 100, 0, 0); settle; do_reset(5);
    wr_n(DEPTH, 100, 0, 0); rd_n(DEPTH, 100); drain;
    wr_start(200, 70, 0, 0, 0);
    rd_start(200, 70, 0);
    repeat (40) @(posedge wclk);
    do_reset(5);
    wr_wait; rd_wait;
    drain;
    wr_n(20, 100, 0, 0); rd_n(20, 100); drain;
    check(wfull === 1'b0 && rempty === 1'b1, "flags wrong at end of test");

    report;
    $finish;
  end

  // ---------------- coverage report ----------------
  integer tot, hit, lv, hl;
  task cv(input [8*64-1:0] name, input integer cnt);
    begin
      tot = tot + 1;
      if (cnt > 0) hit = hit + 1;
      $display("  %-34s %6d  %0s", name, cnt, (cnt > 0) ? "hit" : "** MISS **");
    end
  endtask
  task report;
    begin
      tot = 0; hit = 0; hl = 0;
      for (lv = 0; lv <= DEPTH; lv = lv + 1) if (hist[lv] > 0) hl = hl + 1;
      tot = tot + (DEPTH + 1); hit = hit + hl;
      $display("\n================ FUNCTIONAL COVERAGE ================");
      $display("  occupancy levels 0..%0d hit: %0d / %0d", DEPTH, hl, DEPTH + 1);
      for (lv = 0; lv <= DEPTH; lv = lv + 1) if (hist[lv] == 0) $display("    level %0d never reached", lv);
      cv("write attempted while full",       c_ovf);
      cv("read attempted while empty",       c_udf);
      cv("transition 0->1",                  c_t01);
      cv("transition 1->0",                  c_t10);
      cv("transition 31->32 (becomes full)", c_t3132);
      cv("transition 32->31 (leaves full)",  c_t3231);
      cv("write ptr wrapped >=3 times",      c_wwrap);
      cv("read ptr wrapped >=3 times",       c_rwrap);
      cv("write w/ reader active, near empty (<=2)", c_wc_ne);
      cv("write w/ reader active, mid",        c_wc_mid);
      cv("write w/ reader active, near full",  c_wc_nf);
      cv("read  w/ writer active, near empty (<=2)", c_rc_ne);
      cv("read  w/ writer active, mid",        c_rc_mid);
      cv("read  w/ writer active, near full",  c_rc_nf);
      cv("write burst of exactly 120 accepted", c_b120);
      cv("write burst >= depth",                c_b32);
      cv("read burst >= depth",                 c_rb32);
      cv("data all zeros",    c_d_zero);
      cv("data all ones",     c_d_ones);
      cv("data 0xA5A5A5A5",   c_d_a5);
      cv("data 0x5A5A5A5A",   c_d_5a);
      cv("data walking 1",    c_d_w1);
      cv("data walking 0",    c_d_w0);
      cv("data random",       c_d_rnd);
      cv("reset while empty",   c_rst_empty);
      cv("reset while partial", c_rst_part);
      cv("reset while full",    c_rst_full);
      cv("rate w=b2b   r=b2b",   c_rate[0]);
      cv("rate w=b2b   r=short", c_rate[1]);
      cv("rate w=b2b   r=long",  c_rate[2]);
      cv("rate w=short r=b2b",   c_rate[3]);
      cv("rate w=short r=short", c_rate[4]);
      cv("rate w=short r=long",  c_rate[5]);
      cv("rate w=long  r=b2b",   c_rate[6]);
      cv("rate w=long  r=short", c_rate[7]);
      cv("rate w=long  r=long",  c_rate[8]);
      $display("  ----");
      $display("  info: fewest write-stall cycles seen in a %0d-word burst = %0d (0 means depth %0d absorbs the burst)", SPEC_BURST, b120_min_stall, DEPTH);
      $display("  coverage: %0d / %0d bins = %0.1f%%", hit, tot, 100.0*hit/tot);
      $display("=====================================================");
      $display("data compares passed: %0d, errors: %0d, leftover in model: %0d", n_pass, errors, m_wr - m_rd);
      if (errors == 0 && (m_wr - m_rd) == 0) $display("*** TEST PASSED ***");
      else                                   $display("*** TEST FAILED ***");
    end
  endtask

  // watchdog
  initial begin
    #50_000_000;
    $display("*** TIMEOUT ***");
    $finish;
  end
endmodule
