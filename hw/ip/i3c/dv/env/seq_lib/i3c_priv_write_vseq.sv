// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Private Write transfers from the Controller of the peer to the Target of the DUT.
//
// Ported from cfg_sdr_w and, with `hdr_ddr` set, cfg_ddr_w of the pre-DV test bench.
// - The Controller sends eight transfers of 16 to 23 bytes from one block of data in its queue.
// - Each transfer consumes whole words of the data, so the next transfer starts at the next word.
// - The Target reports each transfer with an Rx descriptor and a Target interrupt, and presents
//   the received bytes in its Rx data queue, with the bytes beyond the transfer length cleared.
// - HDR-DDR transfers carry an even number of bytes, so the Controller pads odd lengths.
// - The first SDR transfer starts with the I3C Broadcast Address (HC_CONTROL.IBA_INCLUDE).
// - The HDR-DDR test also enables the Target Reset Detector, to check that the traffic does not
//   trigger it.
class i3c_priv_write_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_priv_write_vseq)

  // Use HDR-DDR rather than SDR transfers.
  bit hdr_ddr = 1'b0;

  // Number of transfers, and the length of the first one; each next one is a byte longer.
  localparam int unsigned NumXfers  = 8;
  localparam int unsigned FirstLen  = 'h10;
  // Number of words that the Controller has in its queue for the transfers.
  localparam int unsigned DataWords = 48;

  function new(string name = "");
    super.new(name);
    needs_peer = 1'b1;
    void'($value$plusargs("hdr_ddr=%0b", hdr_ddr));
  endfunction

  virtual task body();
    bit [31:0]   data[$];
    int unsigned word_idx = 0;

    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_ADDR_0", 32'h801b_0000);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h3);
    chk(targ, "TARG_CONTROL", 32'h1);
    // Enable the Controller; for SDR, include the I3C Broadcast Address in the first transfer.
    wr(ctrl, "HC_CONTROL", hdr_ddr ? 32'h8000_0000 : 32'h8000_0001);
    if (hdr_ddr) begin
      // Activate the Target Reset Detector, with Peripheral and Whole Target resets enabled.
      // It runs on the slow AON clock, so the activation and its report take tens of us.
      wr(targ, "RESET_DET_CONTROL", 32'h0031_0001);
      wait_for(targ, "RESET_DET_STATUS", 32'h1, 32'h1, 60_000);
    end
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);

    // The Target has dynamic address 0x1b; HDR-DDR uses the entry with the parity bit set.
    wr_dat(0, hdr_ddr ? 32'h009b_0000 : 32'h001b_0000);
    get_rand_words(data, DataWords);
    wr_port(ctrl, "XFER_DATA_PORT", data);

    // Signal a Target interrupt when the Target has one or more Rx descriptors.
    wr(targ, "TARG_QUEUE_THLD_CTRL", 32'h0100_0100);
    wr(targ, "TARG_INTR_STATUS_ENABLE", 32'h1);
    wr(targ, "TARG_INTR_SIGNAL_ENABLE", 32'h1);
    wr(targ, "INTR_ENABLE", 32'h2);

    for (int unsigned x = 0; x < NumXfers; x++) begin
      int unsigned len    = FirstLen + x;
      int unsigned rx_len = hdr_ddr ? (len + 1) & ~1 : len;
      bit [31:0]   src[$] = data[word_idx : word_idx + (len + 3) / 4 - 1];
      bit [31:0]   exp[$];

      // Leave out the I3C Broadcast Address from the transfers after the first SDR one.
      if (!hdr_ddr && x == 1) wr(ctrl, "HC_CONTROL", 32'h8000_0000);
      // Regular Transfer Command to DAT entry 0, with TID 5.
      wr_cmd(hdr_ddr ? 32'hd800_0028 : 32'hc000_0028, len << 16);
      wait_for(targ, "TARG_INTR_STATUS", 32'h1, 32'h1, 100_000);
      chk(targ, "RX_DATA_DESC", {16'hc09b, 16'(rx_len)});
      chk(targ, "TARG_INTR_STATUS", 32'h0);
      // One response, TID 5, success.
      chk(ctrl, "QUEUE_STATUS_LEVEL", 32'h0000_0110);
      chk(ctrl, "RESPONSE_QUEUE_PORT", 32'h0500_0000);
      // Read one word more than the transfer, which the empty queue answers with NoData.
      get_rx_words(exp, src, len);
      chk_port(targ, "RX_DATA_PORT", exp);
      word_idx += (len + 3) / 4;
    end

    if (hdr_ddr) begin
      // Deactivate the Target Reset Detector.
      wr(targ, "RESET_DET_CONTROL", 32'h0031_0000);
      wait_for(targ, "RESET_DET_STATUS", 32'h1, 32'h0, 60_000);
    end
    wr(targ, "INTR_ENABLE", 32'h0);
    // Software resets of the Controller and of the Target.
    wr(ctrl, "RESET_CONTROL", 32'h1);
    wr(targ, "TARG_CONTROL", 32'h8000_0000);
  endtask : body

endclass : i3c_priv_write_vseq
