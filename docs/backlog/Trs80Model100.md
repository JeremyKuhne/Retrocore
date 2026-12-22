# Backlog: the TRS-80 Model 100

Status: **built, but for the relatives.** The Model 100 and the Tandy 102, with their ROMs' source, BASIC, files,
cassette, serial port, printer and disk drives, are done ([Model 100](../Trs80Model100.md)). What is left is below.

## The relatives

Kyocera designed the machine and sold it under many badges, so one machine model covers a family:

1. **The Kyotronic 85 and Olivetti M10**, next: the same board. The M10's RAM variables lie elsewhere (its directory
   is at `$F961`, as the Kyotronic's is, where the Model 100's is at `$F962`), and the European M10 has no modem.
2. **The Tandy 200** (1984), a machine model of its own that shares the chips: 72 KB of ROM in three banks, up to three
   24 KB RAM banks, a 16-line LCD on an HD61830, and Multiplan built in. Its directory is at `$F252`.
3. **The NEC PC-8201A**, also its own: the same CPU and LCD drivers, but its own ROM, N82-BASIC with different tokens,
   its own ports and banked RAM. Its directory is at `$F84F`.

Their ROMs, from MAME 0.264's `-listxml` and Bitchin100's
[Model and ROM information](https://bitchin100.com/wiki/index.php?title=Model_and_ROM_information):

| Model | MAME set | ROM file | CRC32 | Notes |
| --- | --- | --- | --- | --- |
| Kyotronic 85 (Japan) | `kc85` | `kc85rom.bin` | `8a9ddd6b` | The original; 16 KB of RAM by default in MAME |
| Olivetti M10 | `m10` | `m10rom.m12` | `f0e8447a` | |
| NEC PC-8201 and 8201A | `pc8201`, `pc8201a` | `pc8201rom.rom` (the 8201A's) | `30555035` | Up to 96 KB of banked RAM, a cassette cartridge |
| NEC PC-8300 | `npc8300` | `831000-438_…z01.bin` | `a3c15dcb` | 1987 |
| Tandy 200 | `tandy200` | `t200rom.bin` (72 KB) | `e3358b38` | MAME calls it a bad dump |

The page also lists Model 100s and 102s whose ROMs have not been dumped here: a UK Model 100 without a modem, closer to
the Kyotronic's (checksum EEA4, or F0BF under another marking); a European one with a different modem (A8B7); a US
26-3802B whose ROM has the modem's code but whose board has no modem; a Norwegian Tele badge with a national keyboard;
and European and UK 102s (B20F). A Y2K-patched US ROM has the checksum A2CC, where the original's is A2D4.

## Later

- The modem's telephone line (`$A0`), and the bar-code wand on RST 5.5 and port C bit 3.
- DTR, CTS and DSR as lines the host sees or drives, and the carrier. CTS and DSR read asserted only with
  the Portable Disk Drive plugged in and the UART on the RS-232 port.
- Parity and framing errors, which the host's whole characters cannot have.
- A low battery and the power failing, which drives TRAP.
- Hover help for Model 100 BASIC's words.
- Saving the RAM image from the **Drives** view on demand. It is saved as the session ends and at the recovery
  journal's checkpoints.

## Known gaps

- **The TPDD-2:** its firmware's order for a directory listing has not been traced. Loading from a disk image and saving
  to a TPDD-2 through TS-DOS are untested, and so are the utility disk's Floppy and the boot mode that loads it.
- **Both drives:** the disk-change condition is never set. The utility disks' system files, which have no sector
  chain, read on past the chain's last sector toward the block's last; a real drive may stop at the chain's end. A data
  disk with no directory, such as Sardine's dictionary, is listed as whatever its sector 0 holds.
- **Files read from a tape's recording:** an empty text, which the ROM saves as a header alone, is left out, as is a
  file whose recording has noise that looks like the start of a data block. A recording made with the recorder running
  while the ROM had stopped it may hold later blocks the reader does not take.
- **Speed against MAME.** A BASIC loop printing numbers runs within a line of MAME's in three seconds, a little slower.
  MAME's 8085 counts TRAP's and RST 5.5 to 7.5's entries as 11 states and this core as 12. The 8155's count registers
  read back the counts left, where the chip counts by twos, and the LCD's busy times are not modeled. A longer timed
  comparison would settle it.
- **The service manual** (26-3801 and 26-3802) has not been searched for what the Technical Reference leaves out.
