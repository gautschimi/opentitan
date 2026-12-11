// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// HDR-DDR transfers whose CRC-5 values are known.
//
// Ported from cfg_crc5_ddr_w and cfg_crc5_ddr_r of the pre-DV test bench.
// - Writes: two HDR-DDR Write commands to two Virtual Targets, 6 and 8 bytes long, whose CRC-5
//   values are 0x11 and 0x0e.
// - Read: an HDR-DDR Read of 6 bytes, an ascending byte sequence whose CRC-5 is 0x05.
// The registers do not present the CRC-5, but a wrong CRC-5 fails the transfer.
class i3c_crc5_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_crc5_vseq)

  // Run the read rather than the writes.
  bit read = 1'b0;

  function new(string name = "");
    super.new(name);
    void'($value$plusargs("crc5_read=%0b", read));
  endfunction

  protected task hdr_ddr_writes();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_ADDR_0", 32'h8068_0000);
    wr(targ, "TARG_ADDR_1", 32'h8078_0000);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    enable_targ();
    // DAT entry 0 for address 0x68, entry 1 for address 0x78.
    wr_dat(0, 32'h00e8_0000);
    wr_dat(1, 32'h00f8_0000);
    wr(targ, "TARG_QUEUE_THLD_CTRL", 32'h0100_0100);
    wr(targ, "TARG_INTR_STATUS_ENABLE", 32'h1);
    wr(targ, "TARG_INTR_SIGNAL_ENABLE", 32'h1);
    wr(targ, "INTR_ENABLE", 32'h2);
    // HDR-DDR Write command 0x57 to DAT entry 0, 6 bytes, and command 0x6b to entry 1, 8 bytes.
    wr_cmd(32'hd800_aba8, 32'h0006_0000);
    wr_cmd(32'hd801_9588, 32'h0008_0000);
    // The data of both commands; the last two bytes of the second word are not sent.
    wr_port(ctrl, "XFER_DATA_PORT", '{32'h3743_1f59, 32'hface_62c7, 32'hf0b9_f6e0, 32'hbd02_e001});

    // Address 0x68 matched the first Virtual Target.
    wait_for(targ, "TARG_INTR_STATUS", 32'h1, 32'h1, 100_000);
    chk(targ, "RX_DATA_DESC", 32'hc0e8_0006);
    chk(targ, "TARG_INTR_STATUS", 32'h0);
    chk_port(targ, "RX_DATA_PORT", '{32'h3743_1f59, 32'h0000_62c7});
    // Address 0x78 matched the second Virtual Target.
    wait_for(targ, "TARG_INTR_STATUS", 32'h1, 32'h1, 100_000);
    chk(targ, "RX_DATA_DESC", 32'hc178_0008);
    chk(targ, "TARG_INTR_STATUS", 32'h0);
    chk_port(targ, "RX_DATA_PORT", '{32'hf0b9_f6e0, 32'hbd02_e001});
    wr(targ, "INTR_ENABLE", 32'h0);
  endtask

  protected task hdr_ddr_read();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_ADDR_0", 32'h8078_0000);
    enable_targ();
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wr_dat(0, 32'h00f8_0000);
    wr(ctrl, "PIO_INTR_STATUS_ENABLE", 32'h10);
    wr(ctrl, "PIO_INTR_SIGNAL_ENABLE", 32'h10);
    wr(ctrl, "INTR_ENABLE", 32'h1);
    // Bytes 0 to 5 for the Target to send.
    wr_port(targ, "TX0_DATA_PORT", '{32'h0302_0100, 32'hface_0504});
    wr(targ, "TX0_DATA_DESC", 32'h6);
    // HDR-DDR Read command 0x2d to DAT entry 0, 6 bytes.
    wr_cmd(32'hf800_d6a8, 32'h0006_0000);
    wait_for(ctrl, "PIO_INTR_STATUS", 32'h10, 32'h10, 100_000);
    chk(ctrl, "RESPONSE_QUEUE_PORT", 32'h0500_0006);
    chk(ctrl, "PIO_INTR_STATUS", 32'h0);
    // The pre-DV test did not check the data; it is the six bytes that the Target sent.
    chk_port(ctrl, "XFER_DATA_PORT", '{32'h0302_0100, 32'h0000_0504, NoData});
    wr(ctrl, "INTR_ENABLE", 32'h0);
  endtask

  virtual task body();
    if (read) begin
      hdr_ddr_read();
    end else begin
      hdr_ddr_writes();
    end
  endtask : body

endclass : i3c_crc5_vseq
