# Backlog: the remaining 8080 and 8085 machines

Status: **proposed 2026-12-18.** Nothing here is built. An inventory of the machines built on the 8080 and 8085 (and
their clones) that Retrocore does not run yet, ranked by how many were made, with a plan to build them in that order.
Jeremy asked for the list and its order on 2026-12-18; the proposed decisions below go ahead as written unless he
changes them.

Retrocore runs two 8080-family machines today: the [Altair 8800](Altair8800.md) (8080) and the
[TRS-80 Model 100](Trs80Model100.md) with the Tandy 102 (80C85). The [CPU core](I8080.md) runs both chips.

## What counts

- **In:** machines whose main processor is an 8080, 8080A or 8085, or a pin- and opcode-compatible clone (the Soviet
  KR580VM80A, the Czechoslovak MHB8080A, the OKI 80C85).
- **Out:** Z80 machines, even those that run 8080 code (the Exidy Sorcerer, the Heathkit H89, Cromemco); they belong
  to the Z80's list. 8008 machines (SCELBI, Mark-8) wait for an 8008 core, which [I8080.md](I8080.md) defers.
- **Arcade boards** are in the inventory, because one of them is the most-made 8080 machine there is, but whether
  Retrocore takes on arcade hardware at all is open (decision 2 below).

## How popular each was

Few makers published unit counts, so the ranking mixes counts with estimates. The **Evidence** column says which.

