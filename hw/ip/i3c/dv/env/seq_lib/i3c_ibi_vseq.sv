// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// In-Band Interrupts and Hot-Join requests from the Target of the DUT to the Controller of the
// peer.
//
// Ported from cfg_send_ibi and cfg_crr_hj of the pre-DV test bench; `hot_join` selects:
// - IBI: the Target wins the arbitration of an address header that the Controller sends, and
//   sends an IBI with a payload. Private Reads from both Virtual Targets afterwards check that the
//   IBI did not disturb their Tx data. A second IBI follows.
// - Hot-Join: the Target requests a Hot-Join in the arbitration of an address header.
class i3c_ibi_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_ibi_vseq)

  bit hot_join = 1'b0;

  function new(string name = "");
    super.new(name);
    needs_peer = 1'b1;
    void'($value$plusargs("hot_join=%0b", hot_join));
  endfunction

  // Issue an Immediate Data Transfer Command without data to DAT entry 2, with the I3C Broadcast
  // Address first, which gives the Target the chance to arbitrate.
  protected task bcast_cmd(bit [31:0] word0 = 32'hc002_0001);
    wr_cmd(word0, 32'h0);
  endtask

  // Read 192 bytes from DAT entry `dat_idx` and check them against `exp`.
  protected task read_and_check(int unsigned dat_idx, bit [31:0] exp[$]);
    wr_cmd(32'he000_0028 | (dat_idx << 16), 32'h00c0_0000);
    wait_for(ctrl, "PIO_INTR_STATUS", 32'h10, 32'h10, 200_000);
    chk(ctrl, "RESPONSE_QUEUE_PORT", 32'h0500_00c0);
    chk_port(ctrl, "XFER_DATA_PORT", exp);
  endtask

  protected task ibi();
    bit [31:0] data0[$], data1[$];

    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h3);
    // Include the I3C Broadcast Address in Private Transfers, so that the Target can arbitrate.
    wr(ctrl, "HC_CONTROL", 32'h8000_0001);
    // The first Virtual Target is at 0x6a, which the DAT lists; the Controller would win the
    // arbitration against it, so the IBI comes from the second Virtual Target at 0x1b.
    wr(targ, "TARG_ADDR_0", 32'h806a_0000);
    wr(targ, "TARG_ADDR_1", 32'h801b_0000);
    // Report the outcome of IBIs in the asynchronous event queue.
    wr(targ, "TARG_ASYNC_EVT_CONTROL", 32'h8000_00ff);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);
    // IBI payload, and data for the next IBI, which must not be sent with this one.
    wr_port(targ, "IBI_DATA_PORT", '{32'h8765_4321, 32'h0fed_cba9, 32'h1122_3344, 32'h8877_6655});
    // IBI descriptor: MDB 0x15 and 7 bytes of payload after it.
    wr(targ, "IBI_DESC", 32'h8001_5f07);
    wr(ctrl, "QUEUE_THLD_CTRL", 32'h0117_0101);
    wr_dat(0, 32'h00ea_0000);
    // An entry for address 0x1b after a gap, which accepts IBIs with payload.
    wr_dat(2, 32'h009b_5000);
    wr(ctrl, "PIO_INTR_STATUS_ENABLE", 32'h10);
    wr(ctrl, "PIO_INTR_SIGNAL_ENABLE", 32'h10);
    // Private Read data for both Virtual Targets.
    get_rand_words(data0, 48);
    get_rand_words(data1, 48);
    wr_port(targ, "TX0_DATA_PORT", data0);
    wr_port(targ, "TX1_DATA_PORT", data1);
    wr(targ, "TX0_DATA_DESC", 32'hc0);
    wr(targ, "TX1_DATA_DESC", 32'hc0);

    // Two commands, the Target arbitrating into the first one.
    bcast_cmd();
    wait_ns(70_000);
    bcast_cmd();
    wait_ns(70_000);
    chk(ctrl, "QUEUE_STATUS_LEVEL", 32'h0102_0210);
    repeat (2) begin
      bit [31:0] rsp;
      rd(ctrl, "RESPONSE_QUEUE_PORT", rsp);
    end
    // The IBI status descriptor, then 8 bytes of payload including the MDB, and nothing more.
    chk_port(ctrl, "IBI_PORT", '{32'h0100_d508, 32'h6543_2115, 32'hedcb_a987, NoData});
    chk(targ, "TARG_QUEUE_STATUS_LEVEL", 32'h0001_0002);
    chk(targ, "ASYNC_QUEUE", 32'h200f_0000);

    // Private Reads from both Virtual Targets. The command waits for its second word, so the
    // response queue stays empty in between.
    wr(ctrl, "COMMAND_QUEUE_PORT", 32'he000_0028);
    chk(ctrl, "RESPONSE_QUEUE_PORT", NoData);
    cfg.clk_rst_vif.wait_clks(48);
    wr(ctrl, "COMMAND_QUEUE_PORT", 32'h00c0_0000);
    wait_for(ctrl, "PIO_INTR_STATUS", 32'h10, 32'h10, 200_000);
    chk(ctrl, "RESPONSE_QUEUE_PORT", 32'h0500_00c0);
    chk_port(ctrl, "XFER_DATA_PORT", data0);
    read_and_check(2, data1);

    // A second IBI: MDB 0x51 and 8 bytes of payload after it.
    wr(targ, "IBI_DESC", 32'h8005_1f08);
    bcast_cmd();
    bcast_cmd();
    wait_ns(70_000);
    chk_port(ctrl, "IBI_PORT", '{32'h0100_d509, 32'h2233_4451, 32'h7766_5511, 32'h0000_0088,
                                 NoData});
  endtask

  protected task hot_join_req();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    // Enable the Controller, and let it accept Hot-Join requests.
    wr(ctrl, "HC_CONTROL", 32'h8000_0100);
    enable_targ_full_bufs();
    wait_for(targ, "TARG_STATUS", 32'h4000_0000, 32'h4000_0000, 60_000);
    wr_dat(0, 32'h00ea_0000);
    wait_ns(2_000);
    // The Target requests a Hot-Join.
    wr(targ, "TARG_CONTROL", 32'h4000_0001);
    // A command with the I3C Broadcast Address, into which the Target arbitrates.
    bcast_cmd(32'hc000_0001);
    wait_ns(35_000);
    // Again, because the Target presently drops start requests.
    bcast_cmd(32'hc000_0001);
    // Stop the requests, or the Controller keeps losing the arbitration.
    wr(targ, "TARG_CONTROL", 32'h0000_0001);
    wait_ns(64_000);
    chk(ctrl, "QUEUE_STATUS_LEVEL", 32'h0100_0210);
    // The Hot-Join request is reported with address 2, and IBI_ID[8] clear.
    chk(ctrl, "IBI_PORT", 32'h0000_0400);
  endtask

  virtual task body();
    if (hot_join) begin
      hot_join_req();
    end else begin
      ibi();
    end
  endtask : body

endclass : i3c_ibi_vseq
