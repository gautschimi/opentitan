// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

package pinmux_pkg;

  import pinmux_reg_pkg::*;
  import prim_pad_wrapper_pkg::*;

  parameter int NumIOs     = NMioPads + NDioPads;
  parameter int NDFTStraps = 2;
  parameter int NTapStraps = 2;

  // Since the target-specific top-levels often have slightly different debug signal positions, we
  // need a way to pass this info from the target specific top-level into the pinmux logic. The
  // datastructure below serves this purpose. Note that all the indices below are with respect to
  // the concatenated {DIO, MIO} packed array.
  typedef struct packed {
    integer                   tck_idx;
    integer                   tms_idx;
    integer                   trst_idx;
    integer                   tdi_idx;
    integer                   tdo_idx;
    integer                   tap_strap0_idx;
    integer                   tap_strap1_idx;
    integer                   dft_strap0_idx;
    integer                   dft_strap1_idx;
    integer                   usb_dp_idx;
    integer                   usb_dn_idx;
    integer                   usb_sense_idx;
    pad_type_e [NDioPads-1:0] dio_pad_type;
    pad_type_e [NMioPads-1:0] mio_pad_type;
    scan_role_e [NDioPads-1:0] dio_scan_role;
    scan_role_e [NMioPads-1:0] mio_scan_role;
  } target_cfg_t;

  parameter target_cfg_t DefaultTargetCfg = '{
    tck_idx:           0,
    tms_idx:           0,
    trst_idx:          0,
    tdi_idx:           0,
    tdo_idx:           0,
    tap_strap0_idx:    0,
    tap_strap1_idx:    0,
    dft_strap0_idx:    0,
    dft_strap1_idx:    0,
    usb_dp_idx:        0,
    usb_dn_idx:        0,
    usb_sense_idx:     0,
    dio_pad_type:      {NDioPads{BidirStd}},
    mio_pad_type:      {NMioPads{BidirStd}},
    dio_scan_role:     {NDioPads{NoScan}},
    mio_scan_role:     {NMioPads{NoScan}}
  };

  // Widths of the dense mux vectors aligned to power of two to avoid Xes. Input has two constant
  // options (0, 1) and output has 3 (0, 1, high-Z).
  parameter int AlignedMioInMuxSize  = 2**$clog2(NMioPads + 2);
  parameter int AlignedMioOutMuxSize = 2**$clog2(NMioPeriphOut + 3);

  // Legal MIO_PERIPH_INSEL values for each MIO peripheral input. LSB corresponds to lowest index.
  // Includes static options.
  parameter logic [NMioPeriphIn-1:0][NMioPads+1:0] MioPeriphInselLegal = {
    49'h1ffffffffffff, // 37: usbdev_sense
    49'h1ffffffffffff, // 36: flash_ctrl_tdi
    49'h1ffffffffffff, // 35: flash_ctrl_tms
    49'h1ffffffffffff, // 34: flash_ctrl_tck
    49'h1ffffffffffff, // 33: uart1_rx
    49'h1ffffffffffff, // 32: uart0_rx
    49'h1ffffffffffff, // 31: gpio0_gpio[31]
    49'h1ffffffffffff, // 30: gpio0_gpio[30]
    49'h1ffffffffffff, // 29: gpio0_gpio[29]
    49'h1ffffffffffff, // 28: gpio0_gpio[28]
    49'h1ffffffffffff, // 27: gpio0_gpio[27]
    49'h1ffffffffffff, // 26: gpio0_gpio[26]
    49'h1ffffffffffff, // 25: gpio0_gpio[25]
    49'h1ffffffffffff, // 24: gpio0_gpio[24]
    49'h1ffffffffffff, // 23: gpio0_gpio[23]
    49'h1ffffffffffff, // 22: gpio0_gpio[22]
    49'h1ffffffffffff, // 21: gpio0_gpio[21]
    49'h1ffffffffffff, // 20: gpio0_gpio[20]
    49'h1ffffffffffff, // 19: gpio0_gpio[19]
    49'h1ffffffffffff, // 18: gpio0_gpio[18]
    49'h1ffffffffffff, // 17: gpio0_gpio[17]
    49'h1ffffffffffff, // 16: gpio0_gpio[16]
    49'h1ffffffffffff, // 15: gpio0_gpio[15]
    49'h1ffffffffffff, // 14: gpio0_gpio[14]
    49'h1ffffffffffff, // 13: gpio0_gpio[13]
    49'h1ffffffffffff, // 12: gpio0_gpio[12]
    49'h1ffffffffffff, // 11: gpio0_gpio[11]
    49'h1ffffffffffff, // 10: gpio0_gpio[10]
    49'h1ffffffffffff, //  9: gpio0_gpio[9]
    49'h1ffffffffffff, //  8: gpio0_gpio[8]
    49'h1ffffffffffff, //  7: gpio0_gpio[7]
    49'h1ffffffffffff, //  6: gpio0_gpio[6]
    49'h1ffffffffffff, //  5: gpio0_gpio[5]
    49'h1ffffffffffff, //  4: gpio0_gpio[4]
    49'h1ffffffffffff, //  3: gpio0_gpio[3]
    49'h1ffffffffffff, //  2: gpio0_gpio[2]
    49'h1ffffffffffff, //  1: gpio0_gpio[1]
    49'h1ffffffffffff  //  0: gpio0_gpio[0]
  };

  // Legal MIO_OUTSEL values for each MIO pad. LSB corresponds to lowest index. Includes static
  // options.
  parameter logic [NMioPads-1:0][NMioPeriphOut+2:0] MioOutselLegal = {
    38'h3fffffffff, // 46: IOR13
    38'h3fffffffff, // 45: IOR12
    38'h3fffffffff, // 44: IOR11
    38'h3fffffffff, // 43: IOR10
    38'h3fffffffff, // 42: IOR7
    38'h3fffffffff, // 41: IOR6
    38'h3fffffffff, // 40: IOR5
    38'h3fffffffff, // 39: IOR4
    38'h3fffffffff, // 38: IOR3
    38'h3fffffffff, // 37: IOR2
    38'h3fffffffff, // 36: IOR1
    38'h3fffffffff, // 35: IOR0
    38'h3fffffffff, // 34: IOC12
    38'h3fffffffff, // 33: IOC11
    38'h3fffffffff, // 32: IOC10
    38'h3fffffffff, // 31: IOC9
    38'h3fffffffff, // 30: IOC8
    38'h3fffffffff, // 29: IOC7
    38'h3fffffffff, // 28: IOC6
    38'h3fffffffff, // 27: IOC5
    38'h3fffffffff, // 26: IOC4
    38'h3fffffffff, // 25: IOC3
    38'h3fffffffff, // 24: IOC2
    38'h3fffffffff, // 23: IOC1
    38'h3fffffffff, // 22: IOC0
    38'h3fffffffff, // 21: IOB12
    38'h3fffffffff, // 20: IOB11
    38'h3fffffffff, // 19: IOB10
    38'h3fffffffff, // 18: IOB9
    38'h3fffffffff, // 17: IOB8
    38'h3fffffffff, // 16: IOB7
    38'h3fffffffff, // 15: IOB6
    38'h3fffffffff, // 14: IOB5
    38'h3fffffffff, // 13: IOB4
    38'h3fffffffff, // 12: IOB3
    38'h3fffffffff, // 11: IOB2
    38'h3fffffffff, // 10: IOB1
    38'h3fffffffff, //  9: IOB0
    38'h3fffffffff, //  8: IOA8
    38'h3fffffffff, //  7: IOA7
    38'h3fffffffff, //  6: IOA6
    38'h3fffffffff, //  5: IOA5
    38'h3fffffffff, //  4: IOA4
    38'h3fffffffff, //  3: IOA3
    38'h3fffffffff, //  2: IOA2
    38'h3fffffffff, //  1: IOA1
    38'h3fffffffff  //  0: IOA0
  };

  // Width of the MIO_PERIPH_INSEL and MIO_OUTSEL fields.
  parameter int MioInselWidth  = $clog2(NMioPads + 2);
  parameter int MioOutselWidth = $clog2(NMioPeriphOut + 3);

  // Select values of the constant options used for unused index values.
  parameter int unsigned MioInselConst0 = 0;
  parameter int unsigned MioOutselHighZ = 2;

  // Reset values of the MIO_PERIPH_INSEL CSRs. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][MioInselWidth-1:0] MioPeriphInselResval = {
    6'd0, // 37: usbdev_sense
    6'd0, // 36: flash_ctrl_tdi
    6'd0, // 35: flash_ctrl_tms
    6'd0, // 34: flash_ctrl_tck
    6'd0, // 33: uart1_rx
    6'd0, // 32: uart0_rx
    6'd0, // 31: gpio0_gpio[31]
    6'd0, // 30: gpio0_gpio[30]
    6'd0, // 29: gpio0_gpio[29]
    6'd0, // 28: gpio0_gpio[28]
    6'd0, // 27: gpio0_gpio[27]
    6'd0, // 26: gpio0_gpio[26]
    6'd0, // 25: gpio0_gpio[25]
    6'd0, // 24: gpio0_gpio[24]
    6'd0, // 23: gpio0_gpio[23]
    6'd0, // 22: gpio0_gpio[22]
    6'd0, // 21: gpio0_gpio[21]
    6'd0, // 20: gpio0_gpio[20]
    6'd0, // 19: gpio0_gpio[19]
    6'd0, // 18: gpio0_gpio[18]
    6'd0, // 17: gpio0_gpio[17]
    6'd0, // 16: gpio0_gpio[16]
    6'd0, // 15: gpio0_gpio[15]
    6'd0, // 14: gpio0_gpio[14]
    6'd0, // 13: gpio0_gpio[13]
    6'd0, // 12: gpio0_gpio[12]
    6'd0, // 11: gpio0_gpio[11]
    6'd0, // 10: gpio0_gpio[10]
    6'd0, //  9: gpio0_gpio[9]
    6'd0, //  8: gpio0_gpio[8]
    6'd0, //  7: gpio0_gpio[7]
    6'd0, //  6: gpio0_gpio[6]
    6'd0, //  5: gpio0_gpio[5]
    6'd0, //  4: gpio0_gpio[4]
    6'd0, //  3: gpio0_gpio[3]
    6'd0, //  2: gpio0_gpio[2]
    6'd0, //  1: gpio0_gpio[1]
    6'd0  //  0: gpio0_gpio[0]
  };

  // Reset values of the MIO_OUTSEL CSRs. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][MioOutselWidth-1:0] MioOutselResval = {
    6'd2, // 46: IOR13
    6'd2, // 45: IOR12
    6'd2, // 44: IOR11
    6'd2, // 43: IOR10
    6'd2, // 42: IOR7
    6'd2, // 41: IOR6
    6'd2, // 40: IOR5
    6'd2, // 39: IOR4
    6'd2, // 38: IOR3
    6'd2, // 37: IOR2
    6'd2, // 36: IOR1
    6'd2, // 35: IOR0
    6'd2, // 34: IOC12
    6'd2, // 33: IOC11
    6'd2, // 32: IOC10
    6'd2, // 31: IOC9
    6'd2, // 30: IOC8
    6'd2, // 29: IOC7
    6'd2, // 28: IOC6
    6'd2, // 27: IOC5
    6'd2, // 26: IOC4
    6'd2, // 25: IOC3
    6'd2, // 24: IOC2
    6'd2, // 23: IOC1
    6'd2, // 22: IOC0
    6'd2, // 21: IOB12
    6'd2, // 20: IOB11
    6'd2, // 19: IOB10
    6'd2, // 18: IOB9
    6'd2, // 17: IOB8
    6'd2, // 16: IOB7
    6'd2, // 15: IOB6
    6'd2, // 14: IOB5
    6'd2, // 13: IOB4
    6'd2, // 12: IOB3
    6'd2, // 11: IOB2
    6'd2, // 10: IOB1
    6'd2, //  9: IOB0
    6'd2, //  8: IOA8
    6'd2, //  7: IOA7
    6'd2, //  6: IOA6
    6'd2, //  5: IOA5
    6'd2, //  4: IOA4
    6'd2, //  3: IOA3
    6'd2, //  2: IOA2
    6'd2, //  1: IOA1
    6'd2  //  0: IOA0
  };

  // The select CSRs are external and the primary partition only stores the legal values, as an
  // index into the legal values of each select (bit positions set in MioPeriphInselLegal and
  // MioOutselLegal, counted from the LSB). The selects muxed in the secondary partition are
  // forwarded as these indices through p2s_t, packed into one vector each.
  // Index width of each MIO_PERIPH_INSEL select. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][31:0] MioPeriphInselIdxWidth = {
    32'd6, // 37: usbdev_sense
    32'd6, // 36: flash_ctrl_tdi
    32'd6, // 35: flash_ctrl_tms
    32'd6, // 34: flash_ctrl_tck
    32'd6, // 33: uart1_rx
    32'd6, // 32: uart0_rx
    32'd6, // 31: gpio0_gpio[31]
    32'd6, // 30: gpio0_gpio[30]
    32'd6, // 29: gpio0_gpio[29]
    32'd6, // 28: gpio0_gpio[28]
    32'd6, // 27: gpio0_gpio[27]
    32'd6, // 26: gpio0_gpio[26]
    32'd6, // 25: gpio0_gpio[25]
    32'd6, // 24: gpio0_gpio[24]
    32'd6, // 23: gpio0_gpio[23]
    32'd6, // 22: gpio0_gpio[22]
    32'd6, // 21: gpio0_gpio[21]
    32'd6, // 20: gpio0_gpio[20]
    32'd6, // 19: gpio0_gpio[19]
    32'd6, // 18: gpio0_gpio[18]
    32'd6, // 17: gpio0_gpio[17]
    32'd6, // 16: gpio0_gpio[16]
    32'd6, // 15: gpio0_gpio[15]
    32'd6, // 14: gpio0_gpio[14]
    32'd6, // 13: gpio0_gpio[13]
    32'd6, // 12: gpio0_gpio[12]
    32'd6, // 11: gpio0_gpio[11]
    32'd6, // 10: gpio0_gpio[10]
    32'd6, //  9: gpio0_gpio[9]
    32'd6, //  8: gpio0_gpio[8]
    32'd6, //  7: gpio0_gpio[7]
    32'd6, //  6: gpio0_gpio[6]
    32'd6, //  5: gpio0_gpio[5]
    32'd6, //  4: gpio0_gpio[4]
    32'd6, //  3: gpio0_gpio[3]
    32'd6, //  2: gpio0_gpio[2]
    32'd6, //  1: gpio0_gpio[1]
    32'd6  //  0: gpio0_gpio[0]
  };

  // Offset of each MIO_PERIPH_INSEL index in p2s_t.mio_periph_insel_idx. Only valid for the
  // peripheral inputs muxed in the secondary partition. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][31:0] MioPeriphInselIdxOffset = {
    32'd0, // 37: usbdev_sense
    32'd0, // 36: flash_ctrl_tdi
    32'd0, // 35: flash_ctrl_tms
    32'd0, // 34: flash_ctrl_tck
    32'd0, // 33: uart1_rx
    32'd0, // 32: uart0_rx
    32'd0, // 31: gpio0_gpio[31]
    32'd0, // 30: gpio0_gpio[30]
    32'd0, // 29: gpio0_gpio[29]
    32'd0, // 28: gpio0_gpio[28]
    32'd0, // 27: gpio0_gpio[27]
    32'd0, // 26: gpio0_gpio[26]
    32'd0, // 25: gpio0_gpio[25]
    32'd0, // 24: gpio0_gpio[24]
    32'd0, // 23: gpio0_gpio[23]
    32'd0, // 22: gpio0_gpio[22]
    32'd0, // 21: gpio0_gpio[21]
    32'd0, // 20: gpio0_gpio[20]
    32'd0, // 19: gpio0_gpio[19]
    32'd0, // 18: gpio0_gpio[18]
    32'd0, // 17: gpio0_gpio[17]
    32'd0, // 16: gpio0_gpio[16]
    32'd0, // 15: gpio0_gpio[15]
    32'd0, // 14: gpio0_gpio[14]
    32'd0, // 13: gpio0_gpio[13]
    32'd0, // 12: gpio0_gpio[12]
    32'd0, // 11: gpio0_gpio[11]
    32'd0, // 10: gpio0_gpio[10]
    32'd0, //  9: gpio0_gpio[9]
    32'd0, //  8: gpio0_gpio[8]
    32'd0, //  7: gpio0_gpio[7]
    32'd0, //  6: gpio0_gpio[6]
    32'd0, //  5: gpio0_gpio[5]
    32'd0, //  4: gpio0_gpio[4]
    32'd0, //  3: gpio0_gpio[3]
    32'd0, //  2: gpio0_gpio[2]
    32'd0, //  1: gpio0_gpio[1]
    32'd0  //  0: gpio0_gpio[0]
  };

  // Index width of each MIO_OUTSEL select. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][31:0] MioOutselIdxWidth = {
    32'd6, // 46: IOR13
    32'd6, // 45: IOR12
    32'd6, // 44: IOR11
    32'd6, // 43: IOR10
    32'd6, // 42: IOR7
    32'd6, // 41: IOR6
    32'd6, // 40: IOR5
    32'd6, // 39: IOR4
    32'd6, // 38: IOR3
    32'd6, // 37: IOR2
    32'd6, // 36: IOR1
    32'd6, // 35: IOR0
    32'd6, // 34: IOC12
    32'd6, // 33: IOC11
    32'd6, // 32: IOC10
    32'd6, // 31: IOC9
    32'd6, // 30: IOC8
    32'd6, // 29: IOC7
    32'd6, // 28: IOC6
    32'd6, // 27: IOC5
    32'd6, // 26: IOC4
    32'd6, // 25: IOC3
    32'd6, // 24: IOC2
    32'd6, // 23: IOC1
    32'd6, // 22: IOC0
    32'd6, // 21: IOB12
    32'd6, // 20: IOB11
    32'd6, // 19: IOB10
    32'd6, // 18: IOB9
    32'd6, // 17: IOB8
    32'd6, // 16: IOB7
    32'd6, // 15: IOB6
    32'd6, // 14: IOB5
    32'd6, // 13: IOB4
    32'd6, // 12: IOB3
    32'd6, // 11: IOB2
    32'd6, // 10: IOB1
    32'd6, //  9: IOB0
    32'd6, //  8: IOA8
    32'd6, //  7: IOA7
    32'd6, //  6: IOA6
    32'd6, //  5: IOA5
    32'd6, //  4: IOA4
    32'd6, //  3: IOA3
    32'd6, //  2: IOA2
    32'd6, //  1: IOA1
    32'd6  //  0: IOA0
  };

  // Offset of each MIO_OUTSEL index in p2s_t.mio_outsel_idx. Only valid for the pads muxed in
  // the secondary partition. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][31:0] MioOutselIdxOffset = {
    32'd0, // 46: IOR13
    32'd0, // 45: IOR12
    32'd0, // 44: IOR11
    32'd0, // 43: IOR10
    32'd0, // 42: IOR7
    32'd0, // 41: IOR6
    32'd0, // 40: IOR5
    32'd0, // 39: IOR4
    32'd0, // 38: IOR3
    32'd0, // 37: IOR2
    32'd0, // 36: IOR1
    32'd0, // 35: IOR0
    32'd0, // 34: IOC12
    32'd0, // 33: IOC11
    32'd0, // 32: IOC10
    32'd0, // 31: IOC9
    32'd0, // 30: IOC8
    32'd0, // 29: IOC7
    32'd0, // 28: IOC6
    32'd0, // 27: IOC5
    32'd0, // 26: IOC4
    32'd0, // 25: IOC3
    32'd0, // 24: IOC2
    32'd0, // 23: IOC1
    32'd0, // 22: IOC0
    32'd0, // 21: IOB12
    32'd0, // 20: IOB11
    32'd0, // 19: IOB10
    32'd0, // 18: IOB9
    32'd0, // 17: IOB8
    32'd0, // 16: IOB7
    32'd0, // 15: IOB6
    32'd0, // 14: IOB5
    32'd0, // 13: IOB4
    32'd0, // 12: IOB3
    32'd0, // 11: IOB2
    32'd0, // 10: IOB1
    32'd0, //  9: IOB0
    32'd0, //  8: IOA8
    32'd0, //  7: IOA7
    32'd0, //  6: IOA6
    32'd0, //  5: IOA5
    32'd0, //  4: IOA4
    32'd0, //  3: IOA3
    32'd0, //  2: IOA2
    32'd0, //  1: IOA1
    32'd0  //  0: IOA0
  };

  // Widths of the index vectors in p2s_t, at least 1.
  parameter int P2sInselIdxWidth  = 1;
  parameter int P2sOutselIdxWidth = 1;

  // Conversion between select value and index at elaboration time. These functions loop over all
  // select values, so they are only meant for constants.
  parameter int SelValWidth  = (MioInselWidth > MioOutselWidth) ? MioInselWidth : MioOutselWidth;
  parameter int SelMaskWidth = 2**SelValWidth;

  // Index of a legal select value, which is the number of legal values below it.
  // Illegal values must be filtered out by the caller.
  function automatic int unsigned sel_encode(logic [SelMaskWidth-1:0] legal, int unsigned value);
    sel_encode = 0;
    for (int unsigned i = 0; i < SelMaskWidth; i++) begin
      if (i < value && legal[i]) begin
        sel_encode++;
      end
    end
  endfunction

  // Select value of an index.
  // Returns dflt for indices beyond the number of legal values.
  function automatic int unsigned sel_decode(logic [SelMaskWidth-1:0] legal, int unsigned idx,
                                             int unsigned dflt);
    int unsigned rank = 0;
    sel_decode = dflt;
    for (int unsigned i = 0; i < SelMaskWidth; i++) begin
      if (legal[i]) begin
        if (idx == rank) begin
          sel_decode = i;
        end
        rank++;
      end
    end
  endfunction

  // Type to define which partition handles the muxing of a MIO peripheral input.
  typedef enum logic [1:0] {
    MuxPartPrimary   = 2'b01,
    MuxPartSecondary = 2'b10,
    MuxPartBoth      = 2'b11
  } muxing_partition_e;

  // Defines for each MIO peripheral input in which partition the INSEL muxing resides. LSB
  // corresponds to lowest index.
  parameter muxing_partition_e [NMioPeriphIn-1:0] MioPeriphInselPartition = {
    MuxPartPrimary, // 37: usbdev_sense
    MuxPartPrimary, // 36: flash_ctrl_tdi
    MuxPartPrimary, // 35: flash_ctrl_tms
    MuxPartPrimary, // 34: flash_ctrl_tck
    MuxPartPrimary, // 33: uart1_rx
    MuxPartPrimary, // 32: uart0_rx
    MuxPartPrimary, // 31: gpio0_gpio[31]
    MuxPartPrimary, // 30: gpio0_gpio[30]
    MuxPartPrimary, // 29: gpio0_gpio[29]
    MuxPartPrimary, // 28: gpio0_gpio[28]
    MuxPartPrimary, // 27: gpio0_gpio[27]
    MuxPartPrimary, // 26: gpio0_gpio[26]
    MuxPartPrimary, // 25: gpio0_gpio[25]
    MuxPartPrimary, // 24: gpio0_gpio[24]
    MuxPartPrimary, // 23: gpio0_gpio[23]
    MuxPartPrimary, // 22: gpio0_gpio[22]
    MuxPartPrimary, // 21: gpio0_gpio[21]
    MuxPartPrimary, // 20: gpio0_gpio[20]
    MuxPartPrimary, // 19: gpio0_gpio[19]
    MuxPartPrimary, // 18: gpio0_gpio[18]
    MuxPartPrimary, // 17: gpio0_gpio[17]
    MuxPartPrimary, // 16: gpio0_gpio[16]
    MuxPartPrimary, // 15: gpio0_gpio[15]
    MuxPartPrimary, // 14: gpio0_gpio[14]
    MuxPartPrimary, // 13: gpio0_gpio[13]
    MuxPartPrimary, // 12: gpio0_gpio[12]
    MuxPartPrimary, // 11: gpio0_gpio[11]
    MuxPartPrimary, // 10: gpio0_gpio[10]
    MuxPartPrimary, //  9: gpio0_gpio[9]
    MuxPartPrimary, //  8: gpio0_gpio[8]
    MuxPartPrimary, //  7: gpio0_gpio[7]
    MuxPartPrimary, //  6: gpio0_gpio[6]
    MuxPartPrimary, //  5: gpio0_gpio[5]
    MuxPartPrimary, //  4: gpio0_gpio[4]
    MuxPartPrimary, //  3: gpio0_gpio[3]
    MuxPartPrimary, //  2: gpio0_gpio[2]
    MuxPartPrimary, //  1: gpio0_gpio[1]
    MuxPartPrimary  //  0: gpio0_gpio[0]
  };

  // Whether the source of each MIO_OUTSEL value is in the primary partition. LSB corresponds to
  // lowest index. Includes the static options, which exist in both partitions.
  parameter logic [AlignedMioOutMuxSize-1:0] MioPeriphOutFromPrimary = AlignedMioOutMuxSize'({
    1'b1, // 37: flash_ctrl_tdo
    1'b1, // 36: uart1_tx
    1'b1, // 35: uart0_tx
    1'b1, // 34: gpio0_gpio[31]
    1'b1, // 33: gpio0_gpio[30]
    1'b1, // 32: gpio0_gpio[29]
    1'b1, // 31: gpio0_gpio[28]
    1'b1, // 30: gpio0_gpio[27]
    1'b1, // 29: gpio0_gpio[26]
    1'b1, // 28: gpio0_gpio[25]
    1'b1, // 27: gpio0_gpio[24]
    1'b1, // 26: gpio0_gpio[23]
    1'b1, // 25: gpio0_gpio[22]
    1'b1, // 24: gpio0_gpio[21]
    1'b1, // 23: gpio0_gpio[20]
    1'b1, // 22: gpio0_gpio[19]
    1'b1, // 21: gpio0_gpio[18]
    1'b1, // 20: gpio0_gpio[17]
    1'b1, // 19: gpio0_gpio[16]
    1'b1, // 18: gpio0_gpio[15]
    1'b1, // 17: gpio0_gpio[14]
    1'b1, // 16: gpio0_gpio[13]
    1'b1, // 15: gpio0_gpio[12]
    1'b1, // 14: gpio0_gpio[11]
    1'b1, // 13: gpio0_gpio[10]
    1'b1, // 12: gpio0_gpio[9]
    1'b1, // 11: gpio0_gpio[8]
    1'b1, // 10: gpio0_gpio[7]
    1'b1, //  9: gpio0_gpio[6]
    1'b1, //  8: gpio0_gpio[5]
    1'b1, //  7: gpio0_gpio[4]
    1'b1, //  6: gpio0_gpio[3]
    1'b1, //  5: gpio0_gpio[2]
    1'b1, //  4: gpio0_gpio[1]
    1'b1, //  3: gpio0_gpio[0]
    3'b111  // 2..0: static options
  });

  // Defines for each MIO pad in which partition the OUTSEL muxing resides. LSB corresponds to
  // lowest index.
  parameter logic [NMioPads-1:0] MioPadMuxedInPrimary = {
    1'b1, // 46: IOR13
    1'b1, // 45: IOR12
    1'b1, // 44: IOR11
    1'b1, // 43: IOR10
    1'b1, // 42: IOR7
    1'b1, // 41: IOR6
    1'b1, // 40: IOR5
    1'b1, // 39: IOR4
    1'b1, // 38: IOR3
    1'b1, // 37: IOR2
    1'b1, // 36: IOR1
    1'b1, // 35: IOR0
    1'b1, // 34: IOC12
    1'b1, // 33: IOC11
    1'b1, // 32: IOC10
    1'b1, // 31: IOC9
    1'b1, // 30: IOC8
    1'b1, // 29: IOC7
    1'b1, // 28: IOC6
    1'b1, // 27: IOC5
    1'b1, // 26: IOC4
    1'b1, // 25: IOC3
    1'b1, // 24: IOC2
    1'b1, // 23: IOC1
    1'b1, // 22: IOC0
    1'b1, // 21: IOB12
    1'b1, // 20: IOB11
    1'b1, // 19: IOB10
    1'b1, // 18: IOB9
    1'b1, // 17: IOB8
    1'b1, // 16: IOB7
    1'b1, // 15: IOB6
    1'b1, // 14: IOB5
    1'b1, // 13: IOB4
    1'b1, // 12: IOB3
    1'b1, // 11: IOB2
    1'b1, // 10: IOB1
    1'b1, //  9: IOB0
    1'b1, //  8: IOA8
    1'b1, //  7: IOA7
    1'b1, //  6: IOA6
    1'b1, //  5: IOA5
    1'b1, //  4: IOA4
    1'b1, //  3: IOA3
    1'b1, //  2: IOA2
    1'b1, //  1: IOA1
    1'b1  //  0: IOA0
  };

  // Whether any MIO peripheral input is muxed in the primary or secondary partition.
  parameter bit AnyMioInMuxedInPrimary   =
      |(MioPeriphInselPartition & {NMioPeriphIn{MuxPartPrimary}});
  parameter bit AnyMioInMuxedInSecondary =
      |(MioPeriphInselPartition & {NMioPeriphIn{MuxPartSecondary}});

  // Whether any MIO pad is muxed in the primary or secondary partition.
  parameter bit AnyMioPadMuxedInPrimary   = |MioPadMuxedInPrimary;
  parameter bit AnyMioPadMuxedInSecondary = !(&MioPadMuxedInPrimary);

  // Whether the peripheral connected to each DIO pad is in the primary partition. LSB corresponds
  // to lowest index.
  parameter logic [NDioPads-1:0] DioPadSourceInPrimary = {
    1'b1, // 13: spi_host0_csb
    1'b1, // 12: spi_host0_sck
    1'b1, // 11: spi_device_csb
    1'b1, // 10: spi_device_sck
    1'b1, //  9: usbdev_usb_dn
    1'b1, //  8: usbdev_usb_dp
    1'b1, //  7: spi_device_sd[3]
    1'b1, //  6: spi_device_sd[2]
    1'b1, //  5: spi_device_sd[1]
    1'b1, //  4: spi_device_sd[0]
    1'b1, //  3: spi_host0_sd[3]
    1'b1, //  2: spi_host0_sd[2]
    1'b1, //  1: spi_host0_sd[1]
    1'b1  //  0: spi_host0_sd[0]
  };

  // Reset values of the MIO_PAD_ATTR CSRs defined by the top. LSB corresponds to lowest index.
  parameter pad_attr_t [NMioPads-1:0] MioPadAttrResval = {
    pad_attr_t'{default: '0}, // 46: IOR13
    pad_attr_t'{default: '0}, // 45: IOR12
    pad_attr_t'{default: '0}, // 44: IOR11
    pad_attr_t'{default: '0}, // 43: IOR10
    pad_attr_t'{default: '0}, // 42: IOR7
    pad_attr_t'{default: '0}, // 41: IOR6
    pad_attr_t'{default: '0}, // 40: IOR5
    pad_attr_t'{default: '0}, // 39: IOR4
    pad_attr_t'{default: '0}, // 38: IOR3
    pad_attr_t'{default: '0}, // 37: IOR2
    pad_attr_t'{default: '0}, // 36: IOR1
    pad_attr_t'{default: '0}, // 35: IOR0
    pad_attr_t'{default: '0}, // 34: IOC12
    pad_attr_t'{default: '0}, // 33: IOC11
    pad_attr_t'{default: '0}, // 32: IOC10
    pad_attr_t'{default: '0}, // 31: IOC9
    pad_attr_t'{pull_en: 1'h1, default: '0}, // 30: IOC8
    pad_attr_t'{default: '0}, // 29: IOC7
    pad_attr_t'{default: '0}, // 28: IOC6
    pad_attr_t'{default: '0}, // 27: IOC5
    pad_attr_t'{default: '0}, // 26: IOC4
    pad_attr_t'{default: '0}, // 25: IOC3
    pad_attr_t'{default: '0}, // 24: IOC2
    pad_attr_t'{default: '0}, // 23: IOC1
    pad_attr_t'{default: '0}, // 22: IOC0
    pad_attr_t'{default: '0}, // 21: IOB12
    pad_attr_t'{default: '0}, // 20: IOB11
    pad_attr_t'{default: '0}, // 19: IOB10
    pad_attr_t'{default: '0}, // 18: IOB9
    pad_attr_t'{default: '0}, // 17: IOB8
    pad_attr_t'{default: '0}, // 16: IOB7
    pad_attr_t'{default: '0}, // 15: IOB6
    pad_attr_t'{default: '0}, // 14: IOB5
    pad_attr_t'{default: '0}, // 13: IOB4
    pad_attr_t'{default: '0}, // 12: IOB3
    pad_attr_t'{default: '0}, // 11: IOB2
    pad_attr_t'{default: '0}, // 10: IOB1
    pad_attr_t'{default: '0}, //  9: IOB0
    pad_attr_t'{default: '0}, //  8: IOA8
    pad_attr_t'{default: '0}, //  7: IOA7
    pad_attr_t'{default: '0}, //  6: IOA6
    pad_attr_t'{default: '0}, //  5: IOA5
    pad_attr_t'{default: '0}, //  4: IOA4
    pad_attr_t'{default: '0}, //  3: IOA3
    pad_attr_t'{default: '0}, //  2: IOA2
    pad_attr_t'{default: '0}, //  1: IOA1
    pad_attr_t'{default: '0}  //  0: IOA0
  };

  // Reset values of the DIO_PAD_ATTR CSRs defined by the top. LSB corresponds to lowest index.
  parameter pad_attr_t [NDioPads-1:0] DioPadAttrResval = {
    pad_attr_t'{default: '0}, // 13: SPI_HOST_CS_L
    pad_attr_t'{default: '0}, // 12: SPI_HOST_CLK
    pad_attr_t'{default: '0}, // 11: SPI_DEV_CS_L
    pad_attr_t'{default: '0}, // 10: SPI_DEV_CLK
    pad_attr_t'{default: '0}, //  9: usbdev_usb_dn
    pad_attr_t'{default: '0}, //  8: usbdev_usb_dp
    pad_attr_t'{default: '0}, //  7: SPI_DEV_D3
    pad_attr_t'{default: '0}, //  6: SPI_DEV_D2
    pad_attr_t'{default: '0}, //  5: SPI_DEV_D1
    pad_attr_t'{default: '0}, //  4: SPI_DEV_D0
    pad_attr_t'{default: '0}, //  3: SPI_HOST_D3
    pad_attr_t'{default: '0}, //  2: SPI_HOST_D2
    pad_attr_t'{default: '0}, //  1: SPI_HOST_D1
    pad_attr_t'{default: '0}  //  0: SPI_HOST_D0
  };

  // Wakeup Detector Modes
  typedef enum logic [2:0] {
    Posedge   = 3'b000,
    Negedge   = 3'b001,
    Edge      = 3'b010,
    HighTimed = 3'b011,
    LowTimed  = 3'b100
  } wkup_mode_e;

  // Interface with LC controller
  typedef struct packed {
    logic                  valid;
    logic [NDFTStraps-1:0] straps;
  } dft_strap_test_req_t;

  typedef enum logic [NTapStraps-1:0] {
    FuncSel   = 2'b00,
    LcTapSel  = 2'b01,
    RvTapSel  = 2'b10,
    DftTapSel = 2'b11
  } tap_strap_t;

  // Intra-IP connections
  typedef struct packed {
    logic [NMioPads-1:0] mio_in;
    logic [NDioPads-1:0] dio_to_periph;
    // Selects of the muxes in the secondary partition, as indices into their legal values.
    logic [P2sInselIdxWidth-1:0]  mio_periph_insel_idx;
    logic [P2sOutselIdxWidth-1:0] mio_outsel_idx;
    pinmux_reg2hw_t reg2hw;
  } p2s_t;

  typedef struct packed {
    logic [NMioPeriphOut-1:0] periph_data;
    logic [NMioPeriphOut-1:0] periph_oe;
    logic [NMioPads-1:0] pad_data;
    logic [NMioPads-1:0] pad_oe;
    logic [NDioPads-1:0] periph_to_dio;
    logic [NDioPads-1:0] periph_to_dio_oe;
  } s2p_t;

endpackage : pinmux_pkg