| Rank | Machine | CPU | Years | Units | Evidence |
| --- | --- | --- | --- | --- | --- |
| 1 | DEC VT100 video terminal, with the VT101 and VT102 | 8080 (VT100); 8085 (VT102, and the VT101 by one report) | 1978-1983 | Over 6 million VT-series terminals, "largely" VT100s | [Wikipedia](https://en.wikipedia.org/wiki/VT100), [York exhibit](https://www.york.ac.uk/computer-science/about/news/50-years/exhibition/dec-vt100/); no VT100-only count found |
| 2 | Taito/Midway *Space Invaders* and the Midway 8080 board family (from *Gun Fight*, 1975) | 8080 | 1975-1981 | About 360,000 Space Invaders cabinets by 1980 (300,000 Japan, 60,000 US) | [Giant Bomb](https://giantbomb.com/wiki/Games/Space_Invaders); secondary only |
| 3 | The Model 100's relatives: Kyocera Kyotronic 85, Olivetti M10, NEC PC-8201/8201A and PC-8300, Tandy 200 | 80C85 | 1983-1986 | "Over 6 million" is claimed for the Model 100 itself; the relatives each far fewer | Not checked; [Computing History](https://www.computinghistory.org.uk/det/16680/NEC-PC-8201A/) calls the NEC rare |
| 4 | Radio-86RK and its factory versions (Mikrosha, Apogey BK-01, Partner 01.01), with its predecessor Mikro-80 | KR580VM80A | 1983-1990s | Built from *Radio* magazine plans by hobbyists and cooperatives; Mikrosha alone 3,400 in 1987 | [Wikipedia](https://en.wikipedia.org/wiki/Radio-86RK); estimate: tens of thousands in all |
| 5 | Vector-06C | KR580VM80A at 3 MHz | 1987-1990s | Made by several factories; no total found | [Wikipedia](https://en.wikipedia.org/wiki/Vector-06C); estimate: tens of thousands |
| 6 | NEC TK-80 single-board kit (and the TK-80BS BASIC station) | uPD8080A | 1976-1980s | 17,000 by October 1977 and 26,000 by October 1978 (Wikipedia); about 66,000 in its first two years (IPSJ); the sources disagree | [Wikipedia](https://en.wikipedia.org/wiki/TK-80), [IPSJ Computer Museum](https://museum.ipsj.or.jp/en/computer/personal/0002.html) |
| 7 | IMSAI 8080 | 8080A | 1975-1978 | 17,000 to 20,000, and about 2,500 more as Fischer-Freitas | [Wikipedia](https://en.wikipedia.org/wiki/IMSAI_8080) |
| 8 | Processor Technology Sol-20 | 8080A | 1977-1979 | About 10,000 to 12,000 | [Wikipedia](https://en.wikipedia.org/wiki/Sol-20) |
| 9 | Tesla PMD 85 (85-1, 85-2, 85-3) | MHB8080A | 1985-1989 | "Deployed en masse" in Slovak schools; no total found | [Wikipedia](https://en.wikipedia.org/wiki/PMD_85); estimate: thousands to tens of thousands |
| 10 | Heathkit H8 | 8080A | 1977-1982 | No count found | [Wikipedia](https://en.wikipedia.org/wiki/Heathkit_H8); estimate: thousands |
| 11 | Intel development systems: SDK-80 and SDK-85 kits, Intellec MDS-800 and Series II (ISIS-II) | 8080, 8085 | 1975-1982 | No count found; the SDK-85 was the standard 8085 trainer | Estimate: thousands of each |
| 12 | Intelligent Systems Compucolor II | 8080A | 1977-1980 | No count found | [Wikipedia](https://en.wikipedia.org/wiki/Compucolor); estimate: thousands |
| 13 | Long tail: PolyMorphic Poly-88, Interact Home Computer, IBM System/23 Datamaster (8085), Juku E5101 (Estonia), Specialist and Orion-128 (USSR) | 8080, 8085 | 1976-1990 | Small or unknown | Estimates only |

The Zenith Z-100 has an 8085, but beside an 8088 that runs MS-DOS; it is an 8088 machine first and is left to that CPU.

## What each needs

Retrocore's shared chips (`Retrocore.Machines.Chips`) have one Intel peripheral, the 8155 (`Pio8155`), and no 8251
USART, 8253 timer, 8255 PPI, 8257 DMA, 8259 interrupt controller or 8275 CRT controller. The list below names, for each
machine, what is new and what it reuses. Oracles are run as separate programs only, and each MAME driver's SPDX line is
checked before its code is read (the per-file licences below were checked on 2026-12-18 at MAME's `master`).

| Machine | New chips and parts | Reuses | Primary documents | Oracle |
| --- | --- | --- | --- | --- |
| VT100 | 8224/8228 timing, DC011/DC012 video timing and control, the Advanced Video Option, the ER1400 non-volatile RAM, the 8251, the LK01 keyboard's scanner | `ISerialLine`, `SerialTerminal` ideas | DEC *VT100 Series Technical Manual* (EK-VT100-TM), *VT100 User Guide*, the schematics in the print set | MAME `dec/vt100.cpp` (BSD-3-Clause) |
| Space Invaders board | MB14241 barrel shifter, a 256x224 framebuffer rotated on screen, discrete and SN76477 sound | Interrupts by `RST 1` and `RST 2` from `InterruptData` | Midway's schematics and operator's manual | MAME `midw8080/mw8080bw.cpp` (BSD-3-Clause) |
| Model 100 relatives | Tandy 200: HD61830 LCD, banked ROM and RAM; PC-8201A: its own ports, banks and N82-BASIC; PC-8300: a later PC-8201A, its differences to settle from its documents | Nearly all of `Retrocore.Machines.Trs80Model100` | Listed in [Trs80Model100.md](Trs80Model100.md) | MAME `kyocera/kyocera.cpp` (BSD-3-Clause; `kc85`, `m10`, `pc8201`, `pc8201a`, `npc8300`, `tandy200`) |
| TK-80 | The multiplexed seven-segment display and hex keypad; the TK-80BS's video and BASIC | The 8255 from the Radio-86RK | NEC's TK-80 manual (with the monitor's listing) | MAME `nec/tk80bs.cpp` for the TK-80BS (BSD-3-Clause); the TK-80's own driver not yet found |
| Radio-86RK | 8275 CRTC, 8257 DMA, 8255 | Cassette encoders | *Radio* magazine 1986 series (schematics and the monitor's listing) | MAME `ussr/radio86.cpp` (BSD-3-Clause) |
| Vector-06C | Its palette and bitplane video, the 8253 | The 8255 from the Radio-86RK; `WesternDigitalFloppyDiskController` for its WD1793 floppy; `Ay38910` for the optional AY | Its service documentation and published schematics | MAME `ussr/vector06.cpp` (BSD-3-Clause) |
| IMSAI 8080 | The IMSAI front panel's switches and lights (on the Altair's front panel model), the SIO-2 board, the FIF disk controller | The 8251 from the VT100, on the SIO-2 board; the Altair's S-100 bus model, front panel model, 8-inch drives and CP/M | IMSAI manuals (bitsavers) | SIMH `altairz80` (X11-style licence, owner decides before its code is read), z80pack `imsaisim` (licence to check) |
| Sol-20 | VDM-style 64x16 video, CUTS (Kansas City) cassette, the keyboard port, SOLOS/CONSOL, and its disk systems (which ones to settle from its documents) | S-100 parts from the Altair | *Sol Systems Manual*, the SOLOS listing | MAME's Sol-20 driver (licence to check) |
| PMD 85 | Its 288x256 bitmap video, ROM modules | The 8251, 8255 and 8253 from the VT100, Radio-86RK and Vector-06C; cassette | Tesla documentation, PMD 85 Infoserver | MAME `tesla/pmd85.cpp` (BSD-3-Clause) |
| Heathkit H8 | The octal front panel (keypad, LEDs), PAM-8 ROM, H8-5 serial and cassette, H17 hard-sectored drives | Cassette, `FloppyDrive` | Heathkit manuals with PAM-8's listing, HDOS sources (said to be public domain) | MAME's H8 driver (licence to check) |
| Intel SDK-85, MDS | 8155/8355/8755 for the SDK-85 (`Pio8155` exists), 8279 keyboard/display; the MDS adds the 8259 and its three-byte `CALL` acknowledge | `Pio8155` | Intel *SDK-85 User's Manual* (with the monitor's listing), Intellec manuals | MAME `intel/sdk85.cpp`, `intel/imds2.cpp` (BSD-3-Clause) |
| Compucolor II | SMC CRT 5027, TMS 5501, its disk drive | | Compucolor manuals, the *Programming and Reference Manual* | MAME `isc/compucolor.cpp` (BSD-3-Clause) |

## The order

Built in the ranking's order, except that the Kyotronic 85 and M10 come first because they are nearly free:

1. **The Kyotronic 85 and Olivetti M10.** Already [phase 6 of the Model 100](Trs80Model100.md#phases) and nearly
   free; they ride along with whichever step comes first.
2. **The VT100.** The most-made 8080 machine. It also gives the other machines a terminal: wired to the Altair's or
   an IMSAI's serial port through `ISerialLine`, it shows their consoles as a real terminal would. It brings the 8251.
3. **Space Invaders and the Midway 8080 boards**, only if decision 2 takes arcade boards on; otherwise skipped.
4. **The Tandy 200 and NEC PC-8201A (with the PC-8300)**, the rest of the Model 100 family, as machine models of
   their own.
5. **The Radio-86RK family.** Brings the 8255, 8257 and 8275, which the factory versions and Specialist reuse.
6. **The Vector-06C.** Brings the 8253; reuses the 8255 from step 5 and the WD floppy controller.
7. **The NEC TK-80**, then the TK-80BS. Reuses the 8255.
8. **The IMSAI 8080.** Cheap after the Altair: the S-100 model, CP/M and the front panel's design carry over.
9. **The Sol-20.**
10. **The PMD 85.** Reuses the 8251, 8255 and 8253 from steps 2, 5 and 6.
11. **The Heathkit H8.**
12. **The Intel SDK-85**, then the Intellec MDS with ISIS-II, which needs the 8259's `CALL` acknowledge noted as open in
    [I8080.md](I8080.md).
13. **The Compucolor II.**
14. **The long tail**, one at a time if asked for.

Each machine follows the pattern the Kaypro, Lisa and TI-99/4A plans use: documents gathered into the plans repo
first, a backlog document of its own, then the machine, its debug target, the extension's and Desktop's catalog
entries and a guide, with its ROMs as SDK sources where their documents allow.

## Proposed decisions (2026-12-18)

1. **Rank by units made**, as Jeremy asked; the Kyotronic 85 and M10 move to the front because they are already
   planned and nearly free.
2. **Arcade boards: open.** Space Invaders ranks second, but no arcade hardware is in Retrocore. Proposed: skip step 3
   until Jeremy says otherwise, so the VT100 is followed by the Tandy 200, PC-8201A and PC-8300.
3. **The Intel peripherals are shared chips**, in `Retrocore.Machines.Chips` beside `Pio8155`, each tested against
   its Intel data sheet as the 6850 was.
4. **Every ROM is user supplied**, as for the other machines, with SDK sources where documents (published listings
   for the SDK-85, Radio-86RK, Sol-20 and H8) make that practical.

## Open

- Unit counts for most machines below rank 8 were not found; the ranking there is an estimate and may change as each
  machine's documents are gathered.
- Which disk systems the Sol-20 plan covers, settled from its documents.
- The VT100 family's CPUs: the VT102's 8085 is well attested, the VT101's rests on one report; DEC's manuals settle it.
- The licences of MAME's Sol-20 and H8 drivers and the TK-80's own driver once found, of z80pack and of SIMH are not
  settled yet; each is checked before its code is read.
