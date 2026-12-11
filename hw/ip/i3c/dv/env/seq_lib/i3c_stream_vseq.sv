// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Streaming of a long SDR Private Write.
//
// Ported from cfg_stream_sdr of the pre-DV test bench.
// One transfer of 0x3ffc bytes, more than the queues hold: software keeps the data queue of the
// Controller filled as space becomes free, and drains the Rx data queue of the Target as it fills.
class i3c_stream_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_stream_vseq)

  // Length of the transfer, in bytes.
  // The Target drops data beyond 0x3fff bytes until its Rx descriptor handling changes.
  localparam int unsigned Len = 'h3ffc;

  `uvm_object_new

  virtual task body();
    bit [31:0]   data[$];
    int unsigned tx_idx = 0;
    int unsigned rx_idx = 0;

    wr(ctrl, "PIO_CONTROL", 32'h3);
    // The second Virtual Target only, at address 0x78.
    wr(targ, "TARG_ADDR_1", 32'h8078_0000);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h2);
    wr_dat(0, 32'h00f8_0000);
    wr_cmd(32'hc000_0028, Len << 16);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);

    get_rand_words(data, Len / 4);
    `DV_SPINWAIT(
      while (rx_idx < Len / 4) begin
        bit [31:0] level;
        // Fill the free space of the data queue of the Controller.
        rd(ctrl, "DATA_BUFFER_STATUS_LEVEL", level);
        for (int unsigned w = 0; w < level[7:0] && tx_idx < Len / 4; w++) begin
          wr(ctrl, "XFER_DATA_PORT", data[tx_idx++]);
        end
        // Drain the Rx data queue of the Target.
        rd(targ, "TARG_BUF_STATUS_LEVEL", level);
        for (int unsigned w = 0; w < level[11:0]; w++) begin
          chk(targ, "RX_DATA_PORT", data[rx_idx++]);
        end
      end,
      "The streamed transfer did not complete",
      20_000_000)
  endtask : body

endclass : i3c_stream_vseq
