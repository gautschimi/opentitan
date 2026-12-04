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
    63'h1000000000000003, // 105: sysrst_ctrl_lid_open
    63'h0002000000000003, // 104: sysrst_ctrl_pwrb_in
    63'h0040000000000003, // 103: sysrst_ctrl_key2_in
    63'h0010000000000003, // 102: sysrst_ctrl_key1_in
    63'h0004000000000003, // 101: sysrst_ctrl_key0_in
    63'h0008000000000003, // 100: sysrst_ctrl_ac_present
    63'h1000000a00000003, //  99: i3c1_rstdet_sda
    63'h0800000500000003, //  98: i3c1_rstdet_scl
    63'h4000000800200003, //  97: i3c0_rstdet_sda
    63'h2000000400400003, //  96: i3c0_rstdet_scl
    63'h0010000000040003, //  95: uart3_rx
    63'h0000400048000003, //  94: uart2_rx
    63'h0040000000004003, //  93: uart1_rx
    63'h0000008000010003, //  92: uart0_rx
    63'h0000000000250003, //  91: spi_device_tpm_csb
    63'h0000000000002003, //  90: spi_device_csb
    63'h0000000000001003, //  89: spi_device_sck
    63'h1001080000000003, //  88: usbdev_sense
    63'h0400000000000003, //  87: sysrst_ctrl_flash_wp_l
    63'h0200000000000003, //  86: sysrst_ctrl_ec_rst_l
    63'h1000000a00000003, //  85: i3c1_sda
    63'h0800000500000003, //  84: i3c1_scl
    63'h4000000800200003, //  83: i3c0_sda
    63'h2000000400400003, //  82: i3c0_scl
    63'h0000200300400003, //  81: i2c2_scl
    63'h0001000300200003, //  80: i2c2_sda
    63'h0800000c00000003, //  79: i2c1_scl
    63'h1000000c00000003, //  78: i2c1_sda
    63'h2000000100400003, //  77: i2c0_scl
    63'h4000000200200003, //  76: i2c0_sda
    63'h2000000000000003, //  75: gpio1_gpio[31]
    63'h1000000000000003, //  74: gpio1_gpio[30]
    63'h0800000000000003, //  73: gpio1_gpio[29]
    63'h4000000000000003, //  72: gpio1_gpio[28]
    63'h2000000000000003, //  71: gpio1_gpio[27]
    63'h1000000000000003, //  70: gpio1_gpio[26]
    63'h0800000000000003, //  69: gpio1_gpio[25]
    63'h0400000000000003, //  68: gpio1_gpio[24]
    63'h0200000000000003, //  67: gpio1_gpio[23]
    63'h0100000000000003, //  66: gpio1_gpio[22]
    63'h0080000000000003, //  65: gpio1_gpio[21]
    63'h0040000000000003, //  64: gpio1_gpio[20]
    63'h0020000000000003, //  63: gpio1_gpio[19]
    63'h0010000000000003, //  62: gpio1_gpio[18]
    63'h0008000000000003, //  61: gpio1_gpio[17]
    63'h0004000000000003, //  60: gpio1_gpio[16]
    63'h0002000000000003, //  59: gpio1_gpio[15]
    63'h0001000000000003, //  58: gpio1_gpio[14]
    63'h0000800000000003, //  57: gpio1_gpio[13]
    63'h0000400000000003, //  56: gpio1_gpio[12]
    63'h0000200000000003, //  55: gpio1_gpio[11]
    63'h0000100000000003, //  54: gpio1_gpio[10]
    63'h0000080000000003, //  53: gpio1_gpio[9]
    63'h0000040000000003, //  52: gpio1_gpio[8]
    63'h0000020000000003, //  51: gpio1_gpio[7]
    63'h0000010000000003, //  50: gpio1_gpio[6]
    63'h0000008000000003, //  49: gpio1_gpio[5]
    63'h0000004000000003, //  48: gpio1_gpio[4]
    63'h0000002000000003, //  47: gpio1_gpio[3]
    63'h0000001000000003, //  46: gpio1_gpio[2]
    63'h0000000800000003, //  45: gpio1_gpio[1]
    63'h0000000400000003, //  44: gpio1_gpio[0]
    63'h0000000200000003, //  43: gpio0_gpio[31]
    63'h0000000100000003, //  42: gpio0_gpio[30]
    63'h0000000080000003, //  41: gpio0_gpio[29]
    63'h0000000040000003, //  40: gpio0_gpio[28]
    63'h0000000020000003, //  39: gpio0_gpio[27]
    63'h0000000010000003, //  38: gpio0_gpio[26]
    63'h0000000008000003, //  37: gpio0_gpio[25]
    63'h0000000004000003, //  36: gpio0_gpio[24]
    63'h0000000002000003, //  35: gpio0_gpio[23]
    63'h0000000001000003, //  34: gpio0_gpio[22]
    63'h0000000000800003, //  33: gpio0_gpio[21]
    63'h0000000000400003, //  32: gpio0_gpio[20]
    63'h0000000000200003, //  31: gpio0_gpio[19]
    63'h0000000000100003, //  30: gpio0_gpio[18]
    63'h0000000000080003, //  29: gpio0_gpio[17]
    63'h0000000000040003, //  28: gpio0_gpio[16]
    63'h0000000000020003, //  27: gpio0_gpio[15]
    63'h0000000000010003, //  26: gpio0_gpio[14]
    63'h0000000000008003, //  25: gpio0_gpio[13]
    63'h0000000000004003, //  24: gpio0_gpio[12]
    63'h0000000000002003, //  23: gpio0_gpio[11]
    63'h0000000000001003, //  22: gpio0_gpio[10]
    63'h0000000000000803, //  21: gpio0_gpio[9]
    63'h0000000000000403, //  20: gpio0_gpio[8]
    63'h0000000000000203, //  19: gpio0_gpio[7]
    63'h0000000000000103, //  18: gpio0_gpio[6]
    63'h0000000000000083, //  17: gpio0_gpio[5]
    63'h0000000000000043, //  16: gpio0_gpio[4]
    63'h0000000000000023, //  15: gpio0_gpio[3]
    63'h0000000000000013, //  14: gpio0_gpio[2]
    63'h000000000000000b, //  13: gpio0_gpio[1]
    63'h0000000000000007, //  12: gpio0_gpio[0]
    63'h0000000000000803, //  11: spi_device_sd[3]
    63'h0000000000000403, //  10: spi_device_sd[2]
    63'h0000000000000203, //   9: spi_device_sd[1]
    63'h0000000000000103, //   8: spi_device_sd[0]
    63'h0000000020000003, //   7: spi_host1_sd[3]
    63'h0000000008000003, //   6: spi_host1_sd[2]
    63'h0000000002000003, //   5: spi_host1_sd[1]
    63'h0000000001000003, //   4: spi_host1_sd[0]
    63'h0000000000000023, //   3: spi_host0_sd[3]
    63'h0000000000000013, //   2: spi_host0_sd[2]
    63'h000000000000000b, //   1: spi_host0_sd[1]
    63'h0000000000000007  //   0: spi_host0_sd[0]
  };

  // Legal MIO_OUTSEL values for each MIO pad. LSB corresponds to lowest index. Includes static
  // options.
  parameter logic [NMioPads-1:0][NMioPeriphOut+2:0] MioOutselLegal = {
    119'h080000004088000000000000000007, // 60: IOR13
    119'h020000002144000000000000000007, // 59: IOR12
    119'h000000010222000000000000000007, // 58: IOR11
    119'h200000008411000000000000000007, // 57: IOR10
    119'h000000040000800000000000000007, // 56: IOR9
    119'h000000020000400000000000000007, // 55: IOR8
    119'h100080000000200000000000000007, // 54: IOR7
    119'h040010000000100000000000000007, // 53: IOR6
    119'h000000000000080000000000000007, // 52: IOR5
    119'h400040000000040000000000000007, // 51: IOR4
    119'h000000000000020000000000000007, // 50: IOR3
    119'h000100000000010000000000000007, // 49: IOR2
    119'h000000000000008000000000000007, // 48: IOR1
    119'h000000000000004000000000000007, // 47: IOR0
    119'h000000000800002000000000000007, // 46: IOC12
    119'h000020000000001000000000000007, // 45: IOC11
    119'h000000000000000800000000000007, // 44: IOC10
    119'h000000001000000400000000000007, // 43: IOC9
    119'h000000000000000200000000000007, // 42: IOC8
    119'h000000000000000100000000000007, // 41: IOC7
    119'h000000000000000080000000000007, // 40: IOC6
    119'h000000000000000040000000000007, // 39: IOC5
    119'h008008000000000020000000000007, // 38: IOC4
    119'h010000000000000010000000000007, // 37: IOC3
    119'h002000000000000008000000000007, // 36: IOC2
    119'h001000000000000004000000000007, // 35: IOC1
    119'h004000000000000002000000000007, // 34: IOC0
    119'h000000014600000001000000000007, // 33: IOB12
    119'h00000000a600000000800000000007, // 32: IOB11
    119'h000100011880000000400000000007, // 31: IOB10
    119'h000000009900000000200000000007, // 30: IOB9
    119'h000084000000000000100000000007, // 29: IOB8
    119'h000104000000000000080000000007, // 28: IOB7
    119'h000000000000000000040000000407, // 27: IOB6
    119'h000022000000000000020000000007, // 26: IOB5
    119'h000000000000000000010000000207, // 25: IOB4
    119'h000000800000000000008000000007, // 24: IOB3
    119'h000000000000000000004000000107, // 23: IOB2
    119'h000000000000000000002000000087, // 22: IOB1
    119'h000001000000000000001000000007, // 21: IOB0
    119'h000400003100000000000800000007, // 20: IOA8
    119'h000200004880000000000400000007, // 19: IOA7
    119'h000000000000000000000200000007, // 18: IOA6
    119'h000040200000000000000100000007, // 17: IOA5
    119'h000000400000000000000080000007, // 16: IOA4
    119'h000008400000000000000040000007, // 15: IOA3
    119'h000080200000000000000020000007, // 14: IOA2
    119'h000010000000000000000010000007, // 13: IOA1
    119'h000000000000000000000008000007, // 12: IOA0
    119'h000000000000000000000004000007, // 11: SPI_DEV_CS_L
    119'h000000000000000000000002000007, // 10: SPI_DEV_CLK
    119'h000000000000000000000001004007, //  9: SPI_DEV_D3
    119'h000000000000000000000000802007, //  8: SPI_DEV_D2
    119'h000000000000000000000000401007, //  7: SPI_DEV_D1
    119'h000000000000000000000000200807, //  6: SPI_DEV_D0
    119'h000000100000000000000000100007, //  5: SPI_HOST_CS_L
    119'h000000080000000000000000080007, //  4: SPI_HOST_CLK
    119'h000800000000000000000000040047, //  3: SPI_HOST_D3
    119'h000000000000000000000000020027, //  2: SPI_HOST_D2
    119'h000000000000000000000000010017, //  1: SPI_HOST_D1
    119'h00000000000000000000000000800f  //  0: SPI_HOST_D0
  };

  // Width of the MIO_PERIPH_INSEL and MIO_OUTSEL fields.
  parameter int MioInselWidth  = $clog2(NMioPads + 2);
  parameter int MioOutselWidth = $clog2(NMioPeriphOut + 3);

  // Select values of the constant options used for unused index values.
  parameter int unsigned MioInselConst0 = 0;
  parameter int unsigned MioOutselHighZ = 2;

  // Reset values of the MIO_PERIPH_INSEL CSRs. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][MioInselWidth-1:0] MioPeriphInselResval = {
    6'd0, // 105: sysrst_ctrl_lid_open
    6'd0, // 104: sysrst_ctrl_pwrb_in
    6'd0, // 103: sysrst_ctrl_key2_in
    6'd0, // 102: sysrst_ctrl_key1_in
    6'd0, // 101: sysrst_ctrl_key0_in
    6'd0, // 100: sysrst_ctrl_ac_present
    6'd0, //  99: i3c1_rstdet_sda
    6'd0, //  98: i3c1_rstdet_scl
    6'd0, //  97: i3c0_rstdet_sda
    6'd0, //  96: i3c0_rstdet_scl
    6'd0, //  95: uart3_rx
    6'd0, //  94: uart2_rx
    6'd0, //  93: uart1_rx
    6'd0, //  92: uart0_rx
    6'd0, //  91: spi_device_tpm_csb
    6'd13, //  90: spi_device_csb
    6'd12, //  89: spi_device_sck
    6'd0, //  88: usbdev_sense
    6'd58, //  87: sysrst_ctrl_flash_wp_l
    6'd57, //  86: sysrst_ctrl_ec_rst_l
    6'd0, //  85: i3c1_sda
    6'd0, //  84: i3c1_scl
    6'd0, //  83: i3c0_sda
    6'd0, //  82: i3c0_scl
    6'd0, //  81: i2c2_scl
    6'd0, //  80: i2c2_sda
    6'd0, //  79: i2c1_scl
    6'd0, //  78: i2c1_sda
    6'd0, //  77: i2c0_scl
    6'd0, //  76: i2c0_sda
    6'd0, //  75: gpio1_gpio[31]
    6'd0, //  74: gpio1_gpio[30]
    6'd0, //  73: gpio1_gpio[29]
    6'd0, //  72: gpio1_gpio[28]
    6'd0, //  71: gpio1_gpio[27]
    6'd0, //  70: gpio1_gpio[26]
    6'd0, //  69: gpio1_gpio[25]
    6'd0, //  68: gpio1_gpio[24]
    6'd0, //  67: gpio1_gpio[23]
    6'd0, //  66: gpio1_gpio[22]
    6'd0, //  65: gpio1_gpio[21]
    6'd0, //  64: gpio1_gpio[20]
    6'd0, //  63: gpio1_gpio[19]
    6'd0, //  62: gpio1_gpio[18]
    6'd0, //  61: gpio1_gpio[17]
    6'd0, //  60: gpio1_gpio[16]
    6'd0, //  59: gpio1_gpio[15]
    6'd0, //  58: gpio1_gpio[14]
    6'd0, //  57: gpio1_gpio[13]
    6'd0, //  56: gpio1_gpio[12]
    6'd0, //  55: gpio1_gpio[11]
    6'd0, //  54: gpio1_gpio[10]
    6'd0, //  53: gpio1_gpio[9]
    6'd0, //  52: gpio1_gpio[8]
    6'd0, //  51: gpio1_gpio[7]
    6'd0, //  50: gpio1_gpio[6]
    6'd0, //  49: gpio1_gpio[5]
    6'd0, //  48: gpio1_gpio[4]
    6'd0, //  47: gpio1_gpio[3]
    6'd0, //  46: gpio1_gpio[2]
    6'd0, //  45: gpio1_gpio[1]
    6'd0, //  44: gpio1_gpio[0]
    6'd0, //  43: gpio0_gpio[31]
    6'd0, //  42: gpio0_gpio[30]
    6'd0, //  41: gpio0_gpio[29]
    6'd0, //  40: gpio0_gpio[28]
    6'd0, //  39: gpio0_gpio[27]
    6'd0, //  38: gpio0_gpio[26]
    6'd0, //  37: gpio0_gpio[25]
    6'd0, //  36: gpio0_gpio[24]
    6'd0, //  35: gpio0_gpio[23]
    6'd0, //  34: gpio0_gpio[22]
    6'd0, //  33: gpio0_gpio[21]
    6'd0, //  32: gpio0_gpio[20]
    6'd0, //  31: gpio0_gpio[19]
    6'd0, //  30: gpio0_gpio[18]
    6'd0, //  29: gpio0_gpio[17]
    6'd0, //  28: gpio0_gpio[16]
    6'd0, //  27: gpio0_gpio[15]
    6'd0, //  26: gpio0_gpio[14]
    6'd0, //  25: gpio0_gpio[13]
    6'd0, //  24: gpio0_gpio[12]
    6'd0, //  23: gpio0_gpio[11]
    6'd0, //  22: gpio0_gpio[10]
    6'd0, //  21: gpio0_gpio[9]
    6'd0, //  20: gpio0_gpio[8]
    6'd0, //  19: gpio0_gpio[7]
    6'd0, //  18: gpio0_gpio[6]
    6'd0, //  17: gpio0_gpio[5]
    6'd0, //  16: gpio0_gpio[4]
    6'd0, //  15: gpio0_gpio[3]
    6'd0, //  14: gpio0_gpio[2]
    6'd0, //  13: gpio0_gpio[1]
    6'd0, //  12: gpio0_gpio[0]
    6'd11, //  11: spi_device_sd[3]
    6'd10, //  10: spi_device_sd[2]
    6'd9, //   9: spi_device_sd[1]
    6'd8, //   8: spi_device_sd[0]
    6'd0, //   7: spi_host1_sd[3]
    6'd0, //   6: spi_host1_sd[2]
    6'd0, //   5: spi_host1_sd[1]
    6'd0, //   4: spi_host1_sd[0]
    6'd5, //   3: spi_host0_sd[3]
    6'd4, //   2: spi_host0_sd[2]
    6'd3, //   1: spi_host0_sd[1]
    6'd2  //   0: spi_host0_sd[0]
  };

  // Reset values of the MIO_OUTSEL CSRs. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][MioOutselWidth-1:0] MioOutselResval = {
    7'd2, // 60: IOR13
    7'd2, // 59: IOR12
    7'd2, // 58: IOR11
    7'd2, // 57: IOR10
    7'd90, // 56: IOR9
    7'd89, // 55: IOR8
    7'd2, // 54: IOR7
    7'd2, // 53: IOR6
    7'd2, // 52: IOR5
    7'd2, // 51: IOR4
    7'd2, // 50: IOR3
    7'd2, // 49: IOR2
    7'd2, // 48: IOR1
    7'd2, // 47: IOR0
    7'd2, // 46: IOC12
    7'd2, // 45: IOC11
    7'd2, // 44: IOC10
    7'd2, // 43: IOC9
    7'd2, // 42: IOC8
    7'd2, // 41: IOC7
    7'd2, // 40: IOC6
    7'd2, // 39: IOC5
    7'd2, // 38: IOC4
    7'd2, // 37: IOC3
    7'd2, // 36: IOC2
    7'd2, // 35: IOC1
    7'd2, // 34: IOC0
    7'd2, // 33: IOB12
    7'd2, // 32: IOB11
    7'd2, // 31: IOB10
    7'd2, // 30: IOB9
    7'd2, // 29: IOB8
    7'd2, // 28: IOB7
    7'd2, // 27: IOB6
    7'd2, // 26: IOB5
    7'd2, // 25: IOB4
    7'd2, // 24: IOB3
    7'd2, // 23: IOB2
    7'd2, // 22: IOB1
    7'd2, // 21: IOB0
    7'd2, // 20: IOA8
    7'd2, // 19: IOA7
    7'd2, // 18: IOA6
    7'd2, // 17: IOA5
    7'd2, // 16: IOA4
    7'd2, // 15: IOA3
    7'd2, // 14: IOA2
    7'd2, // 13: IOA1
    7'd2, // 12: IOA0
    7'd2, // 11: SPI_DEV_CS_L
    7'd2, // 10: SPI_DEV_CLK
    7'd14, //  9: SPI_DEV_D3
    7'd13, //  8: SPI_DEV_D2
    7'd12, //  7: SPI_DEV_D1
    7'd11, //  6: SPI_DEV_D0
    7'd92, //  5: SPI_HOST_CS_L
    7'd91, //  4: SPI_HOST_CLK
    7'd6, //  3: SPI_HOST_D3
    7'd5, //  2: SPI_HOST_D2
    7'd4, //  1: SPI_HOST_D1
    7'd3  //  0: SPI_HOST_D0
  };

  // The select CSRs are external and the primary partition only stores the legal values, as an
  // index into the legal values of each select (bit positions set in MioPeriphInselLegal and
  // MioOutselLegal, counted from the LSB). The selects muxed in the secondary partition are
  // forwarded as these indices through p2s_t, packed into one vector each.
  // Index width of each MIO_PERIPH_INSEL select. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][31:0] MioPeriphInselIdxWidth = {
    32'd2, // 105: sysrst_ctrl_lid_open
    32'd2, // 104: sysrst_ctrl_pwrb_in
    32'd2, // 103: sysrst_ctrl_key2_in
    32'd2, // 102: sysrst_ctrl_key1_in
    32'd2, // 101: sysrst_ctrl_key0_in
    32'd2, // 100: sysrst_ctrl_ac_present
    32'd3, //  99: i3c1_rstdet_sda
    32'd3, //  98: i3c1_rstdet_scl
    32'd3, //  97: i3c0_rstdet_sda
    32'd3, //  96: i3c0_rstdet_scl
    32'd2, //  95: uart3_rx
    32'd3, //  94: uart2_rx
    32'd2, //  93: uart1_rx
    32'd2, //  92: uart0_rx
    32'd3, //  91: spi_device_tpm_csb
    32'd2, //  90: spi_device_csb
    32'd2, //  89: spi_device_sck
    32'd3, //  88: usbdev_sense
    32'd2, //  87: sysrst_ctrl_flash_wp_l
    32'd2, //  86: sysrst_ctrl_ec_rst_l
    32'd3, //  85: i3c1_sda
    32'd3, //  84: i3c1_scl
    32'd3, //  83: i3c0_sda
    32'd3, //  82: i3c0_scl
    32'd3, //  81: i2c2_scl
    32'd3, //  80: i2c2_sda
    32'd3, //  79: i2c1_scl
    32'd3, //  78: i2c1_sda
    32'd3, //  77: i2c0_scl
    32'd3, //  76: i2c0_sda
    32'd2, //  75: gpio1_gpio[31]
    32'd2, //  74: gpio1_gpio[30]
    32'd2, //  73: gpio1_gpio[29]
    32'd2, //  72: gpio1_gpio[28]
    32'd2, //  71: gpio1_gpio[27]
    32'd2, //  70: gpio1_gpio[26]
    32'd2, //  69: gpio1_gpio[25]
    32'd2, //  68: gpio1_gpio[24]
    32'd2, //  67: gpio1_gpio[23]
    32'd2, //  66: gpio1_gpio[22]
    32'd2, //  65: gpio1_gpio[21]
    32'd2, //  64: gpio1_gpio[20]
    32'd2, //  63: gpio1_gpio[19]
    32'd2, //  62: gpio1_gpio[18]
    32'd2, //  61: gpio1_gpio[17]
    32'd2, //  60: gpio1_gpio[16]
    32'd2, //  59: gpio1_gpio[15]
    32'd2, //  58: gpio1_gpio[14]
    32'd2, //  57: gpio1_gpio[13]
    32'd2, //  56: gpio1_gpio[12]
    32'd2, //  55: gpio1_gpio[11]
    32'd2, //  54: gpio1_gpio[10]
    32'd2, //  53: gpio1_gpio[9]
    32'd2, //  52: gpio1_gpio[8]
    32'd2, //  51: gpio1_gpio[7]
    32'd2, //  50: gpio1_gpio[6]
    32'd2, //  49: gpio1_gpio[5]
    32'd2, //  48: gpio1_gpio[4]
    32'd2, //  47: gpio1_gpio[3]
    32'd2, //  46: gpio1_gpio[2]
    32'd2, //  45: gpio1_gpio[1]
    32'd2, //  44: gpio1_gpio[0]
    32'd2, //  43: gpio0_gpio[31]
    32'd2, //  42: gpio0_gpio[30]
    32'd2, //  41: gpio0_gpio[29]
    32'd2, //  40: gpio0_gpio[28]
    32'd2, //  39: gpio0_gpio[27]
    32'd2, //  38: gpio0_gpio[26]
    32'd2, //  37: gpio0_gpio[25]
    32'd2, //  36: gpio0_gpio[24]
    32'd2, //  35: gpio0_gpio[23]
    32'd2, //  34: gpio0_gpio[22]
    32'd2, //  33: gpio0_gpio[21]
    32'd2, //  32: gpio0_gpio[20]
    32'd2, //  31: gpio0_gpio[19]
    32'd2, //  30: gpio0_gpio[18]
    32'd2, //  29: gpio0_gpio[17]
    32'd2, //  28: gpio0_gpio[16]
    32'd2, //  27: gpio0_gpio[15]
    32'd2, //  26: gpio0_gpio[14]
    32'd2, //  25: gpio0_gpio[13]
    32'd2, //  24: gpio0_gpio[12]
    32'd2, //  23: gpio0_gpio[11]
    32'd2, //  22: gpio0_gpio[10]
    32'd2, //  21: gpio0_gpio[9]
    32'd2, //  20: gpio0_gpio[8]
    32'd2, //  19: gpio0_gpio[7]
    32'd2, //  18: gpio0_gpio[6]
    32'd2, //  17: gpio0_gpio[5]
    32'd2, //  16: gpio0_gpio[4]
    32'd2, //  15: gpio0_gpio[3]
    32'd2, //  14: gpio0_gpio[2]
    32'd2, //  13: gpio0_gpio[1]
    32'd2, //  12: gpio0_gpio[0]
    32'd2, //  11: spi_device_sd[3]
    32'd2, //  10: spi_device_sd[2]
    32'd2, //   9: spi_device_sd[1]
    32'd2, //   8: spi_device_sd[0]
    32'd2, //   7: spi_host1_sd[3]
    32'd2, //   6: spi_host1_sd[2]
    32'd2, //   5: spi_host1_sd[1]
    32'd2, //   4: spi_host1_sd[0]
    32'd2, //   3: spi_host0_sd[3]
    32'd2, //   2: spi_host0_sd[2]
    32'd2, //   1: spi_host0_sd[1]
    32'd2  //   0: spi_host0_sd[0]
  };

  // Offset of each MIO_PERIPH_INSEL index in p2s_t.mio_periph_insel_idx. Only valid for the
  // peripheral inputs muxed in the secondary partition. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][31:0] MioPeriphInselIdxOffset = {
    32'd207, // 105: sysrst_ctrl_lid_open
    32'd207, // 104: sysrst_ctrl_pwrb_in
    32'd207, // 103: sysrst_ctrl_key2_in
    32'd207, // 102: sysrst_ctrl_key1_in
    32'd207, // 101: sysrst_ctrl_key0_in
    32'd207, // 100: sysrst_ctrl_ac_present
    32'd204, //  99: i3c1_rstdet_sda
    32'd201, //  98: i3c1_rstdet_scl
    32'd201, //  97: i3c0_rstdet_sda
    32'd201, //  96: i3c0_rstdet_scl
    32'd199, //  95: uart3_rx
    32'd196, //  94: uart2_rx
    32'd194, //  93: uart1_rx
    32'd192, //  92: uart0_rx
    32'd189, //  91: spi_device_tpm_csb
    32'd187, //  90: spi_device_csb
    32'd185, //  89: spi_device_sck
    32'd182, //  88: usbdev_sense
    32'd182, //  87: sysrst_ctrl_flash_wp_l
    32'd182, //  86: sysrst_ctrl_ec_rst_l
    32'd179, //  85: i3c1_sda
    32'd176, //  84: i3c1_scl
    32'd173, //  83: i3c0_sda
    32'd170, //  82: i3c0_scl
    32'd167, //  81: i2c2_scl
    32'd164, //  80: i2c2_sda
    32'd161, //  79: i2c1_scl
    32'd158, //  78: i2c1_sda
    32'd155, //  77: i2c0_scl
    32'd152, //  76: i2c0_sda
    32'd150, //  75: gpio1_gpio[31]
    32'd148, //  74: gpio1_gpio[30]
    32'd146, //  73: gpio1_gpio[29]
    32'd144, //  72: gpio1_gpio[28]
    32'd142, //  71: gpio1_gpio[27]
    32'd140, //  70: gpio1_gpio[26]
    32'd138, //  69: gpio1_gpio[25]
    32'd136, //  68: gpio1_gpio[24]
    32'd134, //  67: gpio1_gpio[23]
    32'd132, //  66: gpio1_gpio[22]
    32'd130, //  65: gpio1_gpio[21]
    32'd128, //  64: gpio1_gpio[20]
    32'd126, //  63: gpio1_gpio[19]
    32'd124, //  62: gpio1_gpio[18]
    32'd122, //  61: gpio1_gpio[17]
    32'd120, //  60: gpio1_gpio[16]
    32'd118, //  59: gpio1_gpio[15]
    32'd116, //  58: gpio1_gpio[14]
    32'd114, //  57: gpio1_gpio[13]
    32'd112, //  56: gpio1_gpio[12]
    32'd110, //  55: gpio1_gpio[11]
    32'd108, //  54: gpio1_gpio[10]
    32'd106, //  53: gpio1_gpio[9]
    32'd104, //  52: gpio1_gpio[8]
    32'd102, //  51: gpio1_gpio[7]
    32'd100, //  50: gpio1_gpio[6]
    32'd98, //  49: gpio1_gpio[5]
    32'd96, //  48: gpio1_gpio[4]
    32'd94, //  47: gpio1_gpio[3]
    32'd92, //  46: gpio1_gpio[2]
    32'd90, //  45: gpio1_gpio[1]
    32'd88, //  44: gpio1_gpio[0]
    32'd86, //  43: gpio0_gpio[31]
    32'd84, //  42: gpio0_gpio[30]
    32'd82, //  41: gpio0_gpio[29]
    32'd80, //  40: gpio0_gpio[28]
    32'd78, //  39: gpio0_gpio[27]
    32'd76, //  38: gpio0_gpio[26]
    32'd74, //  37: gpio0_gpio[25]
    32'd72, //  36: gpio0_gpio[24]
    32'd70, //  35: gpio0_gpio[23]
    32'd68, //  34: gpio0_gpio[22]
    32'd66, //  33: gpio0_gpio[21]
    32'd64, //  32: gpio0_gpio[20]
    32'd62, //  31: gpio0_gpio[19]
    32'd60, //  30: gpio0_gpio[18]
    32'd58, //  29: gpio0_gpio[17]
    32'd56, //  28: gpio0_gpio[16]
    32'd54, //  27: gpio0_gpio[15]
    32'd52, //  26: gpio0_gpio[14]
    32'd50, //  25: gpio0_gpio[13]
    32'd48, //  24: gpio0_gpio[12]
    32'd46, //  23: gpio0_gpio[11]
    32'd44, //  22: gpio0_gpio[10]
    32'd42, //  21: gpio0_gpio[9]
    32'd40, //  20: gpio0_gpio[8]
    32'd38, //  19: gpio0_gpio[7]
    32'd36, //  18: gpio0_gpio[6]
    32'd34, //  17: gpio0_gpio[5]
    32'd32, //  16: gpio0_gpio[4]
    32'd30, //  15: gpio0_gpio[3]
    32'd28, //  14: gpio0_gpio[2]
    32'd26, //  13: gpio0_gpio[1]
    32'd24, //  12: gpio0_gpio[0]
    32'd22, //  11: spi_device_sd[3]
    32'd20, //  10: spi_device_sd[2]
    32'd18, //   9: spi_device_sd[1]
    32'd16, //   8: spi_device_sd[0]
    32'd14, //   7: spi_host1_sd[3]
    32'd12, //   6: spi_host1_sd[2]
    32'd10, //   5: spi_host1_sd[1]
    32'd8, //   4: spi_host1_sd[0]
    32'd6, //   3: spi_host0_sd[3]
    32'd4, //   2: spi_host0_sd[2]
    32'd2, //   1: spi_host0_sd[1]
    32'd0  //   0: spi_host0_sd[0]
  };

  // Index width of each MIO_OUTSEL select. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][31:0] MioOutselIdxWidth = {
    32'd3, // 60: IOR13
    32'd3, // 59: IOR12
    32'd3, // 58: IOR11
    32'd3, // 57: IOR10
    32'd3, // 56: IOR9
    32'd3, // 55: IOR8
    32'd3, // 54: IOR7
    32'd3, // 53: IOR6
    32'd2, // 52: IOR5
    32'd3, // 51: IOR4
    32'd2, // 50: IOR3
    32'd3, // 49: IOR2
    32'd2, // 48: IOR1
    32'd2, // 47: IOR0
    32'd3, // 46: IOC12
    32'd3, // 45: IOC11
    32'd2, // 44: IOC10
    32'd3, // 43: IOC9
    32'd2, // 42: IOC8
    32'd2, // 41: IOC7
    32'd2, // 40: IOC6
    32'd2, // 39: IOC5
    32'd3, // 38: IOC4
    32'd3, // 37: IOC3
    32'd3, // 36: IOC2
    32'd3, // 35: IOC1
    32'd3, // 34: IOC0
    32'd3, // 33: IOB12
    32'd3, // 32: IOB11
    32'd4, // 31: IOB10
    32'd3, // 30: IOB9
    32'd3, // 29: IOB8
    32'd3, // 28: IOB7
    32'd3, // 27: IOB6
    32'd3, // 26: IOB5
    32'd3, // 25: IOB4
    32'd3, // 24: IOB3
    32'd3, // 23: IOB2
    32'd3, // 22: IOB1
    32'd3, // 21: IOB0
    32'd3, // 20: IOA8
    32'd3, // 19: IOA7
    32'd2, // 18: IOA6
    32'd3, // 17: IOA5
    32'd3, // 16: IOA4
    32'd3, // 15: IOA3
    32'd3, // 14: IOA2
    32'd3, // 13: IOA1
    32'd2, // 12: IOA0
    32'd2, // 11: SPI_DEV_CS_L
    32'd2, // 10: SPI_DEV_CLK
    32'd3, //  9: SPI_DEV_D3
    32'd3, //  8: SPI_DEV_D2
    32'd3, //  7: SPI_DEV_D1
    32'd3, //  6: SPI_DEV_D0
    32'd3, //  5: SPI_HOST_CS_L
    32'd3, //  4: SPI_HOST_CLK
    32'd3, //  3: SPI_HOST_D3
    32'd3, //  2: SPI_HOST_D2
    32'd3, //  1: SPI_HOST_D1
    32'd3  //  0: SPI_HOST_D0
  };

  // Offset of each MIO_OUTSEL index in p2s_t.mio_outsel_idx. Only valid for the pads muxed in
  // the secondary partition. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][31:0] MioOutselIdxOffset = {
    32'd123, // 60: IOR13
    32'd123, // 59: IOR12
    32'd120, // 58: IOR11
    32'd120, // 57: IOR10
    32'd120, // 56: IOR9
    32'd120, // 55: IOR8
    32'd120, // 54: IOR7
    32'd120, // 53: IOR6
    32'd118, // 52: IOR5
    32'd118, // 51: IOR4
    32'd116, // 50: IOR3
    32'd113, // 49: IOR2
    32'd111, // 48: IOR1
    32'd109, // 47: IOR0
    32'd106, // 46: IOC12
    32'd103, // 45: IOC11
    32'd101, // 44: IOC10
    32'd98, // 43: IOC9
    32'd96, // 42: IOC8
    32'd94, // 41: IOC7
    32'd92, // 40: IOC6
    32'd90, // 39: IOC5
    32'd90, // 38: IOC4
    32'd90, // 37: IOC3
    32'd90, // 36: IOC2
    32'd90, // 35: IOC1
    32'd90, // 34: IOC0
    32'd87, // 33: IOB12
    32'd84, // 32: IOB11
    32'd80, // 31: IOB10
    32'd77, // 30: IOB9
    32'd74, // 29: IOB8
    32'd71, // 28: IOB7
    32'd68, // 27: IOB6
    32'd65, // 26: IOB5
    32'd62, // 25: IOB4
    32'd59, // 24: IOB3
    32'd56, // 23: IOB2
    32'd53, // 22: IOB1
    32'd50, // 21: IOB0
    32'd50, // 20: IOA8
    32'd50, // 19: IOA7
    32'd48, // 18: IOA6
    32'd45, // 17: IOA5
    32'd42, // 16: IOA4
    32'd39, // 15: IOA3
    32'd36, // 14: IOA2
    32'd33, // 13: IOA1
    32'd31, // 12: IOA0
    32'd29, // 11: SPI_DEV_CS_L
    32'd27, // 10: SPI_DEV_CLK
    32'd24, //  9: SPI_DEV_D3
    32'd21, //  8: SPI_DEV_D2
    32'd18, //  7: SPI_DEV_D1
    32'd15, //  6: SPI_DEV_D0
    32'd12, //  5: SPI_HOST_CS_L
    32'd9, //  4: SPI_HOST_CLK
    32'd9, //  3: SPI_HOST_D3
    32'd6, //  2: SPI_HOST_D2
    32'd3, //  1: SPI_HOST_D1
    32'd0  //  0: SPI_HOST_D0
  };

  // Widths of the index vectors in p2s_t, at least 1.
  parameter int P2sInselIdxWidth  = 207;
  parameter int P2sOutselIdxWidth = 123;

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
    MuxPartPrimary, // 105: sysrst_ctrl_lid_open
    MuxPartPrimary, // 104: sysrst_ctrl_pwrb_in
    MuxPartPrimary, // 103: sysrst_ctrl_key2_in
    MuxPartPrimary, // 102: sysrst_ctrl_key1_in
    MuxPartPrimary, // 101: sysrst_ctrl_key0_in
    MuxPartPrimary, // 100: sysrst_ctrl_ac_present
    MuxPartSecondary, //  99: i3c1_rstdet_sda
    MuxPartSecondary, //  98: i3c1_rstdet_scl
    MuxPartPrimary, //  97: i3c0_rstdet_sda
    MuxPartPrimary, //  96: i3c0_rstdet_scl
    MuxPartSecondary, //  95: uart3_rx
    MuxPartSecondary, //  94: uart2_rx
    MuxPartSecondary, //  93: uart1_rx
    MuxPartSecondary, //  92: uart0_rx
    MuxPartSecondary, //  91: spi_device_tpm_csb
    MuxPartSecondary, //  90: spi_device_csb
    MuxPartSecondary, //  89: spi_device_sck
    MuxPartBoth, //  88: usbdev_sense
    MuxPartPrimary, //  87: sysrst_ctrl_flash_wp_l
    MuxPartPrimary, //  86: sysrst_ctrl_ec_rst_l
    MuxPartSecondary, //  85: i3c1_sda
    MuxPartSecondary, //  84: i3c1_scl
    MuxPartSecondary, //  83: i3c0_sda
    MuxPartSecondary, //  82: i3c0_scl
    MuxPartSecondary, //  81: i2c2_scl
    MuxPartSecondary, //  80: i2c2_sda
    MuxPartSecondary, //  79: i2c1_scl
    MuxPartSecondary, //  78: i2c1_sda
    MuxPartSecondary, //  77: i2c0_scl
    MuxPartSecondary, //  76: i2c0_sda
    MuxPartSecondary, //  75: gpio1_gpio[31]
    MuxPartSecondary, //  74: gpio1_gpio[30]
    MuxPartSecondary, //  73: gpio1_gpio[29]
    MuxPartSecondary, //  72: gpio1_gpio[28]
    MuxPartSecondary, //  71: gpio1_gpio[27]
    MuxPartSecondary, //  70: gpio1_gpio[26]
    MuxPartSecondary, //  69: gpio1_gpio[25]
    MuxPartSecondary, //  68: gpio1_gpio[24]
    MuxPartSecondary, //  67: gpio1_gpio[23]
    MuxPartSecondary, //  66: gpio1_gpio[22]
    MuxPartSecondary, //  65: gpio1_gpio[21]
    MuxPartSecondary, //  64: gpio1_gpio[20]
    MuxPartSecondary, //  63: gpio1_gpio[19]
    MuxPartSecondary, //  62: gpio1_gpio[18]
    MuxPartSecondary, //  61: gpio1_gpio[17]
    MuxPartSecondary, //  60: gpio1_gpio[16]
    MuxPartSecondary, //  59: gpio1_gpio[15]
    MuxPartSecondary, //  58: gpio1_gpio[14]
    MuxPartSecondary, //  57: gpio1_gpio[13]
    MuxPartSecondary, //  56: gpio1_gpio[12]
    MuxPartSecondary, //  55: gpio1_gpio[11]
    MuxPartSecondary, //  54: gpio1_gpio[10]
    MuxPartSecondary, //  53: gpio1_gpio[9]
    MuxPartSecondary, //  52: gpio1_gpio[8]
    MuxPartSecondary, //  51: gpio1_gpio[7]
    MuxPartSecondary, //  50: gpio1_gpio[6]
    MuxPartSecondary, //  49: gpio1_gpio[5]
    MuxPartSecondary, //  48: gpio1_gpio[4]
    MuxPartSecondary, //  47: gpio1_gpio[3]
    MuxPartSecondary, //  46: gpio1_gpio[2]
    MuxPartSecondary, //  45: gpio1_gpio[1]
    MuxPartSecondary, //  44: gpio1_gpio[0]
    MuxPartSecondary, //  43: gpio0_gpio[31]
    MuxPartSecondary, //  42: gpio0_gpio[30]
    MuxPartSecondary, //  41: gpio0_gpio[29]
    MuxPartSecondary, //  40: gpio0_gpio[28]
    MuxPartSecondary, //  39: gpio0_gpio[27]
    MuxPartSecondary, //  38: gpio0_gpio[26]
    MuxPartSecondary, //  37: gpio0_gpio[25]
    MuxPartSecondary, //  36: gpio0_gpio[24]
    MuxPartSecondary, //  35: gpio0_gpio[23]
    MuxPartSecondary, //  34: gpio0_gpio[22]
    MuxPartSecondary, //  33: gpio0_gpio[21]
    MuxPartSecondary, //  32: gpio0_gpio[20]
    MuxPartSecondary, //  31: gpio0_gpio[19]
    MuxPartSecondary, //  30: gpio0_gpio[18]
    MuxPartSecondary, //  29: gpio0_gpio[17]
    MuxPartSecondary, //  28: gpio0_gpio[16]
    MuxPartSecondary, //  27: gpio0_gpio[15]
    MuxPartSecondary, //  26: gpio0_gpio[14]
    MuxPartSecondary, //  25: gpio0_gpio[13]
    MuxPartSecondary, //  24: gpio0_gpio[12]
    MuxPartSecondary, //  23: gpio0_gpio[11]
    MuxPartSecondary, //  22: gpio0_gpio[10]
    MuxPartSecondary, //  21: gpio0_gpio[9]
    MuxPartSecondary, //  20: gpio0_gpio[8]
    MuxPartSecondary, //  19: gpio0_gpio[7]
    MuxPartSecondary, //  18: gpio0_gpio[6]
    MuxPartSecondary, //  17: gpio0_gpio[5]
    MuxPartSecondary, //  16: gpio0_gpio[4]
    MuxPartSecondary, //  15: gpio0_gpio[3]
    MuxPartSecondary, //  14: gpio0_gpio[2]
    MuxPartSecondary, //  13: gpio0_gpio[1]
    MuxPartSecondary, //  12: gpio0_gpio[0]
    MuxPartSecondary, //  11: spi_device_sd[3]
    MuxPartSecondary, //  10: spi_device_sd[2]
    MuxPartSecondary, //   9: spi_device_sd[1]
    MuxPartSecondary, //   8: spi_device_sd[0]
    MuxPartSecondary, //   7: spi_host1_sd[3]
    MuxPartSecondary, //   6: spi_host1_sd[2]
    MuxPartSecondary, //   5: spi_host1_sd[1]
    MuxPartSecondary, //   4: spi_host1_sd[0]
    MuxPartSecondary, //   3: spi_host0_sd[3]
    MuxPartSecondary, //   2: spi_host0_sd[2]
    MuxPartSecondary, //   1: spi_host0_sd[1]
    MuxPartSecondary  //   0: spi_host0_sd[0]
  };

  // Whether the source of each MIO_OUTSEL value is in the primary partition. LSB corresponds to
  // lowest index. Includes the static options, which exist in both partitions.
  parameter logic [AlignedMioOutMuxSize-1:0] MioPeriphOutFromPrimary = AlignedMioOutMuxSize'({
    1'b1, // 118: sysrst_ctrl_z3_wakeup
    1'b1, // 117: sysrst_ctrl_pwrb_out
    1'b1, // 116: sysrst_ctrl_key2_out
    1'b1, // 115: sysrst_ctrl_key1_out
    1'b1, // 114: sysrst_ctrl_key0_out
    1'b1, // 113: sysrst_ctrl_bat_disable
    1'b1, // 112: sensor_ctrl_ast_debug_out[7]
    1'b1, // 111: sensor_ctrl_ast_debug_out[6]
    1'b1, // 110: sensor_ctrl_ast_debug_out[5]
    1'b1, // 109: sensor_ctrl_ast_debug_out[4]
    1'b1, // 108: sensor_ctrl_ast_debug_out[3]
    1'b1, // 107: sensor_ctrl_ast_debug_out[2]
    1'b1, // 106: sensor_ctrl_ast_debug_out[1]
    1'b1, // 105: sensor_ctrl_ast_debug_out[0]
    1'b0, // 104: i3c1_ctrl_sda_pu
    1'b0, // 103: i3c0_ctrl_sda_pu
    1'b0, // 102: uart3_tx
    1'b0, // 101: uart2_tx
    1'b0, // 100: uart1_tx
    1'b0, //  99: uart0_tx
    1'b0, //  98: spi_host1_csb[2]
    1'b0, //  97: spi_host1_csb[1]
    1'b0, //  96: spi_host1_csb[0]
    1'b0, //  95: spi_host1_sck
    1'b0, //  94: spi_host0_csb[2]
    1'b0, //  93: spi_host0_csb[1]
    1'b0, //  92: spi_host0_csb[0]
    1'b0, //  91: spi_host0_sck
    1'b1, //  90: sysrst_ctrl_flash_wp_l
    1'b1, //  89: sysrst_ctrl_ec_rst_l
    1'b0, //  88: i3c1_sda
    1'b0, //  87: i3c1_scl
    1'b0, //  86: i3c0_sda
    1'b0, //  85: i3c0_scl
    1'b0, //  84: i2c2_scl
    1'b0, //  83: i2c2_sda
    1'b0, //  82: i2c1_scl
    1'b0, //  81: i2c1_sda
    1'b0, //  80: i2c0_scl
    1'b0, //  79: i2c0_sda
    1'b0, //  78: gpio1_gpio[31]
    1'b0, //  77: gpio1_gpio[30]
    1'b0, //  76: gpio1_gpio[29]
    1'b0, //  75: gpio1_gpio[28]
    1'b0, //  74: gpio1_gpio[27]
    1'b0, //  73: gpio1_gpio[26]
    1'b0, //  72: gpio1_gpio[25]
    1'b0, //  71: gpio1_gpio[24]
    1'b0, //  70: gpio1_gpio[23]
    1'b0, //  69: gpio1_gpio[22]
    1'b0, //  68: gpio1_gpio[21]
    1'b0, //  67: gpio1_gpio[20]
    1'b0, //  66: gpio1_gpio[19]
    1'b0, //  65: gpio1_gpio[18]
    1'b0, //  64: gpio1_gpio[17]
    1'b0, //  63: gpio1_gpio[16]
    1'b0, //  62: gpio1_gpio[15]
    1'b0, //  61: gpio1_gpio[14]
    1'b0, //  60: gpio1_gpio[13]
    1'b0, //  59: gpio1_gpio[12]
    1'b0, //  58: gpio1_gpio[11]
    1'b0, //  57: gpio1_gpio[10]
    1'b0, //  56: gpio1_gpio[9]
    1'b0, //  55: gpio1_gpio[8]
    1'b0, //  54: gpio1_gpio[7]
    1'b0, //  53: gpio1_gpio[6]
    1'b0, //  52: gpio1_gpio[5]
    1'b0, //  51: gpio1_gpio[4]
    1'b0, //  50: gpio1_gpio[3]
    1'b0, //  49: gpio1_gpio[2]
    1'b0, //  48: gpio1_gpio[1]
    1'b0, //  47: gpio1_gpio[0]
    1'b0, //  46: gpio0_gpio[31]
    1'b0, //  45: gpio0_gpio[30]
    1'b0, //  44: gpio0_gpio[29]
    1'b0, //  43: gpio0_gpio[28]
    1'b0, //  42: gpio0_gpio[27]
    1'b0, //  41: gpio0_gpio[26]
    1'b0, //  40: gpio0_gpio[25]
    1'b0, //  39: gpio0_gpio[24]
    1'b0, //  38: gpio0_gpio[23]
    1'b0, //  37: gpio0_gpio[22]
    1'b0, //  36: gpio0_gpio[21]
    1'b0, //  35: gpio0_gpio[20]
    1'b0, //  34: gpio0_gpio[19]
    1'b0, //  33: gpio0_gpio[18]
    1'b0, //  32: gpio0_gpio[17]
    1'b0, //  31: gpio0_gpio[16]
    1'b0, //  30: gpio0_gpio[15]
    1'b0, //  29: gpio0_gpio[14]
    1'b0, //  28: gpio0_gpio[13]
    1'b0, //  27: gpio0_gpio[12]
    1'b0, //  26: gpio0_gpio[11]
    1'b0, //  25: gpio0_gpio[10]
    1'b0, //  24: gpio0_gpio[9]
    1'b0, //  23: gpio0_gpio[8]
    1'b0, //  22: gpio0_gpio[7]
    1'b0, //  21: gpio0_gpio[6]
    1'b0, //  20: gpio0_gpio[5]
    1'b0, //  19: gpio0_gpio[4]
    1'b0, //  18: gpio0_gpio[3]
    1'b0, //  17: gpio0_gpio[2]
    1'b0, //  16: gpio0_gpio[1]
    1'b0, //  15: gpio0_gpio[0]
    1'b0, //  14: spi_device_sd[3]
    1'b0, //  13: spi_device_sd[2]
    1'b0, //  12: spi_device_sd[1]
    1'b0, //  11: spi_device_sd[0]
    1'b0, //  10: spi_host1_sd[3]
    1'b0, //   9: spi_host1_sd[2]
    1'b0, //   8: spi_host1_sd[1]
    1'b0, //   7: spi_host1_sd[0]
    1'b0, //   6: spi_host0_sd[3]
    1'b0, //   5: spi_host0_sd[2]
    1'b0, //   4: spi_host0_sd[1]
    1'b0, //   3: spi_host0_sd[0]
    3'b111  // 2..0: static options
  });

  // Defines for each MIO pad in which partition the OUTSEL muxing resides. LSB corresponds to
  // lowest index.
  parameter logic [NMioPads-1:0] MioPadMuxedInPrimary = {
    1'b1, // 60: IOR13
    1'b1, // 59: IOR12
    1'b0, // 58: IOR11
    1'b1, // 57: IOR10
    1'b1, // 56: IOR9
    1'b1, // 55: IOR8
    1'b1, // 54: IOR7
    1'b1, // 53: IOR6
    1'b0, // 52: IOR5
    1'b1, // 51: IOR4
    1'b0, // 50: IOR3
    1'b0, // 49: IOR2
    1'b0, // 48: IOR1
    1'b0, // 47: IOR0
    1'b0, // 46: IOC12
    1'b0, // 45: IOC11
    1'b0, // 44: IOC10
    1'b0, // 43: IOC9
    1'b0, // 42: IOC8
    1'b0, // 41: IOC7
    1'b0, // 40: IOC6
    1'b0, // 39: IOC5
    1'b1, // 38: IOC4
    1'b1, // 37: IOC3
    1'b1, // 36: IOC2
    1'b1, // 35: IOC1
    1'b1, // 34: IOC0
    1'b0, // 33: IOB12
    1'b0, // 32: IOB11
    1'b0, // 31: IOB10
    1'b0, // 30: IOB9
    1'b0, // 29: IOB8
    1'b0, // 28: IOB7
    1'b0, // 27: IOB6
    1'b0, // 26: IOB5
    1'b0, // 25: IOB4
    1'b0, // 24: IOB3
    1'b0, // 23: IOB2
    1'b0, // 22: IOB1
    1'b0, // 21: IOB0
    1'b1, // 20: IOA8
    1'b1, // 19: IOA7
    1'b0, // 18: IOA6
    1'b0, // 17: IOA5
    1'b0, // 16: IOA4
    1'b0, // 15: IOA3
    1'b0, // 14: IOA2
    1'b0, // 13: IOA1
    1'b0, // 12: IOA0
    1'b0, // 11: SPI_DEV_CS_L
    1'b0, // 10: SPI_DEV_CLK
    1'b0, //  9: SPI_DEV_D3
    1'b0, //  8: SPI_DEV_D2
    1'b0, //  7: SPI_DEV_D1
    1'b0, //  6: SPI_DEV_D0
    1'b0, //  5: SPI_HOST_CS_L
    1'b0, //  4: SPI_HOST_CLK
    1'b1, //  3: SPI_HOST_D3
    1'b0, //  2: SPI_HOST_D2
    1'b0, //  1: SPI_HOST_D1
    1'b0  //  0: SPI_HOST_D0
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
    1'b0, // 1: usbdev_usb_dn
    1'b0  // 0: usbdev_usb_dp
  };

  // Reset values of the MIO_PAD_ATTR CSRs defined by the top. LSB corresponds to lowest index.
  parameter pad_attr_t [NMioPads-1:0] MioPadAttrResval = {
    pad_attr_t'{default: '0}, // 60: IOR13
    pad_attr_t'{default: '0}, // 59: IOR12
    pad_attr_t'{default: '0}, // 58: IOR11
    pad_attr_t'{default: '0}, // 57: IOR10
    pad_attr_t'{virt_od_en: 1'h1, default: '0}, // 56: IOR9
    pad_attr_t'{virt_od_en: 1'h1, default: '0}, // 55: IOR8
    pad_attr_t'{default: '0}, // 54: IOR7
    pad_attr_t'{default: '0}, // 53: IOR6
    pad_attr_t'{default: '0}, // 52: IOR5
    pad_attr_t'{default: '0}, // 51: IOR4
    pad_attr_t'{default: '0}, // 50: IOR3
    pad_attr_t'{default: '0}, // 49: IOR2
    pad_attr_t'{default: '0}, // 48: IOR1
    pad_attr_t'{default: '0}, // 47: IOR0
    pad_attr_t'{default: '0}, // 46: IOC12
    pad_attr_t'{default: '0}, // 45: IOC11
    pad_attr_t'{default: '0}, // 44: IOC10
    pad_attr_t'{default: '0}, // 43: IOC9
    pad_attr_t'{pull_en: 1'h1, pull_select: 1'h0, default: '0}, // 42: IOC8
    pad_attr_t'{default: '0}, // 41: IOC7
    pad_attr_t'{default: '0}, // 40: IOC6
    pad_attr_t'{default: '0}, // 39: IOC5
    pad_attr_t'{default: '0}, // 38: IOC4
    pad_attr_t'{default: '0}, // 37: IOC3
    pad_attr_t'{default: '0}, // 36: IOC2
    pad_attr_t'{default: '0}, // 35: IOC1
    pad_attr_t'{default: '0}, // 34: IOC0
    pad_attr_t'{default: '0}, // 33: IOB12
    pad_attr_t'{default: '0}, // 32: IOB11
    pad_attr_t'{default: '0}, // 31: IOB10
    pad_attr_t'{default: '0}, // 30: IOB9
    pad_attr_t'{default: '0}, // 29: IOB8
    pad_attr_t'{default: '0}, // 28: IOB7
    pad_attr_t'{default: '0}, // 27: IOB6
    pad_attr_t'{default: '0}, // 26: IOB5
    pad_attr_t'{default: '0}, // 25: IOB4
    pad_attr_t'{default: '0}, // 24: IOB3
    pad_attr_t'{default: '0}, // 23: IOB2
    pad_attr_t'{default: '0}, // 22: IOB1
    pad_attr_t'{default: '0}, // 21: IOB0
    pad_attr_t'{default: '0}, // 20: IOA8
    pad_attr_t'{default: '0}, // 19: IOA7
    pad_attr_t'{default: '0}, // 18: IOA6
    pad_attr_t'{default: '0}, // 17: IOA5
    pad_attr_t'{default: '0}, // 16: IOA4
    pad_attr_t'{default: '0}, // 15: IOA3
    pad_attr_t'{default: '0}, // 14: IOA2
    pad_attr_t'{default: '0}, // 13: IOA1
    pad_attr_t'{default: '0}, // 12: IOA0
    pad_attr_t'{default: '0}, // 11: SPI_DEV_CS_L
    pad_attr_t'{default: '0}, // 10: SPI_DEV_CLK
    pad_attr_t'{default: '0}, //  9: SPI_DEV_D3
    pad_attr_t'{default: '0}, //  8: SPI_DEV_D2
    pad_attr_t'{default: '0}, //  7: SPI_DEV_D1
    pad_attr_t'{default: '0}, //  6: SPI_DEV_D0
    pad_attr_t'{default: '0}, //  5: SPI_HOST_CS_L
    pad_attr_t'{default: '0}, //  4: SPI_HOST_CLK
    pad_attr_t'{default: '0}, //  3: SPI_HOST_D3
    pad_attr_t'{default: '0}, //  2: SPI_HOST_D2
    pad_attr_t'{default: '0}, //  1: SPI_HOST_D1
    pad_attr_t'{default: '0}  //  0: SPI_HOST_D0
  };

  // Reset values of the DIO_PAD_ATTR CSRs defined by the top. LSB corresponds to lowest index.
  parameter pad_attr_t [NDioPads-1:0] DioPadAttrResval = {
    pad_attr_t'{default: '0}, // 1: usbdev_usb_dn
    pad_attr_t'{default: '0}  // 0: usbdev_usb_dp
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
