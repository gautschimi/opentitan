// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Private Read transfers by the Controller of the peer from the Target of the DUT.
//
// Ported from cfg_sdr_r and, with `hdr_ddr` set, cfg_ddr_r of the pre-DV test bench.
// - The Target has one block of data in a Tx data queue, and software releases it in eight
//   transfers of 16 to 23 bytes, one Tx descriptor for each.
// - Each transfer consumes whole words of the data, so the next transfer starts at the next word.
// - The Controller reports each transfer with a Response descriptor and presents the received
//   bytes in its data queue, with the bytes beyond the transfer length cleared.
// - The SDR test also checks the forcing of the PIO interrupt, and then repeats the eight transfers
//   from the second Virtual Target, which the Controller reaches through another DAT entry.
class i3c_priv_read_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_priv_read_vseq)

  // Use HDR-DDR rather than SDR transfers.
  bit hdr_ddr = 1'b0;

  localparam int unsigned NumXfers  = 8;
  localparam int unsigned FirstLen  = 'h10;
  localparam int unsigned DataWords = 48;

  function new(string name = "");
    super.new(name);
    needs_peer = 1'b1;
    void'($value$plusargs("hdr_ddr=%0b", hdr_ddr));
  endfunction

  // Read eight transfers of data from the Tx data queue `tx_port` of the Target, which software
  // releases through `tx_desc`, with Regular Transfer Commands whose first word is `cmd0`.
  protected task read_xfers(string tx_port, string tx_desc, bit [31:0] cmd0);
    bit [31:0]   data[$];
    int unsigned word_idx = 0;

    get_rand_words(data, DataWords);
    wr_port(targ, tx_port, data);
    for (int unsigned x = 0; x < NumXfers; x++) begin
      int unsigned len    = FirstLen + x;
      bit [31:0]   src[$] = data[word_idx : word_idx + (len + 3) / 4 - 1];
      bit [31:0]   exp[$];

      wr(targ, tx_desc, len);
      wr_cmd(cmd0, len << 16);
      // Wait for the Response Ready status.
      wait_for(ctrl, "PIO_INTR_STATUS", 32'h10, 32'h10, 100_000);
      // TID 5, success, and the length of the data.
      chk(ctrl, "RESPONSE_QUEUE_PORT", 32'h0500_0000 | len);
      get_rx_words(exp, src, len);
      chk_port(ctrl, "XFER_DATA_PORT", exp);
      word_idx += (len + 3) / 4;
    end
  endtask

  virtual task body();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    if (hdr_ddr) begin
      wr(targ, "TARG_ADDR_0", 32'h801b_0000);
      wr(targ, "TARG_CONTROL", 32'h1);
      wr(targ, "TARG_ENABLE", 32'h3);
      chk(targ, "TARG_CONTROL", 32'h1);
      wr(ctrl, "HC_CONTROL", 32'h8000_0000);
      wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);
      wr_dat(0, 32'h001b_0000);
    end else begin
      // The second Virtual Target has dynamic address 0x1b.
      wr(targ, "TARG_ADDR_1", 32'h801b_0000);
      wr(targ, "TARG_CONTROL", 32'h1);
      wr(targ, "TARG_ENABLE", 32'h3);
      chk(targ, "TARG_CONTROL", 32'h1);
      wr(ctrl, "HC_CONTROL", 32'h8000_0000);
      // Give the Controller a dynamic address, which it reports as its Standby Controller address.
      wr(ctrl, "CONTROLLER_DEVICE_ADDR", 32'h803b_0000);
      chk(targ, "TARG_ADDR_1", 32'h801b_0000);
      chk(ctrl, "STBY_CR_DEVICE_ADDR", 32'h803b_0000);
      // The first Virtual Target has dynamic address 0x3b.
      wr(targ, "TARG_ADDR_0", 32'h803b_0000);
      chk(targ, "TARG_ADDR_0", 32'h803b_0000);
      wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);
      // DAT entry 0 for address 0x1b, and entry 3 for address 0x3b; entries 1 and 2 stay unused.
      wr_dat(0, 32'h009b_0000);
      wr_dat(3, 32'h003b_0000);
    end

    // Enable the Response Ready status.
    wr(ctrl, "PIO_INTR_STATUS_ENABLE", 32'h10);
    wr(ctrl, "PIO_INTR_SIGNAL_ENABLE", 32'h10);
    if (hdr_ddr) begin
      wr(ctrl, "INTR_ENABLE", 32'h1);
    end else begin
      // Force the Response Ready status, then clear it.
      chk(ctrl, "PIO_INTR_STATUS", 32'h0);
      wr(ctrl, "PIO_INTR_FORCE", 32'h10);
      wait_for(ctrl, "PIO_INTR_STATUS", 32'h10, 32'h10, 1_000);
      wr(ctrl, "PIO_INTR_FORCE", 32'h0);
      wr(ctrl, "PIO_INTR_STATUS", 32'h10);
      wait_for(ctrl, "PIO_INTR_STATUS", 32'h10, 32'h0, 1_000);
      // Report each Response descriptor.
      wr(ctrl, "QUEUE_THLD_CTRL", 32'h0101_0101);
    end

    if (hdr_ddr) begin
      read_xfers("TX0_DATA_PORT", "TX0_DATA_DESC", 32'hf800_0028);
    end else begin
      // Second Virtual Target, through DAT entry 0.
      read_xfers("TX1_DATA_PORT", "TX1_DATA_DESC", 32'he000_0028);
      // First Virtual Target, through DAT entry 3.
      read_xfers("TX0_DATA_PORT", "TX0_DATA_DESC", 32'he003_0028);
    end

    // Software resets of the Controller and of the Target.
    wr(ctrl, "RESET_CONTROL", 32'h1);
    wr(targ, "TARG_CONTROL", 32'h8000_0000);
  endtask : body

endclass : i3c_priv_read_vseq
