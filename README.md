# ThinkPad E14 Gen 6 (AMD) G2Touch Touchscreen Fix (`2A94:A846`)

Workaround and root-cause documentation for the **G2Touch (`0x2A94:0xA846`)** On-Cell I2C touchscreen on the **Lenovo ThinkPad E14 Gen 6 AMD (`21M4S45100`)** running BIOS **`R2KET39W (1.28)`** (`03/18/2026`).

Includes:
- **`SSDT-TOUCH.dsl`** — a guarded, `iasl`-clean ACPI SSDT override that enables the touchscreen and disables the spurious `s2idle` GPIO wake interrupt.
- **`evidence/dsdt-tpnl-excerpt.asl`** — the exact DSDT excerpt showing the missing allowlist entry.
- **`scripts/build.sh`** — compiles `SSDT-TOUCH.dsl` with `iasl` and validates the ACPI header length and checksum.
- **`dracut/50-acpi-touchscreen.conf`** — dracut drop-in to pack the compiled AML into the early uncompressed initramfs cpio.
- **`patches/0001-gpiolib-acpi-ignore-wake-thinkpad-e14-gen6.snippet`** — reference draft for an upstream `gpiolib-acpi-quirks.c` `ignore_wake` quirk (untested against mainline).

---

## Root Cause

### 1. Missing VID:PID in DSDT `\_SB.I2CA.TPNL._INI`
The system panel (EDID: **BOE `NV140WUM-T02`**, `LEN` model `16445`) is physically connected and powered on `AMDI0010:00` (`i2c-0` / `\_SB.I2CA`) at 7-bit address **`0x10`**. Reading register `0x0001` (`i2ctransfer -y 0 w2@0x10 0x01 0x00 r30`) returns a valid HID-over-I2C v1.00 descriptor:

```text
raw: 1e 00 00 01 a3 01 21 00 24 00 3f 00 e7 00 3f 00 22 00 23 00 94 2a 46 a8 32 40 00 00 00 00
wHIDDescLength      : 0x001e (30)
bcdVersion          : 0x0100 (HID-over-I2C v1.00)
wReportDescLength   : 0x01a3 (419)
wReportDescRegister : 0x0021 (33)
wInputRegister      : 0x0024 (36)
wMaxInputLength     : 0x003f (63)
wOutputRegister     : 0x00e7 (231)
wMaxOutputLength    : 0x003f (63)
wCommandRegister    : 0x0022 (34)
wDataRegister       : 0x0023 (35)
wVendorID           : 0x2a94 (G2Touch)
wProductID          : 0xa846
wVersionID          : 0x4032
```

However, BIOS `R2KET39W (1.28)`'s `\_SB.I2CA.TPNL._INI` (see [`evidence/dsdt-tpnl-excerpt.asl`](evidence/dsdt-tpnl-excerpt.asl)) only checks 4 hardcoded `(PNVD, PNPD)` pairs:

| `PNVD:PNPD` | `_HID` | `HID2` | `BADR` | `SPED` |
|---|---|---|---|---|
| `0x2A94:0xA829` | `GTCH7503` | `0x01` | `0x10` | `400 kHz` (`0x61A80`) |
| `0x04F3:0x2EDE` | `ELAN901C` | `0x01` | `0x10` | `400 kHz` |
| `0x04F3:0x2EA4` | `ELAN901C` | `0x01` | `0x10` | `400 kHz` |
| `0x29BD:0x9902` | `LXST2021` | `0x01` | `0x09` | `400 kHz` |

Because `0x2A94:0xA846` misses all four `If` blocks while `TPNL._STA` only checks `(PNVD == 0) || (PNPD == 0)`:
- `_STA` returns `0x0F` (enabled/present),
- `_HID` remains `"XXXX0000"`,
- `HID2` (`_DSM` function 1, HID descriptor register) remains `0x00`,
- **`BADR` (`_CRS` `I2cSerialBusV2` address) remains `0x0000`**, so Linux never instantiates an `i2c_client` on `i2c-0`.

### 2. Spurious `s2idle` Wakeup on GPIO 32 (`ExclusiveAndWake`)
Lenovo's `TPNL._CRS` (`SBFG`) configures `GpioInt (Level, ActiveLow, ExclusiveAndWake, PullNone)` on **`\_SB.GPIO` pin `0x0020` (GPIO 32)**.

With `ExclusiveAndWake` enabled on `GTCH7503:00` (`i2c-GTCH7503:00/power/wakeup = enabled`), closing the lid entered `s2idle` and bounced back awake ~5 seconds later with `pm_wakeup_irq = 7` (`pinctrl_amd`). Disabling wakeup eliminated the bounce completely (verified with a continuous 5-minute lid-closed `s2idle` sleep waking cleanly on IRQ `9` / `acpi` lid open).

---

## How `SSDT-TOUCH.dsl` Fixes Both Issues Safely

