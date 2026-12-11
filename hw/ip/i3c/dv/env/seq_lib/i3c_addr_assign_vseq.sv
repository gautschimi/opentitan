// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Dynamic address assignment by the Controller of the peer to the Target of the DUT.
//
// Ported from cfg_setaasa and cfg_setdasa of the pre-DV test bench; `setdasa` selects:
// - SETAASA: the Targets use their static addresses as dynamic addresses. After two Private
//   Writes, Broadcast SETNEWDA changes both addresses, and two more Private Writes follow.
// - SETDASA: the Controller assigns a dynamic address to each Target through its static address,
//   and two Private Writes follow.
// In both, the second Virtual Target has static address 0x6a and the Standby Controller logic of
// the DUT, which takes the role of a second Target, has static address 0x6b.
class i3c_addr_assign_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_addr_assign_vseq)

  // Use SETDASA rather than SETAASA.
  bit setdasa = 1'b0;

  // Length of each Private Write, in words.
  localparam int unsigned MsgWords = 'h40 / 4;

  function new(string name = "");
    super.new(name);
    needs_peer = 1'b1;
    void'($value$plusargs("setdasa=%0b", setdasa));
  endfunction

  // Send a Private Write of 64 bytes through DAT entry 0, then one through entry 1, and check that
  // the Target receives both.
  protected task write_both(int unsigned wait_ns_after);
    bit [31:0] data[$];
    get_rand_words(data, 48);
    // The Controller waits for the data of the first command.
    wr_cmd(32'hc000_0000, 32'h0040_0000);
    wr_port(ctrl, "XFER_DATA_PORT", data);
    wr_cmd(32'hc001_0000, 32'h0040_0000);
    wait_ns(wait_ns_after);
    chk_port(targ, "RX_DATA_PORT", data[0 : 2 * MsgWords - 1]);
  endtask

  protected task run_setaasa();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_ADDR_1", 32'h0000_806a);
    wr(targ, "STBY_CR_DEVICE_ADDR", 32'h0000_806b);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h3);
    wr(targ, "STBY_CR_CONTROL", 32'h8000_0000);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);
    wr_dat(0, 32'h00ea_0000);
    wr_dat(1, 32'h006b_0000);
    // Broadcast SETAASA (0x29).
    wr_cmd(32'hc000_9481, 32'h0000_0000);
    write_both(100_000);
    // Broadcast SETNEWDA (0x88): the first Target to 0x15, the second to 0x14.
    wr_cmd(32'h4080_c401, 32'h0000_002a);
    wr_cmd(32'hc081_c401, 32'h0000_0028);
    wait_ns(10_000);
    wr_dat(0, 32'h0015_0000);
    wr_dat(1, 32'h0094_0000);
    // Empty the Tx data queue of the Controller.
    wr(ctrl, "RESET_CONTROL", 32'h8);
    write_both(100_000);
  endtask

  protected task run_setdasa();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "STBY_CR_DEVICE_ADDR", 32'h0000_806b);
    wr(targ, "STBY_CR_CONTROL", 32'h8000_0000);
    wr(targ, "TARG_ADDR_1", 32'h0000_806a);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h3);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    // Static address 0x6a gets dynamic address 0x32, static 0x6b gets 0x23, and an entry with
    // static address 0x71, which no device has, gets a NACK.
    wr_dat(0, 32'h0032_006a);
    wr_dat(1, 32'h0023_006b);
    wr_dat(2, 32'h0000_0071);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);
    // SETDASA (0x87) from DAT entry 0, for two devices.
    wr_cmd(32'hc800_4382, 32'h0000_0000);
    wait_ns(204_800);
    chk(targ, "TARG_ADDR_1", 32'h8032_806a);
    chk(targ, "STBY_CR_DEVICE_ADDR", 32'h8023_806b);
    write_both(204_800);
  endtask

  virtual task body();
    if (setdasa) begin
      run_setdasa();
    end else begin
      run_setaasa();
    end
  endtask : body

endclass : i3c_addr_assign_vseq
