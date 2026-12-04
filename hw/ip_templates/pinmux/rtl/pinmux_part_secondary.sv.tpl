// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// The secondary partition of pinmux. This partition can be powered off in deep sleep, so it only
// contains muxing logic for signals only used/driven by peripherals which are in the same domain.

module pinmux_part_secondary
  import pinmux_pkg::*;
  import pinmux_reg_pkg::*;
(
  // clk and rst are unused but topgen requires each partition to have a clock and reset.
  input clk_i,
  input rst_ni,

  // Muxed Peripheral side
  input        [NMioPeriphOut-1:0] periph_to_mio_i,
  input        [NMioPeriphOut-1:0] periph_to_mio_oe_i,
  output logic [NMioPeriphIn-1:0]  mio_to_periph_o,
  // Dedicated Peripheral side
  input        [NDioPads-1:0]      periph_to_dio_i,
  input        [NDioPads-1:0]      periph_to_dio_oe_i,
  output logic [NDioPads-1:0]      dio_to_periph_o,
  // Intra-IP connections
  input  p2s_t p2s_i,
  output s2p_t s2p_o
);

  /////////////////////
  // MIO Input Muxes //
  /////////////////////
  // The MIO input muxes for peripherals residing in the same domain as this partition. We however
  // stack and loop over all peripherals for convenient indexing but just tie-off irrelevant
  // mio_to_periph_o signals. All raw input signals come directly from the primary partition. See
  // the primary partition for a more detailed explanation.

  // Stack input and default signals for convenient indexing below. Possible defaults are
  // constant 0 or 1. Make sure mux is aligned to a power of 2 to avoid Xes.
  logic [AlignedMioInMuxSize-1:0] mio_mux;
  assign mio_mux = AlignedMioInMuxSize'({p2s_i.mio_in, 1'b1, 1'b0});

  for (genvar k = 0; k < NMioPeriphIn; k++) begin : gen_mio_periph_in
    if (MioPeriphInselPartition[k] == MuxPartSecondary ||
        MioPeriphInselPartition[k] == MuxPartBoth) begin : gen_mio_in_mux
      // This peripheral is handled by this pinmux partition. Apply the pinmux matrix by only
      // muxing the legal options, in the order of their index. Unused index values (beyond the
      // number of legal options) select constant 0.
      localparam logic [SelMaskWidth-1:0] Legal = SelMaskWidth'(MioPeriphInselLegal[k]);
      localparam int unsigned IdxWidth = int'(MioPeriphInselIdxWidth[k]);
      localparam int unsigned IdxOffset = int'(MioPeriphInselIdxOffset[k]);
      logic [2**IdxWidth-1:0] mio_mux_legal;
      for (genvar ii = 0; ii < 2**IdxWidth; ii++) begin : gen_legal
        localparam int unsigned Src = sel_decode(Legal, ii, MioInselConst0);
        assign mio_mux_legal[ii] = mio_mux[Src];
      end

      // The actual mux. Index using the configured insel index from the primary partition.
      assign mio_to_periph_o[k] = mio_mux_legal[p2s_i.mio_periph_insel_idx[IdxOffset +: IdxWidth]];
    end else begin : gen_no_mio_in_mux
      // This peripheral is not managed by this partition. Its signal will not be used in this
      // domain. Tie it off here.
      assign mio_to_periph_o[k] = '0;
    end
  end

  if (!AnyMioInMuxedInSecondary) begin : gen_no_mio_in_muxes
    logic unused_mio_mux_all;
    assign unused_mio_mux_all = ^{mio_mux, p2s_i.mio_periph_insel_idx};
  end

  //////////////////////
  // MIO Output Muxes //
  //////////////////////
  // The MIO output muxes generate a vector with the result for each pad. However, we only provide
  // valid values for pads fully muxed in this partition. The other pads are tied-off. The primary
  // partition will mux between the two 'muxing' results.
  logic [AlignedMioOutMuxSize-1:0] periph_data, periph_oe;
  logic [NMioPads-1:0] periph_data_muxed, periph_oe_muxed;

  // We expect that the periph_to_mio[_oe]_i are tied off for peripherals not managed by this
  // partition.
  assign periph_data = AlignedMioOutMuxSize'({periph_to_mio_i,     1'b0, 1'b1, 1'b0});
  assign periph_oe   = AlignedMioOutMuxSize'({periph_to_mio_oe_i,  1'b0, 1'b1, 1'b1});

  for (genvar k = 0; k < NMioPads; k++) begin : gen_mio_out
    if (!MioPadMuxedInPrimary[k]) begin : gen_mio_out_mux
      // Apply the pinmux matrix by only muxing the legal options, in the order of their index.
      // Unused index values (beyond the number of legal options) select high-Z.
      localparam logic [SelMaskWidth-1:0] Legal = SelMaskWidth'(MioOutselLegal[k]);
      localparam int unsigned IdxWidth = int'(MioOutselIdxWidth[k]);
      localparam int unsigned IdxOffset = int'(MioOutselIdxOffset[k]);
      logic [2**IdxWidth-1:0] periph_data_legal, periph_oe_legal;
      for (genvar ii = 0; ii < 2**IdxWidth; ii++) begin : gen_legal
        localparam int unsigned Src = sel_decode(Legal, ii, MioOutselHighZ);
        assign periph_data_legal[ii] = periph_data[Src];
        assign periph_oe_legal[ii]   = periph_oe[Src];
      end

      // Mux the peripheral source based on the configured outsel index from the primary
      // partition.
      logic [IdxWidth-1:0] idx;
      assign idx = p2s_i.mio_outsel_idx[IdxOffset +: IdxWidth];
      assign periph_data_muxed[k] = periph_data_legal[idx];
      assign periph_oe_muxed[k]   = periph_oe_legal[idx];
    end else begin : gen_no_mio_out_mux
      // This output is managed by the other partition, so we tie it off to default values.
      assign periph_data_muxed[k] = '0;
      assign periph_oe_muxed[k]   = '0;
    end
  end

  if (!AnyMioPadMuxedInSecondary) begin : gen_no_mio_out_muxes
    logic unused_periph_out;
    assign unused_periph_out = ^{periph_data, periph_oe, p2s_i.mio_outsel_idx};
  end

  // Forward the raw inputs and result to the other partition.
  assign s2p_o.periph_data = periph_to_mio_i;
  assign s2p_o.periph_oe   = periph_to_mio_oe_i;
  assign s2p_o.pad_data    = periph_data_muxed;
  assign s2p_o.pad_oe      = periph_oe_muxed;

  /////////////////////
  // DIO connections //
  /////////////////////
  // Inputs are just forwarded from the pads via the other partition.
  // Outputs are forwarded to the other partition.
  assign dio_to_periph_o        = p2s_i.dio_to_periph;
  assign s2p_o.periph_to_dio    = periph_to_dio_i;
  assign s2p_o.periph_to_dio_oe = periph_to_dio_oe_i;

  ///////////////////////////
  // Unused reg2hw signals //
  ///////////////////////////
  // The INSEL and OUTSEL selects arrive as indices in p2s_i.*_idx. Their reg2hw fields only carry
  // the CSR write data.
  logic unused_reg2hw;
  assign unused_reg2hw = ^{
    p2s_i.reg2hw.mio_periph_insel,
    p2s_i.reg2hw.mio_outsel,
% if enable_rram_tap:
    p2s_i.reg2hw.rram_jtag_sel,
% endif
    p2s_i.reg2hw.alert_test,
    p2s_i.reg2hw.mio_pad_attr,
    p2s_i.reg2hw.dio_pad_attr,
    p2s_i.reg2hw.mio_pad_sleep_status,
    p2s_i.reg2hw.mio_pad_sleep_en,
    p2s_i.reg2hw.mio_pad_sleep_mode,
    p2s_i.reg2hw.dio_pad_sleep_status,
    p2s_i.reg2hw.dio_pad_sleep_en,
    p2s_i.reg2hw.dio_pad_sleep_mode,
    p2s_i.reg2hw.wkup_detector_en,
    p2s_i.reg2hw.wkup_detector,
    p2s_i.reg2hw.wkup_detector_cnt_th,
    p2s_i.reg2hw.wkup_detector_padsel,
    p2s_i.reg2hw.wkup_cause
  };

  logic unused_clk;
  logic unused_rst_n;
  assign unused_clk   = clk_i;
  assign unused_rst_n = rst_ni;

endmodule