- Adds `Device (TPN2)` under `\_SB.I2CA` with `_HID = "GTCH7503"`, `_CID = "PNP0C50"`, `I2cSerialBusV2` addr `0x0010` @ `400 kHz`, and `_DSM` returning descriptor register `0x01`.
- Uses **`Exclusive`** (instead of `ExclusiveAndWake`) on `GpioInt` pin `0x0020` to prevent spurious `s2idle` wakeups.
- **Multi-machine & future-BIOS guard in `_STA`:** returns `0x0F` **only** when `\PNVD` and `\PNPD` exist, equal `0x2A94` and `0xA846`, and `\_SB.I2CA.TPNL.EBTX == Zero` (meaning the BIOS did not match it). On all other machines — or after a Lenovo BIOS update that adds `0xA846` — `TPN2._STA` returns `0x00` cleanly.
- Compiles cleanly with `iasl` (`20260930`): **0 Errors, 0 Warnings, 0 Remarks** (`495` bytes, checksum `0x41`).

---

## Build & Install (Dracut / Early Initramfs)

> **Secure Boot / Kernel Lockdown Note:** Initrd ACPI table overrides require `CONFIG_ACPI_TABLE_UPGRADE=y` and a kernel that is **not** in lockdown mode (`[none]` in `/sys/kernel/security/lockdown`). On Bazzite's `ogc` kernel (`7.3.9-ogc1.1.fc45.x86_64`), `CONFIG_LOCK_DOWN_KERNEL_FORCE_NONE=y` allows the override even with Secure Boot enabled. Stock distro kernels that enable EFI Secure Boot lockdown will log `ACPI: kernel is locked down, ignoring table override` unless Secure Boot is disabled.

### 1. Build and validate
```bash
# Requires acpica-tools (iasl) and python3
./scripts/build.sh
# Outputs: build/SSDT-TOUCH.aml
```

### 2. Install into dracut
```bash
sudo install -d -m 755 /usr/lib/dracut/acpi-tables
sudo install -m 644 build/SSDT-TOUCH.aml /usr/lib/dracut/acpi-tables/SSDT-TOUCH.aml
sudo install -m 644 dracut/50-acpi-touchscreen.conf /usr/lib/dracut/dracut.conf.d/50-acpi-touchscreen.conf
```
*(For local testing on `rpm-ostree` systems, place files under `/etc/dracut.conf.d/acpi-tables/` and `/etc/dracut.conf.d/acpi-touchscreen.conf` with the matching `acpi_table_dir`, then run `rpm-ostree initramfs --enable`. For `bootc` container images, bake the `.aml` and drop-in directly into the image build before regenerating initramfs.)*

### 3. Verify the table is in the early uncompressed cpio
```bash
cpio -it < /path/to/initramfs.img | grep -Fx 'kernel/firmware/acpi/SSDT-TOUCH.aml'
```

### 4. Verify after reboot
```bash
journalctl -k -b | grep -iE 'SSDT-TOUCH|TPNLFIX|GTCH7503|2A94|lockdown'
grep -iE '2a94|GTCH|touch' /proc/bus/input/devices
```
Expected:
```text
ACPI: Table Upgrade: install [SSDT-LENOVO- TPNLFIX]
hid-multitouch 0018:2A94:A846.xxxx: input,hidraw4: I2C HID v1.00 Device [GTCH7503:00 2A94:A846] on i2c-GTCH7503:00
```

### Rollback
- Boot a previous GRUB entry, or remove the drop-in + `.aml` file and regenerate initramfs (on `rpm-ostree`: `rpm-ostree initramfs --disable`).

---

## Upstream Fix Suggestions

### For Lenovo BIOS (`R2KET*`)
Adding `0xA846` alongside `0xA829` in `\_SB.I2CA.TPNL._INI` and `TPNL._STA` fixes both Linux and Windows:
```asl
// In \_SB.I2CA.TPNL._INI:
If (((PNVD == 0x2A94) && ((PNPD == 0xA829) || (PNPD == 0xA846))))
{
    _HID = "GTCH7503"
    HID2 = 0x01
    BADR = 0x10
    SPED = 0x00061A80
    EATX = 0x01
    Return (Zero)
}

// In \_SB.I2CA.TPNL._STA:
If (((PNVD == 0x2A94) && ((PNPD == 0xA829) || (PNPD == 0xA846))))
{
    EBTX = 0x01
}
```
Additionally, replacing `ExclusiveAndWake` with `Exclusive` on `SBFG` (GPIO `0x0020`) prevents spurious `s2idle` wakeups on `GTCH7503` panels.

### For Linux Kernel (`gpiolib-acpi-quirks.c`)
Even with a fixed BIOS (or on `2A94:A829` factory units), `ExclusiveAndWake` on GPIO 32 causes `s2idle` bounce wakeups. A DMI `ignore_wake` quirk (`GTCH7503:00@32`) solves this upstream — see the reference snippet in [`patches/0001-gpiolib-acpi-ignore-wake-thinkpad-e14-gen6.snippet`](patches/0001-gpiolib-acpi-ignore-wake-thinkpad-e14-gen6.snippet).

## Tested On
- **Hardware:** Lenovo ThinkPad E14 Gen 6 AMD (`21M4S45100`), BIOS `R2KET39W (1.28)` (`03/18/2026`)
- **Panel:** BOE `NV140WUM-T02` (G2Touch `0x2A94:0xA846`, OEM factory-installed)
- **OS / Kernel:** Bazzite 45 (Fedora 45 atomic), kernel `7.3.9-ogc1.1.fc45.x86_64`
- **Status:** Touchscreen working out of the box with `hid-multitouch`; `s2idle` suspend/resume verified clean (5-minute lid-close sleep, wake on lid open IRQ 9) when wakeup is disabled.
