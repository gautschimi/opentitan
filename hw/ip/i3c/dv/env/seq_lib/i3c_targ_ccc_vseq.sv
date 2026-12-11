// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Basic handling of CCCs by the Target, with the Controller and the Target of the DUT.
//
// Ported from cfg_rstact_virt, cfg_endisec and cfg_mxl of the pre-DV test bench; `ccc` selects:
// - rstact: Broadcast RSTACT sets and clears the Virtual Target Detect bits of TARG_STATUS.
// - endisec: Broadcast DISEC and ENEC. The pre-DV test only checked that the commands complete.
// - mxl: Direct SETMWL and SETMRL. The pre-DV test only checked that the commands complete.
class i3c_targ_ccc_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_targ_ccc_vseq)

  // The CCC test to run: "rstact", "endisec" or "mxl".
  string ccc = "rstact";

  // TARG_STATUS.TARGETS reports the number of Virtual Targets minus 1.
  localparam bit [31:0] TargsM1 = (NumTargets - 1) << 27;

  function new(string name = "");
    super.new(name);
    void'($value$plusargs("ccc=%0s", ccc));
  endfunction

  protected task rstact();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_ADDR_0", 32'h801b_0000);
    wr(targ, "TARG_ADDR_1", 32'h801a_0000);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h3);
    chk(targ, "TARG_CONTROL", 32'h1);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wr_dat(0, 32'h001a_0000);
    wr_dat(1, 32'h001b_0000);
    wait_ns(72_000);
    // Present, out of reset and connected, and no Virtual Target Detect bits.
    chk(targ, "TARG_STATUS", 32'he000_0000 | TargsM1);
    // Broadcast RSTACT (0x2a) with defining byte 0x04: the Virtual Target Detect bits are set.
    wr_cmd(32'hc300_9501, 32'h0000_0004);
    wait_ns(20_000);
    chk(targ, "TARG_STATUS", 32'he104_0000 | TargsM1);
    // Broadcast RSTACT with defining byte 0x00: they are cleared.
    wr_cmd(32'hc300_9501, 32'h0000_0000);
    wait_ns(20_000);
    chk(targ, "TARG_STATUS", 32'he000_0000 | TargsM1);
  endtask

  protected task endisec();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    enable_targ_full_bufs();
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wr(targ, "TARG_ADDR_0", 32'h806a_0000);
    wr_dat(0, 32'h00ea_0000);
    wait_ns(52_000);
    // Broadcast DISEC (0x01) of all events, then ENEC (0x00) of IBI, CR and HJ in turn.
    wr_cmd(32'h8080_8081, 32'h0000_000b);
    wr_cmd(32'h8080_8001, 32'h0000_0001);
    wr_cmd(32'h8080_8001, 32'h0000_0002);
    wr_cmd(32'h8080_8001, 32'h0000_0008);
    wait_ns(50_000);
    // Give the second Virtual Target an address, then Broadcast DISEC of IBI.
    wr(targ, "TARG_ADDR_1", 32'h8073_0000);
    wr_cmd(32'h8080_8081, 32'h0000_0001);
    wait_ns(20_000);
  endtask

  protected task mxl();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    enable_targ_full_bufs();
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wr(targ, "TARG_ADDR_0", 32'h806a_0000);
    wr_dat(0, 32'h00ea_0000);
    wait_ns(52_000);
    // Direct SETMWL (0x89) of 0x1234, with Immediate Data Transfer Commands.
    wr_cmd(32'h0000_c481, 32'h0000_0000);
    wr_cmd(32'hc100_c481, 32'h0000_3412);
    // Direct SETMRL (0x8a) of 0x5678 and 0xcd, with a Regular Transfer Command.
    wr(ctrl, "XFER_DATA_PORT", 32'h00cd_7856);
    wr_cmd(32'h0000_c501, 32'h0000_0000);
    wr_cmd(32'hc000_c500, 32'h0003_0000);
    wait_ns(20_000);
  endtask

  virtual task body();
    case (ccc)
      "rstact":  rstact();
      "endisec": endisec();
      "mxl":     mxl();
      default:   `uvm_fatal(`gfn, $sformatf("Unknown CCC test %0s", ccc))
    endcase
  endtask : body

endclass : i3c_targ_ccc_vseq
