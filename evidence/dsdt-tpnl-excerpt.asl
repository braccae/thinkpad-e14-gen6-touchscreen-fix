// Excerpt from Lenovo ThinkPad E14 Gen 6 (21M4S45100) BIOS R2KET39W (1.28)
// Decompiled DSDT (03/18/2026) — Scope (\_SB.I2CA), Device (TPNL)
// Notice 0x2A94:0xA846 is absent from both _INI and _STA, leaving:
//   _HID = "XXXX0000", HID2 = 0x00, BADR = 0x0000, while _STA returns 0x0F.

    Scope (_SB.I2CA)
    {
        Device (TPNL)
        {
            Name (_HID, "XXXX0000")  // _HID: Hardware ID
            Name (_CID, "PNP0C50" /* HID Protocol Device (I2C bus) */)  // _CID: Compatible ID
            Name (_S0W, 0x03)  // _S0W: S0 Device Wake State
            Name (HID2, 0x00)
            Name (EATX, 0x00)
            Name (EBTX, 0x00)
            Name (SBFB, ResourceTemplate ()
            {
                I2cSerialBusV2 (0x0000, ControllerInitiated, 0x00061A80,
                    AddressingMode7Bit, "\\_SB.I2CA",
                    0x00, ResourceConsumer, _Y11, Exclusive,
                    )
            })
            Name (SBFG, ResourceTemplate ()
            {
                GpioInt (Level, ActiveLow, ExclusiveAndWake, PullNone, 0x0000,
                    "\\_SB.GPIO", 0x00, ResourceConsumer, ,
                    )
                    {   // Pin list
                        0x0020
                    }
            })
            CreateWordField (SBFB, \_SB.I2CA.TPNL._Y11._ADR, BADR)  // _ADR: Address
            CreateDWordField (SBFB, \_SB.I2CA.TPNL._Y11._SPE, SPED)  // _SPE: Speed
            Method (_INI, 0, NotSerialized)  // _INI: Initialize
            {
                If (((PNVD == 0x2A94) && (PNPD == 0xA829)))
                {
                    _HID = "GTCH7503"
                    HID2 = 0x01
                    BADR = 0x10
                    SPED = 0x00061A80
                    EATX = 0x01
                    Return (Zero)
                }

                If (((PNVD == 0x04F3) && (PNPD == 0x2EDE)))
                {
                    _HID = "ELAN901C"
                    HID2 = 0x01
                    BADR = 0x10
                    SPED = 0x00061A80
                    EATX = 0x01
                    Return (Zero)
                }

                If (((PNVD == 0x04F3) && (PNPD == 0x2EA4)))
                {
                    _HID = "ELAN901C"
                    HID2 = 0x01
                    BADR = 0x10
                    SPED = 0x00061A80
                    EATX = 0x01
                    Return (Zero)
                }

                If (((PNVD == 0x29BD) && (PNPD == 0x9902)))
                {
                    _HID = "LXST2021"
                    HID2 = 0x01
                    BADR = 0x09
                    SPED = 0x00061A80
                    EATX = 0x01
                    Return (Zero)
                }
            }

            Method (_STA, 0, NotSerialized)  // _STA: Status
            {
                If (((PNVD == 0x2A94) && (PNPD == 0xA829)))
                {
                    EBTX = 0x01
                }

                If (((PNVD == 0x04F3) && (PNPD == 0x2EDE)))
                {
                    EBTX = 0x02
                }

                If (((PNVD == 0x04F3) && (PNPD == 0x2EA4)))
                {
                    EBTX = 0x03
                }

                If (((PNVD == 0x29BD) && (PNPD == 0x9902)))
                {
                    EBTX = 0x04
                }

                If (((PNVD == 0x00) || (PNPD == 0x00)))
                {
                    Return (0x00)
                }

                Return (0x0F)
            }
        }
    }
