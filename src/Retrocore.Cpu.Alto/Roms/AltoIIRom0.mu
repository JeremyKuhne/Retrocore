; The Alto II's ROM0 microcode, the 1K words of microcode every Alto II runs (Alto Hardware Manual, May 1979,
; sections 2.4 and 8.4), and the constant ROM it shares with ROM1, in the language of Mu, Xerox's microassembler.
;
; This is the first form of Retrocore's source: written by Retrocore's tools from the dumped PROMs of an Alto II XM, it
; assembles with Retrocore's AltoMicroassembler to those PROMs bit for bit, so ROM0 and the constant ROM can be built
; without the dumps. Each statement is one microinstruction, in address order, so Mu's placement, the lowest free
; location, puts it back where it was, and each is named for what its routine does and documented from the manual, task
; by task. The names of functions and registers are AltoII.Definitions.mu's; a function that depends on the task (F1 and
; F2 from 10B, BS 3 and 4) is named for the task whose start (the address of its number, 2.4) reaches the code through
; NEXT and the branch conditions (each ORed into the NEXT of the instruction after the one that tests it, 2.4), and for
; the emulator where none does (code reached through BUS dispatches or from other banks).
;
#AltoII.Definitions.mu;
;
; The constant ROM (2.2), declared in address order so that Mu's placement puts each constant where the dump has
; it: an ordinary constant is named by its value, and one read through BS 4-7, ANDed with that source, is also a
; mask (MD, MOUSE, DISP or the task's BS 4 source after the &). ROM0 reads none of those from 240B to 337B.
$0$0;
$1$1;
$2$2;
$177776$177776;
$177777$177777;
$177777&BS4$M4:177777;
$177777&MD$M5:177777;
$17$17;
$17&MOUSE$M6:17;
$177777&DISP$M7:177777;
$3$3;
$4$4;
$5$5;
$6$6;
$7$7;
$7&BS4$M4:7;
$10$10;
$177770$177770;
$177770&DISP$M7:177770;
$20$20;
$37$37;
$40$40;
$77$77;
$100$100;
$100&BS4$M4:100;
$177&MD$M5:177;
$200$200;
$7&DISP$M7:7;
$377$377;
$177400$177400;
$2000$2000;
$400$400;
$420$420;
$420&BS4$M4:420;
$521$521;
$424$424;
$17&DISP$M7:17;
$426$426;
$430$430;
$7772$7772;
$170000$170000;
$40000$40000;
$40000&BS4$M4:40000;
$177774$177774;
$177766&MOUSE$M6:177766;
$177753&DISP$M7:177753;
$44000$44000;
$66000$66000;
$4000$4000;
$10000$10000;
$177000&BS4$M4:177000;
$77777$77777;
$77740&MOUSE$M6:77740;
$77400&DISP$M7:77400;
$177675$177675;
$7400$7400;
$7417$7417;
$170360$170360;
$60110&BS4$M4:60110;
$30000$30000;
$70531&MOUSE$M6:70531;
$20411&DISP$M7:20411;
$65074$65074;
$41023$41023;
$122645$122645;
$177034$177034;
$37400$37400;
$37400&BS4$M4:37400;
$177700$177700;
$452$452;
$500$500;
$100000$100000;
$177740$177740;
$277$277;
$177771$177771;
$177760$177760;
$177760&BS4$M4:177760;
$177775$177775;
$4560&MOUSE$M6:4560;
$56440&DISP$M7:56440;
$34104$34104;
$64024$64024;
$176000$176000;
$177040$177040;
$177042&BS4$M4:177042;
$203&MD$M5:203;
$360&MOUSE$M6:360;
$177600&DISP$M7:177600;
$174000$174000;
$160000$160000;
$140000$140000;
$777$777;
$1777$1777;
$3777&MD$M5:3777;
$7777$7777;
$17777&DISP$M7:17777;
$37777$37777;
$1000$1000;
$20000$20000;
$177761$177761;
$526$526;
$527$527;
$470$470;
$6000&DISP$M7:6000;
$460$460;
$14023$14023;
$600$600;
$601$601;
$602$602;
$603$603;
$604$604;
$605&DISP$M7:605;
$606$606;
$607$607;
$610$610;
$612$612;
$422$422;
$423&MD$M5:423;
$402$402;
$177760&DISP$M7:177760;
$523$523;
$524$524;
$177757$177757;
$177744$177744;
$177773$177773;
$12$12;
$177701$177701;
$37&DISP$M7:37;
$7000$7000;
$176$176;
$177576$177576;
$30$30;
$15&BS4$M4:15;
$1770&MD$M5:1770;
$101771&MOUSE$M6:101771;
$177740&DISP$M7:177740;
$175777$175777;
$11$11;
$13$13;
$14$14;
$16&BS4$M4:16;
$60&MD$M5:60;
$776&MOUSE$M6:776;
$177577&DISP$M7:177577;
$100777$100777;
$177677$177677;
$177714$177714;
$2527$2527;
$101&BS4$M4:101;
$630&MD$M5:630;
$631&MOUSE$M6:631;
$642&DISP$M7:642;
$177162$177162;
$177130$177130;
$22$22;
$24$24;
$335&BS4$M4:335;
$1377$1377;
$401&MOUSE$M6:401;
$1&DISP$M7:1;
$2001$2001;
$21$21;
$23$23;
$25$25;
$26&BS4$M4:26;
$27$27;
$31&MOUSE$M6:31;
$3&DISP$M7:3;
$1675$1675;
$736$736;
$177120$177120;
$300$300;
$6001&BS4$M4:6001;
$61000&MD$M5:61000;
$61400&MOUSE$M6:61400;
$10&DISP$M7:10;
$62000$62000;
$62400$62400;
$67000$67000;
$63400$63400;
$64400&BS4$M4:64400;
$66400&MD$M5:66400;
$63000&MOUSE$M6:63000;
$14&DISP$M7:14;
$65400$65400;
$65401$65401;
$65402$65402;
$65403$65403;
$65404&BS4$M4:65404;
$65405&MD$M5:65405;
$65406&MOUSE$M6:65406;
$20&DISP$M7:20;
$65407$65407;
$65410$65410;
$65411$65411;
$65412$65412;
$65413&BS4$M4:65413;
$65414&MD$M5:65414;
$65415&MOUSE$M6:65415;
$40&DISP$M7:40;
$65416$65416;
$65417$65417;
$177763$177763;
$177024$177024;
$177025&BS4$M4:177025;
$177026$177026;
$7774$7774;
$100&DISP$M7:100;
$2377$2377;
$2777$2777;
$3377$3377;
$477$477;
$576$576;
$177175$177175;
$200&DISP$M7:200;
$300&DISP$M7:300;
$377&DISP$M7:377;
;
; Locations the PROM leaves unprogrammed, reserved so no statement takes them.
!1775,1,BLANK1775;
!1776,1,BLANK1776;
!1777,1,BLANK1777;
;
; The R registers named so far: NWW, the emulator's new interrupts waiting, which other tasks OR their interrupt bits
; into (3.2); five of the display controller's six (4.3; this code has no use for MTEMP, its temporary); the cursor's
; three (4.4); PC, SAD, KNMAR and DCBR, which the parity task saves (5.5's names); the Ethernet's two (7.3); and the
; emulator's accumulators (3.1) and XREG (8.6).
$NWW$R4;                         Bit 0 set disables interrupts; bits 1-15 are the channels waiting (3.2).
$SAD$R5;                         The emulator's temporary (5.5: indirection); also CYRET, the cycle return (9.2.1).
$PC$R6;                          The emulator's program counter (5.5).
$CursorXComplement$R20;          CURSORX (426B) XOR 177777 from the display vertical task; 0 below the cursor.
$CursorBits$R21;                 The cursor bitmap's word for the scan line, from the memory refresh task (4.4).
$CursorRow$R27;                  The scan line's row of the cursor bitmap, negative above it (4.4).
$CBA$R22;                        The current DCB's address plus 1 (4.3).
$AECL$R23;                       The address of the scan line's last doubleword (DHT leaves NWRDS for DWT).
$SLC$R24;                        Scan lines left in the current DCB in this field (4.3).
$HTAB$R26;                       Tab words left on the scan line (4.3).
$DWA$R30;                        The address of the bit map doubleword being fetched (4.3).
$KNMAR$R33;                      The disk's word pointer (5.5); the sector task also keeps a disk address in it.
$DCBR$R34;                       The disk's control block fetch pointer (5.5).
$ECNTR$R12;                      The Ethernet's words left in the buffer or its countdown (7.3); also ELLOC.
$EPNTR$R13;                      The Ethernet's pointer to the word before the next (7.3); also its flag and status.
$AC0$R3;                         The accumulators, AC0-AC3 in R3-R0 (3.1); R0, AC3, is left as R0: many tasks
$AC1$R2;                         use it as an idle bus source. ACSOURCE, ACDEST and DNS put the complement of
$AC2$R1;                         the instruction's AC field in RSELECT's low bits (3.4).
$XREG$R7;                        The instruction cycled 8 for a RAM trap (8.6); also the emulator's temporary.
;
; Task 0, the emulator, starts here: the lowest priority, always awake (appendix D, section 3). Each instruction
; starts at EmuStart: it fetches at PC (plus SKIP), goes to the interrupt check when NWW has a channel and interrupts
; are on, and dispatches by IR_, ACSOURCE and IDISP (3.4) to the memory reference, jump and A group words. In the S
; group, EmuNopar dispatches 61000B-61026B on DISP and sends 61027B and up to EmuTrap1; other unused opcodes reach
; it through EmuRamTrap, or EmuTrap for 77400B-77777B (3.1, 8.6).
EmulatorTask: SAD_ L, MAR_ L_ IR_ 0, :EmuBootStore; A boot starts here (3.3).
DvtSetCba: CBA_ L, L_ 0, :DvtClearCursorBits;      CBA is DASTART+1, so DHT first reads DASTART as a link.
DvtOddFieldCursorCount: L_ 177700-T-1, TASK, :DvtStoreCursorCount; 177700B-y (odd field -1) for CursorRow.
DvtEvenFieldCursorCount: L_ 177700-T, TASK, :DvtStoreCursorCount;
;
; Task 4, KSEC, the disk sector task (6). At a sector that ends a command it stores the status in DCB+1, interrupts
; through DCB+6 or DCB+7 and, without errors, takes the link. Every sector it interrupts through KBLK+3, stores the
; status in KBLK+1 and DCBR in KBLK, then checks the command's seal, sector and drive, seeks if the cylinder differs,
; and lets the word task run when the sector comes round (6.1). An error abandons the chain: KBLK 0, KBLK+2 -1.
DiskSectorTask: MAR_ 523, :KsecClearLatches;          Reset, and after an error: KBLK+2.
DvtClearCursorBits: CursorBits_ L, :DvtClearSlc; No cursor bits for the field's first lines.
DvtClearSlc: SLC_ L, :DvtReadInterruptMask;        SLC 0: DHT starts by following that link.
;
; Task 7, the Ethernet task (7.3). SIO wakes it with a command, which it dispatches on: an output command counts
; down a random interval (the clock ANDed with ELLOC, which gains a one bit from the right each try; status 3 when
; its top bit was set), listening under it when EICLOC is not 0, then loads ECNTR and EPNTR from EOCLOC and EOPLOC
; and fills the FIFO, retrying after a collision. An input command starts the receiver, accepts a packet whose
; destination is the host, 0, or anything when EHLOC is 0, loads ECNTR and EPNTR from EICLOC and EIPLOC, and stores
; words until the packet ends or the buffer fills. Every end posts: EELOC gets ECNTR, EPLOC the status (7.1), and
; EBLOC is ORed into NWW.
EthernetTask: L_ 0, ERBFCT, :EthClearFlag;         ERBFCT picks the command.
;
; Task 10B, MRT, memory refresh (2.3), woken every 38.08 microseconds (appendix D). Each time it makes four refresh
; cycles and, between them, moves the mouse coordinates one step (5.2), ticks the clock in R37 and RTC, runs the
; interval timer (3.1, RCLK and SIT), and sets up the cursor for the next scan line (4.4).
MemoryRefreshTask: MAR_ R37, :MrtMouseDispatch;    A refresh cycle: RSELECT is 37B (2.3).
;
; Task 11B, DWT, the display word task (4). Each scan line it gives the display's buffer HTAB blank words, then the
; line's doublewords from DWA through AECL, and blocks after the last (4.3).
DisplayWordTask: T_ DWA, :DwtLastDoublewordAddress; Woken each scan line (4.2).
;
; Task 12B, CURT, the cursor task (4.4). During horizontal retrace it copies the cursor's x coordinate, which the
; display vertical task leaves in R complemented at the start of each field, and this scan line's 16 bits of the
; cursor bitmap, which the memory refresh task leaves in R, into the cursor hardware.
CursorTask: XPREG_ CursorXComplement, TASK, :LoadCursorBits;
;
; Task 13B, DHT, the display horizontal task (4). Before each scan line it sets up DWT's registers from the current
; DCB, following the link to the next DCB when SLC runs out, and blocks for the rest of the field at the end of the
; list (4.3).
DisplayHorizontalTask: MAR_ CBA-1, :DhtCheckSlc;   Fetch the DCB's link and DCB+1 through CBA.
;
; Task 14B, DVT, the display vertical task (4). At the start of each field it points CBA at DASTART+1, clears SLC,
; ORs the mask at DASTART+1 into NWW and fetches the cursor's position (4.3, 4.4).
DisplayVerticalTask: MAR_ L_ 420+1, :DvtSetCba;    Fetch DASTART+1, the mask of interrupts for each field (4.1).
;
; Task 15B, PART, the parity task (5.5). After a memory error it disables MECR's interrupts, saves DCBR, KNMAR, DWA,
; CBA, PC and SAD in 614B-621B and interrupts the emulator on channel 15.
ParityTask: T_ 10, :ParDisableErrors;              The count: 10B picks ParSaveSad first.
;
; Task 16B, KWD, the disk word task (6). Each sector it moves the header, label and data records in turn (6.1):
; for each, a starting delay of words counted up in R32 (longer for the header), then the words from the block's
; address in R31, high to low, read, written or checked against memory with a running checksum in R32, the checksum
; itself, and a finishing delay. INIT ends the waiting at the start of a sector's transfer.
DiskWordTask: L_ R31+T, RWC, :KwdSetAddress;       From R31+T, past the block, down to R31.
DvtReadInterruptMask: T_ MD, :DvtMergeInterrupts;  The mask.
EmuStart: MAR_ T_ PC+SKIP, :EmuCheckInterrupts;    Fetches at PC, or PC+1 when SKIP is set (3.4).
EmuPcCallJump: T_ XREG, SWMODE, BUS, :EmuNovem;    To PC AND 777B, in the bank SWMODE picks (8.4).
EmuRamCycle: XREG_ L, L_ 0+1, :EmuCycleStart;      RAMCYCX (22B, 9.2.1): L the count, T the word; SAD 1.
DvtMergeInterrupts: L_ NWWORT, :DvtFetchCursorLocation; ORed into NWW, it interrupts once a field.
DhtNewDcb: T_ 37400, :DhtNewDcbMode;
DhtEndOfList: SINK_ R0, BLOCK, :DhtStoreFirstDwa;  Link 0: block until the next field.
DhtNewHighResolution: HTAB_ LLCY8, :DhtOddFieldNwrds;
DhtNewLowResolution: HTAB_ LLCY8, :DhtEvenFieldNwrds; Low resolution starts at SA in both fields.
DhtOddFieldNwrds: L_ T_ 377.T, :DhtOddFieldAecl;   The odd field starts at SA+NWRDS (4.1).
DhtEvenFieldNwrds: L_ 377ANDT, :DhtEvenFieldAecl;  NWRDS; T keeps the word at DCB+1.
DhtNextLine: T_ 37400, :DhtSkipLink;               Another line of this DCB; 37400B masks HTAB.
DhtFollowLink: L_ T_ MD+1, BUS=0, :DhtStoreCba;    L and T are the link+1; BUS=0 tests the link.
DhtHighResolution: L_ T_ 377.T, :DhtHighResolutionAecl; NWRDS.
DhtLowResolution: L_ T_ 377.T, :DhtLowResolutionAecl; NWRDS.
DvtFetchCursorLocation: MAR_ 426, :DvtStoreNww;    Fetch the cursor's x and y from 426B and 427B (4.4).
EmuTrap1: MAR_ 527, :EmuTrapIr;                    TRAP1 (8.6): TRAPPC (527B) gets PC (3.1).
DwtCheckHtab: L_ HTAB-1, TASK, BUS=0, :DwtStoreHtab; BUS=0 picks DwtFetchDoubleword when HTAB is 0.
DwtNoWords: SINK_ R0, BLOCK, :DwtNoWordsTask;      NWRDS 0: nothing to show on this line.
DwtOutputTab: DDR_ 0, :DwtCheckHtab;               A blank word for each tab word.
DwtFetchDoubleword: MAR_ T_ DWA, :DwtCompareAecl;
DwtLastDoubleword: DDR_ MD, BLOCK, :DwtLastSecondWord; DWA was AECL: the line's last two words, then block.
DwtDoubleword: DDR_ MD, TASK, :DwtSecondWord;
DvtStoreNww: NWW_ L, T_ 0-1, :DvtComplementCursorX;
DvtComplementCursorX: L_ MDXORT, :DvtReadCursorY;  x XOR 177777, for the cursor task.
DvtReadCursorY: T_ MD, EVENFIELD, :DvtStoreCursorX; y; EVENFIELD picks the even field's count below.
DvtStoreCursorX: CursorXComplement_ L, :DvtOddFieldCursorCount;
DvtStoreCursorCount: CursorRow_ L, :DisplayVerticalTask; The memory refresh task adds 2 a line (4.4).
DhtCheckSlc: L_ SLC-1, BUS=0, :DhtStoreSlc;        BUS=0 picks DhtFollowLink when no lines are left.
DhtStoreSlc: SLC_ L, :DhtNextLine;
DhtSkipLink: SINK_ MD, :DhtSetMode;                The link, not needed.
DhtSetMode: L_ MDANDT, T_ MD, SETMODE, :DhtStoreHtab; SETMODE takes bits 0-1, branching on low resolution.
DhtStoreHtab: HTAB_ LLCY8, :DhtHighResolution;     HTAB, cycled to the low bits.
EmuDirect: L_ DISP+T, TASK, IDISP, :EmuEffectiveAddress; I = 0: the effective address; IDISP picks the function.
EmuIndirect: MAR_ L_ DISP+T, :EmuIndirectSave;     Fetches the address (one level, 3.1).
EmuCycle: L_ DISP, SINK_ 17&DISP, BUS=0, :EmuCycleWord; CYCLE (3.1); BUS=0 picks EmuCycleAc1Count for 0.
EmuNopar: XREG_ LLCY8, :EmuNoparLimit;             61xxxB (3.4); XREG: the instruction cycled 8 (8.6).
EmuJsrii: MAR_ DISP+T, :EmuJsriiIr;                JSRII (base PC) and JSRIS (AC2): the first pointer.
; Section 3.4's table sends ACSOURCE's IR[3-7] = 1, 3 and 4 here, to RAMTRAP; the dispatch PROM (U3) sends them
; straight to 16B, EmuRamTrap, so ACSOURCE never reaches these three words.
EmuRamTrap5: SINK_ R0, :EmuRamTrap;                ACSOURCE 5, 6 and 7: RAMTRAP (3.4).
EmuRamTrap6: SINK_ R0, :EmuRamTrap;
EmuRamTrap7: SINK_ R0, :EmuRamTrap;
DhtHighResolutionAecl: AECL_ L, :DhtSkipOtherField; AECL holds NWRDS until DWT's first words.
DhtLowResolutionAecl: AECL_ L, T_ 0, :DhtSkipOtherField; Low resolution shows each line in both fields.
DhtSkipOtherField: L_ DWA+T, TASK, :DhtStoreDwa;   In high resolution, DWA skips the other field's line.
DhtStoreDwa: DWA_ L, :DisplayHorizontalTask;       DHT sleeps until DWT blocks.
DhtStoreCba: CBA_ L, MAR_ T, :DhtNewDcb;           CBA is the new DCB+1; fetch that word.
DhtNewDcbMode: L_ MDANDT, T_ MD, SETMODE, :DhtFetchBitMap; As DhtSetMode, for the new DCB.
EmuRamTrap: SINK_ R0, SWMODE, :EmuTrap;            RAMTRAP (8.6), ACSOURCE 16B: a RAM takes TRAP1.
EmuTrap: XREG_ LLCY8, :EmuTrap1;                   TRAP (8.6); ACSOURCE 17B (ROMTRAP) starts here.
EmuDir: T_ 100000, :EmuDisableNww;                 DIR (3.2).
EmuEir: L_ 100000, :EmuEnableMask;                 EIR (3.2).
EmuBri: MAR_ L_ 500, :EmuEnableMask;               BRI (3.2): PCLOC (500B).
EmuRclk: MAR_ 430, :EmuRclkLow;                    RCLK (3.1): RTC (430B) to AC0.
EmuSio: L_ AC0, STARTF, :EmuSioMask;               SIO (3.1): STARTF sends AC0 (3.4).
EmuBlt: MAR_ L_ AC0+1, :EmuBltSource;              BLT (3.1).
EmuBlks: L_ AC0, :EmuBlockCount;                   BLKS (3.1).
EmuSit: T_ AC0, :EmuSitOr;                         SIT (3.1): AC0 ORed into R37.
EmuJmpram: T_ AC1, SWMODE, BUS, :EmuNovem;         JMPRAM (8.5).
EmuRdram: T_ AC1, RDRAM, :EmuRdramData;            RDRAM (8.5).
EmuWrtram: T_ AC1, :EmuWrtramHigh;                 WRTRAM (8.5).
EmuDirs: T_ 100000, :EmuDirsTest;                  DIRS (3.2).
EmuVers: T_ 30000, :EmuVersValue;                  VERS (3.1).
EmuDread: MAR_ R0, :EmuDreadWait;                  DREAD (3.1).
EmuDwrite: MAR_ R0, :EmuDwriteWait;                DWRITE (3.1).
EmuDexch: MAR_ R0, :EmuDexchWait;                  DEXCH (3.1).
EmuMul: L_ AC2-1, BUS=0, :EmuMulSetup;             MUL (3.1); BUS=0 picks EmuMulByZero when AC2 is 0.
EmuDiv: T_ AC2, :EmuDivCheck;                      DIV (3.1).
EmuDiagnose1: MAR_ 177026, :EmuDiagnose1Wait;      DIAGNOSE1 (3.1): 177026B gets AC2, then DWRITE.
EmuDiagnose2: MAR_ R0, :EmuDiagnose2Ac0;           DIAGNOSE2 (3.1).
EmuBitBlt: L_ 0, :EmuBitBltRamCheck;               BITBLT (3.1): L 0 puts 0 in M, which only the RAM card has (8.7).
EmuXmlda: XMAR_ AC1, :EmuLoadWait;                 XMLDA (3.1): XMAR_ uses the alternate bank (2.3).
EmuXmsta: XMAR_ AC1, :EmuStaWord;                  XMSTA (3.1).
DhtFetchBitMap: MAR_ CBA+1, EVENFIELD, :DhtNewHighResolution; Fetch SA and SLC; EVENFIELD picks below.
DhtOddFieldAecl: AECL_ L, :DhtFirstDwa;
DhtEvenFieldAecl: AECL_ L, T_ 0, :DhtFirstDwa;
DhtFirstDwa: L_ MD+T, :DhtReadSlc;                 SA, plus NWRDS in a high-resolution odd field.
DhtReadSlc: T_ MD-1, :DhtStoreFirstDwa;            SLC, less the line being set up.
DhtStoreFirstDwa: DWA_ L, L_ T, TASK, :DhtStoreFirstSlc;
DhtStoreFirstSlc: SLC_ L, :DisplayHorizontalTask;
DwtLastDoublewordAddress: T_ 177775+T+1, :DwtComputeAecl; DWA-2.
DwtComputeAecl: L_ AECL+T, TASK, BUS=0, :DwtStoreAecl; NWRDS+DWA-2: the last doubleword. BUS=0: no words.
DwtStoreAecl: AECL_ L, :DwtCheckHtab;
DwtNoWordsTask: SINK_ R0, TASK, :DwtNextLine;
DwtStoreHtab: HTAB_ L, :DwtOutputTab;
DwtCompareAecl: L_ AECL-T-1, :DwtAdvanceDwa;       Carries if DWA is below AECL.
DwtAdvanceDwa: L_ 2+T, ALUCY, :DwtStoreDwa;        ALUCY tests DwtCompareAecl's carry (2.1).
DwtStoreDwa: DWA_ L, :DwtLastDoubleword;
DwtSecondWord: DDR_ MD, :DwtFetchDoubleword;
DwtLastSecondWord: DDR_ MD, TASK, :DwtNextLine;
DwtNextLine: SINK_ R0, :DisplayWordTask;
EthCommandDispatch: SINK_ R0, :EthRestartReceiver;
EthClearFlag: EPNTR_ L, :EthNoCommand;             EPNTR 0: no transmission waits.
EthCheckAddress: MAR_ 610, :EthHostMask;           EHLOC (610B).
EthReceiveUnder: SINK_ R0, EISFCT, :EthCountdown;  The receiver listens under the transmitter (7.3).
EthCountdownAlone: SINK_ R0, :EthCountdown;
EthOutputSave: ECNTR_ L, TASK, :EthOutputData;
EthOutputEnd: SINK_ R0, EEFCT, :EthOutputWait;     The buffer is in the FIFO: no more data wakeups.
EmuCycleBy0: XREG_ L, :EmuCycleReturn;             No rotation.
EmuCycleBy1: XREG_ LMLSH1, :EmuCycleReturn;        Left 1: MAGIC brings T's top bit in (3.4).
EmuCycleBy2: XREG_ LMLSH1, :EmuCycleLeft1;
EmuCycleBy3: XREG_ LMLSH1, :EmuCycleLeft2;
EmuCycleBy4: XREG_ LMLSH1, :EmuCycleLeft3;
EmuCycleBy5: XREG_ LLCY8, :EmuCycleRight3;         Left 8, then right 3.
EmuCycleBy6: XREG_ LLCY8, :EmuCycleRight2;
EmuCycleBy7: XREG_ LLCY8, :EmuCycleRight1;
EmuCycleBy10: XREG_ LLCY8, :EmuCycleReturn;        Left 8.
EmuCycleBy11: XREG_ LLCY8, :EmuCycleLeft1;         Left 8, then left 1.
EmuCycleBy12: XREG_ LLCY8, :EmuCycleLeft2;
EmuCycleBy13: XREG_ LLCY8, :EmuCycleLeft3;
EmuCycleBy14: XREG_ LMRSH1, :EmuCycleRight3;       Right 1 (MAGIC), then 3 more.
EmuCycleBy15: XREG_ LMRSH1, :EmuCycleRight2;
EmuCycleBy16: XREG_ LMRSH1, :EmuCycleRight1;
EmuCycleBy17: XREG_ LMRSH1, :EmuCycleReturn;
EthRestartReceiver: SINK_ R0, :EthReceive;         No command: listen again.
EthOutputAdvance: EPNTR_ L, L_ T, :EthOutputSave;
EthOutputNothing: L_ 3377, :EthPost;               Status 6, impossible (7.1).
EthNoCommand: L_ 3377, :EthPost;                   Woken without a command: status 6 (7.1).
EthBusyOutput: L_ 2777, :EthPost;                  Status 5, reset (7.1).
EthOutputReset: L_ 2777, :EthPost;                 Status 5, reset (7.1).
EthOutputComplete: L_ 777, :EthPost;               Status 1, output done (7.1).
EthOutput: MAR_ 603, :EthRandom;                   ELLOC (603B); collisions come back here to retry.
EthBusyInput: L_ 2777, :EthPost;                   Status 5, reset (7.1).
EthCollision: SINK_ R0, EPFCT, :EthOutput;         A collision: reset the interface, retry.
EthEndCollision: SINK_ R0, EPFCT, :EthOutput;      A collision: reset the interface, retry.
EthInput: SINK_ R0, :EthReceive;
EthBusyReset: L_ 2777, :EthPost;                   Status 5, reset (7.1).
EthOutputResetCollision: L_ 2777, :EthPost;             Status 5, reset (7.1).
EthEndReset: L_ 2777, :EthPost;                    Status 5, reset (7.1).
EthResetCommand: L_ 2777, :EthPost;                Both bits: reset, status 5 (7.1).
EthPostStatus: EPNTR_ L, TASK, :EthPostCount;      EPNTR: the status, microcode byte then 377B.
EthHostLeft: R25_ LLCY8, :EthDestination;          The host address in the left byte.
EthPostCount: MD_ ECNTR, :EthPostAddress;          EELOC: ECNTR (7.3).
EthCountdownWait: ECNTR_ L, EWFCT, :EthCountdown;  EWFCT after TASK: wake at the next tick (7.3).
EthPostAddress: MAR_ 600, :EthPostNww;             EPLOC (600B), then EBLOC (601B).
EthCommandDuring: SINK_ R0, TASK, ERBFCT, :EthCommandDispatch; ERBFCT picks the command.
EthReceiveCountdown: SINK_ R0, EWFCT, :EthCountdown; A transmission waits: back to the countdown.
EthAwaitPacket: SINK_ R0, :EthCheckAddress;        Resumes at EthCheckAddress when a packet arrives.
EthPostNww: T_ NWW, :EthPostWord;
EthCountdownTick: L_ ECNTR-1, TASK, BUS=0, :EthCountdownWait; BUS=0 picks EthTransmit at 0.
EthOutputWord: MAR_ L_ EPNTR+1, EBFCT, :EthOutputCount; EBFCT picks EthOutputReset or EthCollision.
EthOverrun: L_ 1377, :EthPost;                     Status 2, input buffer overrun (7.1).
EthInputSave: ECNTR_ L, :EthInputCount;
EthCountdownReset: L_ 2777, :EthPost;              Status 5, reset (7.1).
EthInputCount: T_ ECNTR-1, BUS=0, :EthInputWord;   BUS=0 picks EthInputEnd when ECNTR is 0.
EthPost: MAR_ 602, :EthPostStatus;                 EELOC (602B).
EthPostWord: MD_ EPNTR, EPFCT, :EthPostInterrupts; EPFCT ANDs in the interface's status byte (7.1).
EthInputData: MD_ EIDFCT, TASK, :EthInputSave;     EIDFCT: the FIFO's word into memory.
EthLoadOne: L_ R25+1, :EthStoreLoadAddress;        A one shifted into ELLOC from the right (7.1).
EthLoadOverflow: L_ 1777, :EthPost;                Status 3, load overflow (7.1).
EthInputAdvance: EPNTR_ L, L_ T, ECBFCT, :EthInputData; ECBFCT: after the end, a FIFO not empty posts 0.
EthInputEnd: L_ 377, :EthOverrun;                  Status 0, input done, or EthOverrun's 2 (ORs above).
EthDestination: L_ T_ 177400, EILFCT, :EthCompareHost; EILFCT: the packet's first word, left in the FIFO.
EthPromiscuous: SINK_ R0, TASK, :EthBroadcast;     All packets are accepted (7.3).
EthCountdown: L_ 177400, EBFCT, :EthCountdownFlag; EBFCT picks EthCountdownReset (SIO, data late, done).
EthTransmit: MAR_ 606, :EthTransmitReset;          EOCLOC (606B).
EthSetCount: ECNTR_ L, L_ T, TASK, ECBFCT, :EthSetPointer; ECBFCT picks the input loop when the FIFO holds words.
EthZeroLength: L_ 2377, :EthPost;                  Status 4, zero length buffer (7.1).
EthReceive: SINK_ EPNTR, EPFCT, BUS=0, :EthReceiveStart; Resets the interface; BUS=0 (EPNTR 0) picks EthAwaitPacket.
EthAccept: MAR_ 604, :EthCountWait;                EICLOC (604B).
EthNotBroadcast: SINK_ R0, :EthReceive;            Neither: restart the receiver.
EthBroadcast: SINK_ R0, :EthAccept;
EthPostInterrupts: L_ MDORT, TASK, :EthPostNwwStore; EBLOC OR NWW (7.3).
EthPostNwwStore: NWW_ L, :EthernetTask;
EthCountWait: SINK_ R0, :EthLoadCount;
EthLoadCount: L_ MD, BUS=0, :EthLoadPointer;       BUS=0 picks EthZeroLength for a count of 0.
EthLoadPointer: T_ MD-1, :EthSetCount;             The second word: the buffer pointer, less 1.
EthSetPointer: EPNTR_ L, :EthOutputWord;
EthHostMask: T_ 377, EBFCT, :EthHost;              EBFCT picks EthCommandDuring (SIO, data late, done).
EthHost: L_ MDANDT, BUS=0, :EthHostLeft;           BUS=0 picks EthPromiscuous when EHLOC is 0.
EthCompareHost: L_ R25-T, SH=0, :EthMatch;         SH=0 picks EthBroadcast for destination 0.
EthMatch: SINK_ R0, TASK, SH=0, :EthNotBroadcast;  SH=0 picks EthAccept when it is the host.
EthReceiveStart: SINK_ R0, TASK, EISFCT, :EthReceiveCountdown; EISFCT: hunt for a packet (7.3).
EthInputWord: MAR_ L_ EPNTR+1, EBFCT, :EthInputAdvance; EBFCT picks EthInputEnd at the end; with ECNTR 0, posts 0.
EthRandom: L_ R37, :EthRandomShift;                The clock (R37) for the random interval (7.3).
EthRandomShift: EPNTR_ LRSH1, :EthFetchLoad;
EthFetchLoad: L_ MD, EOSFCT, :EthSaveLoad;         L: ELLOC. EOSFCT here as well as at EthTransmitStart.
EthSaveLoad: ECNTR_ L, SH<0, :EthShiftLoad;        SH<0 picks EthLoadOverflow when ELLOC[0] is 1.
EthShiftLoad: R25_ LLSH1, :EthLoadOne;
EthStoreLoadAddress: MAR_ 603, :EthNewLoad;
EthNewLoad: R25_ L, TASK, :EthStoreLoad;
EthStoreLoad: MD_ R25, :EthClock;
EthClock: L_ EPNTR, :EthClockShift;
EthClockShift: EPNTR_ LRSH1, :EthByteMask;
EthByteMask: T_ 377, :EthClockByte;
EthClockByte: L_ EPNTRANDT, TASK, :EthSaveClock;
EthSaveClock: EPNTR_ L, :EthFetchInputCount;
EthFetchInputCount: MAR_ 604, :EthOldLoad;         EICLOC (604B).
EthOldLoad: T_ ECNTR, :EthInterval;                T: ELLOC as it was.
EthInterval: L_ EPNTRANDT, :EthTestInputCount;     The clock bits AND ELLOC: the interval (7.3).
EthTestInputCount: SINK_ MD, BUS=0, :EthSetCountdown; BUS=0 picks EthCountdownAlone when EICLOC is 0.
EthSetCountdown: ECNTR_ L, EPFCT, SH=0, :EthReceiveUnder; ECNTR: the countdown; SH=0 picks EthTransmit at 0.
EthCountdownFlag: EPNTR_ L, ECBFCT, :EthCountdownTick; EPNTR 177400B: a transmission waits; ECBFCT picks EthAwaitPacket.
EthTransmitReset: SINK_ R0, EPFCT, :EthTransmitStart; Resets the interface, stopping the receiver.
EthTransmitStart: SINK_ R0, EOSFCT, :EthCountWait; OBUSY: data wakeups fill the FIFO (7.3).
EthOutputCount: T_ ECNTR-1, BUS=0, :EthOutputAdvance; BUS=0 picks EthOutputEnd when ECNTR is 0.
EthOutputData: EODFCT_ MD, :EthOutputWord;         The word into the FIFO.
EthOutputWait: SINK_ R0, TASK, :EthOutputPause;
EthOutputPause: SINK_ R0, :EthOutputDone;
EthOutputDone: SINK_ R0, EBFCT, :EthOutputDispatch; EBFCT: done, a collision, or neither.
EthOutputDispatch: SINK_ R0, :EthOutputNothing;
MrtClearCursorBits: CursorBits_ L, :MemoryRefreshTask;
MrtTimerOn: R37_ L, :MrtFetchEia;                  Interval timer mode 1 or 3 (3.1, SIT).
MrtTimerOff: R37_ L, :MrtSecondRefresh;            Mode 0 or 2: off.
MrtSecondRefresh: T_ 2, :MrtRefresh2;
MrtTimerInterrupt: MAR_ 422, :MrtStopTimer;        Store ITQUAN; ITBITS is the 2nd word (2.3).
MrtCursorRow: L_ T_ CursorRow, :MrtCheckBelow;     Negative above the cursor.
MrtCursorOff: CursorBits_ L, TASK, :MrtClearCursorBits; No cursor bits.
MrtFetchCursorWord: MAR_ 430+T+1, :MrtInCursor;    Fetch CURMAP (431B) + CursorRow.
MrtAboveCursor: CursorRow_ L, L_ 0, TASK, :MrtClearCursorBits;
MrtNoMotion: L_ R37ANDNOTT, T_ R37, :MrtTickClock; L is R37[15], the timer mode's low bit (3.1, SIT).
MrtMouse1: T_ 0, :MrtFetchMouse;                   MOUSEY-1. T is the X change, L+1 the Y change.
MrtMouse2: L_ T_ 0, :MrtFetchMouse;                MOUSEY+1.
MrtMouse3: L_ T_ 177777, :MrtFetchMouse;           MOUSEX-1.
MrtMouse4: T_ 177777, :MrtFetchMouse;              MOUSEX-1, MOUSEY-1.
MrtMouse5: L_ 177777XORT, T_ 177777, :MrtFetchMouse; MOUSEX-1, MOUSEY+2 (L is 1).
MrtMouse6: L_ 1+T, T_ 1, :MrtFetchMouse;           MOUSEX+1.
MrtMouse7: T_ 1, :MrtFetchMouse;                   MOUSEX+1, MOUSEY-1.
MrtMouse8: L_ 1ANDT, T_ 1, :MrtFetchMouse;         MOUSEX+1, MOUSEY+1.
MrtMouseDispatch: SINK_ MOUSE, SINK_ 17&MOUSE, BUS, :MrtMouse; Dispatch on MOUSE (BUS[12-15], 2.1) through MrtMouse.
MrtMode3: SINK_ MD, TASK, BUS=0, :MrtSaveItquan;   Mode 3: BUS=0 picks the interrupt if spacing.
MrtMode1: L_ MD, :MrtFetchIttime;                  Mode 1: the EIA state.
MrtThirdRefresh: T_ 200, :MrtRefresh3;
MrtTickRtc: MAR_ 430, :MrtWaitRtc;                 Wrapped: RTC (430B) holds the clock's high 16 bits.
MrtInCursor: T_ CursorXComplement, :MrtStoreRow;
MrtBelowCursor: T_ 0, :MrtStoreRow;                x complement 0 skips the rest of the field (4.4).
MrtMouse: L_ T_ 177776, :MrtNoMotion;              0: no motion; 1-8 change MOUSEX/MOUSEY (5.2).
MrtTickClock: T_ 3+T+1, SH=0, :MrtMaskClock;       The clock in R37[4-13] ticks (3.1, RCLK).
MrtMaskClock: L_ 7777ANDT, :MrtTimerOn;            A carry out of R37[4] is dropped.
MrtRefresh2: MAR_ R37XORT, T_ R37, :MrtCheckClock; A second refresh cycle.
MrtCheckClock: L_ 7774ANDT, :MrtClockWrapped;      Zero when the clock bits wrapped.
MrtClockWrapped: SINK_ R0, TASK, SH=0, :MrtAfterClock;
MrtAfterClock: SINK_ R0, :MrtThirdRefresh;
MrtRefresh3: MAR_ R37XORT, :MrtCheckCursorX;       A third refresh cycle.
MrtCheckCursorX: L_ CursorXComplement, BLOCK, :MrtFourthRefresh; MRT blocks until its next wakeup.
MrtFourthRefresh: T_ 2ORT, SH=0, :MrtRefresh4;     SH=0: x is -1 or the rows are done (4.4).
MrtRefresh4: MAR_ R37XORT, :MrtCursorRow;          A fourth refresh cycle.
MrtFetchEia: MAR_ 177701, :MrtTimerMode;           Fetch EIALOC.
MrtTimerMode: L_ 2ANDT, :MrtTimerClock;            R37[14] tells mode 3 from mode 1.
MrtTimerClock: L_ T_ 7774.T, SH=0, :MrtSaveR37;    TIMEMASK 7774B: the clock bits.
MrtSaveR37: R21_ L, :MrtMode3;                     The clock bits, in CursorBits until MRT reloads it.
MrtSaveItquan: R11_ L, :MrtSecondRefresh;          ITQUAN: EIA state (1) or the clock bits (3).
MrtFetchIttime: MAR_ 526-1, :MrtSaveEia;           Fetch ITTIME (525B).
MrtSaveEia: R25_ L, :MrtCompareIttime;
MrtCompareIttime: L_ MD-T, :MrtEiaState;           Zero when the clock reaches ITTIME.
MrtEiaState: L_ R25, TASK, SH=0, :MrtSaveItquan;
MrtStopTimer: L_ R21, :MrtStoreR37;
MrtStoreR37: R37_ L, :MrtReadNww;                  Mode 0: the timer is off.
MrtReadNww: T_ NWW, :MrtStoreItquan;
MrtStoreItquan: MD_ R11, :MrtMergeItbits;
MrtMergeItbits: L_ MDORT, TASK, :MrtStoreNww;      ITBITS ORed into NWW.
MrtStoreNww: NWW_ L, :MrtSecondRefresh;
MrtWaitRtc: SINK_ R0, :MrtIncrementRtc;
MrtIncrementRtc: L_ MD+1, :MrtStoreRtcAddress;
MrtStoreRtcAddress: MAR_ 430, :MrtHoldRtc;
MrtHoldRtc: R25_ L, TASK, :MrtStoreRtc;
MrtStoreRtc: MD_ R25, :MrtThirdRefresh;
MrtCheckBelow: L_ 20-T-1, SH<0, :MrtNextRow;       Negative below the cursor's 16 rows.
MrtNextRow: L_ 2+T, SH<0, :MrtFetchCursorWord;     CursorRow+2 for the next line of the field.
MrtStoreRow: CursorRow_ L, L_ T, :MrtStoreCursorX;
MrtStoreCursorX: CursorXComplement_ L, :MrtReadCursorWord;
MrtReadCursorWord: L_ MD, TASK, :MrtStoreCursorBits;
MrtStoreCursorBits: CursorBits_ L, :MemoryRefreshTask; For the cursor task.
MrtFetchMouse: MAR_ 424, :MrtSaveYChange;          Fetch MOUSEX and MOUSEY (424B, 425B).
MrtSaveYChange: R25_ L, :MrtNewMouseX;
MrtNewMouseX: L_ MD+T, :MrtReadMouseY;
MrtReadMouseY: T_ MD, :MrtNewMouseY;
MrtNewMouseY: T_ R25+T+1, :MrtHoldMouseX;
MrtHoldMouseX: R25_ L, L_ T, :MrtStoreMouse;
MrtStoreMouse: MAR_ 424, :MrtHoldMouseY;
MrtHoldMouseY: R11_ L, :MrtStoreMouseX;
MrtStoreMouseX: MD_ R25, TASK, :MrtStoreMouseY;
MrtStoreMouseY: MD_ R11, :MrtMouse;                Back through MrtMouse, now to MrtNoMotion.
; The cursor task's second word: the shift register takes the bits, and the task goes back to its start.
LoadCursorBits: CSR_ CursorBits, :CursorTask;
ParStoreNww: NWW_ L, :ParityTask;                  After TASK; PART resumes at ParityTask.
EmuBootClearR37: L_ 0, :EmuBootR37;
ParInterrupt: L_ NWWORT, TASK, :ParStoreNww;       NWW[15]: interrupt channel 15 (5.5).
ParSaveDcbr: L_ DCBR, :ParAddressSave;
ParSaveKnmar: L_ KNMAR, :ParAddressSave;
ParSaveDwa: L_ DWA, :ParAddressSave;
ParSaveCba: L_ CBA, :ParAddressSave;
ParSavePc: L_ PC, :ParAddressSave;
ParSaveSad: L_ SAD, :ParAddressSave;
EmuBootR37: R37_ L, :EmuBootDastart;
EmuStoreTask: SAD_ L, TASK, :EmuStore;
EmuCountSkip: MD_ SAD, :EmuSkip;
EmuEtherHost: MAR_ 610, :EmuEtherHostTask;         EHLOC (610B) gets 377B.
EmuSetPc: PC_ L, :EmuStart;
EmuEtherType: MAR_ 2, :EmuEtherBreath;             Location 2: 602B for Breath-of-Life (3.3).
EmuEtherWait: MAR_ 600, :EmuEtherMask;
EmuBootLink: L_ 1, :EmuBootPageZero;               1B and 2B: DCB link and status 1; 1B is JMP 1.
EmuBootCommand: L_ 44000, :EmuBootPageZero;        3B: DCB+2, the command.
EmuBootHeader: L_ 402, :EmuBootPageZero;           4B: DCB+3, the header to 402B.
EmuBootLabel: L_ 402, :EmuBootPageZero;            5B: DCB+4, the label to 402B (3.3).
EmuBootData: L_ 1, :EmuBootPageZero;               6B: DCB+5, the data to 1B (3.3).
EmuBootInputCount: L_ 377+1, :EmuBootPageOne;      EICLOC (604B): 400B words (7.1).
EmuBootInputPointer: L_ 1, :EmuBootPageOne;        EIPLOC (605B): to 1B.
EmuBootDisplayOff: MAR_ 420, :EmuBootClearR37;     DASTART (420B).
EmuEtherBoot: L_ 3, :EmuEtherHost;                 PC 3 after a good packet (3.3).
EmuDiskBoot: SAD_ L, L_ 0+1, :EmuDiskBootAddress;  The keys down, as a disk address (3.3).
EmuBootDastart: MD_ 0, :EmuBootKeyboard;           DASTART 0: the display off (3.3).
EmuBootKeyboard: MAR_ 177034, :EmuBootDisable;     KBDAD (177034B).
EmuBootDisable: L_ 100000, :EmuBootNww;
EmuBootNww: NWW_ L, T_ 0-1, :EmuBootKeys;          Interrupts off (3.3).
EmuBootKeys: L_ MDXORT, BUSODD, :EmuBootDcbAddress; BUSODD (KBDAD[15] 1, <BS> up) picks EmuDiskBoot.
EmuBootDcbAddress: MAR_ 12, :EmuEtherBoot;        12B: DCB+9, the disk address (6.0).
EmuDiskBootAddress: MD_ SAD, :EmuDiskBootStart;
EmuDiskBootStart: MAR_ 521, :EmuStoreTask;         KBLK (521B) gets 1: the DCB. PC is 1.
EmuEtherHostTask: SINK_ R0, TASK, :EmuEtherHostStore;
EmuEtherHostStore: MD_ 377, :EmuEtherPost;
EmuEtherPost: MAR_ 600, :EmuEtherStart;            EPLOC (600B).
EmuEtherStart: SINK_ 2, STARTF, :EmuEtherClearPost; STARTF 2: an input command (7.1).
EmuEtherClearPost: MD_ 0, :EmuEtherWait;
EmuEtherMask: T_ 377, :EmuEtherStatus;
EmuEtherStatus: L_ MDXORT, TASK, BUS=0, :EmuEtherSaveStatus; BUS=0 (EPLOC 0) picks EmuEtherWait.
EmuEtherSaveStatus: SAD_ L, :EmuEtherType;         0 for good input: status 0, then 377B (7.1).
EmuEtherBreath: T_ 177175, :EmuEtherTypeCheck;
EmuEtherTypeCheck: T_ MD+T+1, :EmuEtherResult;
EmuEtherResult: L_ SADORT, :EmuEtherCheck;
EmuEtherCheck: SINK_ R0, SH=0, :EmuEtherBoot;      SH=0 (both 0) picks EmuSetPc; else listen again.
EmuBootPageZero: T_ 1, :EmuBootAddress;            The word goes to SAD+1.
EmuBootPageOne: T_ 576, :EmuBootAddress;           The word goes to SAD+576B: 604B, 605B.
EmuBootAddress: MAR_ SAD+T, IR_ T_ SAD, :EmuBootValue; IR: the step, for EmuBootDispatch.
EmuBootValue: PC_ L, L_ 0+T+1, :EmuBootStore;
EmuBootStore: MD_ PC, :EmuBootDispatch;            Location 0 gets PC (3.3); then each table word.
EmuBootDispatch: SINK_ DISP, TASK, BUS, :EmuBootNextStep; BUS: the step in IR picks the table word.
EmuBootNextStep: SAD_ L, :EmuBootLink;
EmuCheckInterrupts: L_ NWW, BUS=0, :EmuNextPc;     BUS=0 picks EmuNoInterrupt when NWW is 0.
EmuNwwNonzero: PC_ L, L_ T, :EmuInterrupt;   L: the instruction's address, for EmuInterrupt.
EmuNoInterrupt: PC_ L, :EmuFetch;
EmuSwap: R0_ LLCY8, DNS, :EmuStart;                S: bytes swapped. DNS: CARRY, SKIP, the store (3.4).
EmuRightShift: R0_ LRSH1, DNS, :EmuStart;          R: rotate right 1 through CARRY (3.1).
EmuLeftShift: R0_ LLSH1, DNS, :EmuStart;           L: rotate left 1 through CARRY (3.1).
EmuNoShift: R0_ L, DNS, :EmuStart;                 No shift.
EmuInterrupt: MAR_ 452, :EmuInterruptEntry;        WW (452B), then ACTIVE (453B) (3.2).
EmuFetch: L_ T_ IR_ MD, :EmuDispatch;              IR_ dispatches on IR[0] and IR[5-7] (3.4).
EmuSavePc: MAR_ 500, :EmuFirstChannel;             PCLOC (500B).
EmuUpdateWw: MAR_ 452, :EmuNewNww;                 WW (452B) gets the channels still waiting.
EmuPageZero: T_ 0, :EmuDirect;                     X = 0: page 0 (3.1).
EmuPcRelative: T_ PC-1, :EmuDirect;                X = 1: PC is already one past the instruction.
EmuBaseAc2: T_ AC2, :EmuDirect;                    X = 2.
EmuBaseAc3: T_ R0, :EmuDirect;                     X = 3: R0 is AC3.
EmuIndirectPageZero: T_ 0, :EmuDirect;             I = 1: ACSOURCE turns :EmuDirect into EmuIndirect.
EmuIndirectPcRelative: T_ PC-1, :EmuDirect;
EmuIndirectBaseAc2: T_ AC2, :EmuDirect;
EmuIndirectBaseAc3: T_ R0, :EmuDirect;
EmuCom: L_ 0-T-1, TASK, :EmuSwap;                  IR[0] = 1: the A group's ALU function (3.1).
EmuNeg: L_ 0-T, TASK, :EmuSwap;
EmuMov: L_ 0+T, TASK, :EmuSwap;
EmuInc: L_ 0+T+1, TASK, :EmuSwap;
EmuAdc: L_ ACDEST-T-1, TASK, :EmuSwap;             ACDEST: the destination AC.
EmuSub: L_ ACDEST-T, TASK, :EmuSwap;
EmuAdd: L_ ACDEST+T, TASK, :EmuSwap;
EmuAnd: L_ ACDESTANDT, TASK, :EmuSwap;
EmuJmp: L_ SAD, TASK, :EmuSetPc;
EmuJsr: T_ SAD, :EmuJsrReturn;
EmuIsz: MAR_ SAD, :EmuIszStep;
EmuDsz: MAR_ SAD, :EmuDszStep;
EmuLda: MAR_ SAD, :EmuLoadWait;
EmuSta: MAR_ SAD, :EmuStaWord;
EmuConvert: MAR_ XREG+1, :EmuConvertDbaMask;       CONVERT (3.1): XREG is AC2+DISP, SAD is NWRDS (word 0).
EmuInterruptEntry: PC_ L, IR_ 0, :EmuInterruptNww; L: the PC to resume. IR_ 0 clears SKIP (3.4).
EmuVector: MAR_ 500+T+1, :EmuChannelBit;           INTVEC (501B on), channel 15 first (3.2).
EmuNextChannel: L_ 0+T+1, TASK, :EmuChannelIndex;
EmuBriPc: L_ MD, :EmuInterrupt;                    L: the PC saved in PCLOC.
EmuEirPc: L_ PC, :EmuInterrupt;
EmuDisableNww: L_ NWWORT, TASK, :EmuSetNww;
EmuDirsSkip: PC_ L, :EmuDisableNww;
EmuNextPc: L_ 0+T+1, SH<0, :EmuNwwNonzero;   SH<0 (NWW[0]: interrupts off) picks EmuFetch.
EmuConvertDestination: L_ AC0, :EmuConvertLine;
EmuCycleStore: L_ XREG, TASK, :EmuLoadStore;       CYCLE: the result into AC0 (ACDEST).
EmuRamCycleReturn: T_ PC, SWMODE, BUS, :EmuNovem;  SAD 1: BUS (PC's low 10 bits) picks the RAM or ROM1 word.
EmuBitBltRotated: T_ R36, :EmuBitBltNextSourceAddress; SAD 2's return.
EmuBitBltWordOffset: T_ XREG, :EmuBitBltAddWord;   SAD 3's return.
EmuBitBltWordCount: L_ XREG, :EmuBitBltSaveWordCount; SAD 4's return: the other words, less 1.
EmuConvertCycled: MAR_ R35, :EmuConvertSplit;      SAD 5: XREG holds the rotated row word.
EmuBlockData: XREG_ L, L_ T, :EmuBlockCountStore;
EmuPcCheck: T_ 777, :EmuPcCheckSum;                PC CALL's return (9.2.1).
EmuPcCallSetPc: PC_ L, :EmuPcCheck;                PC-1 for an interrupted BLT or BLKS, PC+1 for DIV.
EmuBlockLoop: SINK_ R0, :EmuDir;
EmuDispatch: T_ ACSOURCE, :EmuPageZero;            ACSOURCE ORs IR[5] (M, J), 3-SH (A) or S codes (3.4).
EmuIndirectSave: XREG_ L, :EmuIndirectAddress;
EmuIndirectAddress: L_ MD, TASK, IDISP, :EmuEffectiveAddress; IDISP picks the function.
EmuEnableMask: T_ 77777, :EmuEnable;
EmuEnable: L_ NWWANDT, SH<0, :EmuEnableStore;      SH<0 (EIR's L) picks EmuEirPc.
EmuEnableStore: NWW_ L, :EmuBriPc;                 Then the interrupt check, which ORs WW in.
EmuDirsTest: L_ NWWANDT, :EmuDirsNext;
EmuDirsNext: L_ PC+1, SH=0, :EmuDir;               SH=0 (interrupts were on) picks EmuDirsSkip.
EmuSitOr: L_ R37ORT, TASK, :EmuSitStore;
EmuSitStore: R37_ L, :EmuStart;
EmuJsrReturn: L_ PC, :EmuJsrLink;
EmuJsrLink: R0_ L, L_ T, TASK, :EmuSetPc;          AC3 (R0) gets the return address.
EmuEffectiveAddress: SAD_ L, :EmuJmp;              SAD: the effective address.
EmuJsriiIr: IR_ 4000, :EmuJsriiPointer;            IR 4000B: a JSR with DISP 0 for EmuIndirect.
EmuJsriiPointer: T_ MD, :EmuIndirect;
EmuTrapIr: T_ IR_ 37, :EmuTrapPc;                  IR 37B: DISP 37B and, for IDISP, a JMP.
EmuTrapPc: MD_ PC, :EmuTrapOp;
EmuTrapOp: T_ XREG.T, :EmuTrapVector;              The instruction's bits 3-7, from XREG.
EmuTrapVector: T_ 470+T+1, :EmuIndirect;           EmuIndirect fetches TRAPVEC (530B) + OP.
EmuNoparLimit: T_ 27, :EmuNoparCompare;
EmuNoparTask: SINK_ R0, :EmuDir;
EmuNoparTrap: SINK_ R0, :EmuTrap1;                 A ROM trap: no SWMODE (8.6).
EmuNoparCompare: L_ DISP-T, :EmuNoparCheck;
EmuNoparCheck: SINK_ R0, ALUCY, :EmuNoparDispatch; ALUCY picks EmuNoparTrap for DISP 27B and up.
EmuNoparDispatch: SINK_ DISP, SINK_ 37&DISP, TASK, BUS, :EmuNoparTask; BUS: DISP picks the instruction, 61000B+DISP.
EmuStaWord: L_ ACDEST, :EmuStoreTask;
EmuDszStep: T_ 177777, :EmuCountWord;
EmuIszStep: T_ 1, :EmuCountWord;
EmuStore: MD_ SAD, :EmuStart;
EmuLoadWait: SINK_ R0, :EmuLoadWord;
EmuLoadWord: L_ MD, TASK, :EmuLoadStore;
EmuLoadStore: R0_ L, ACDEST, :EmuStart;            ACDEST: the destination AC (3.4).
EmuCountWord: L_ MD+T, :EmuCountAddress;
EmuCountAddress: MAR_ SAD, SH=0, :EmuCountResult;  SH=0 picks EmuCountSkip when the result is 0.
EmuCountResult: SAD_ L, :EmuStoreTask;
EmuSkip: L_ PC+1, TASK, :EmuSkipPc;
EmuSkipPc: PC_ L, :EmuStart;
EmuDivCheck: L_ AC0-T, :EmuDivOverflow;
EmuDivStep: L_ AC0, :EmuDivTop;
EmuDivNoSkip: SINK_ R0, :EmuPcCheck;               Overflow: no skip; PC CALL's return.
EmuDivNextStep: L_ AC0, :EmuDivTop;
EmuDivSkip: L_ PC+1, TASK, :EmuPcCallSetPc;        Success skips (3.1).
EmuDivShiftAc1: AC1_ LLSH1, L_ T, :EmuDivDivisor;
EmuDivShiftOne: AC1_ LLSH1, L_ 0+T+1, :EmuDivDivisor; L 1: AC0's top bit was set.
EmuDivMust: T_ AC1, :EmuDivQuotientBit;            The 17-bit AC0 is at least AC2: subtract.
EmuDivTry: SINK_ R0, ALUCY, :EmuDivNoBit;          ALUCY (AC0 >= AC2) picks EmuDivQuotientBit.
EmuDivLoop: L_ SAD, TASK, BUS=0, :EmuDivNextCount; BUS=0 (16 passes) picks EmuDivSkip.
EmuDivQuotientBit: AC0_ L, L_ 0+T+1, :EmuDivStoreQuotient; AC0 less AC2; AC1 gains a 1.
EmuDivOverflow: SAD_ L, L_ 0+1, TASK, ALUCY, :EmuDivCount; ALUCY (AC0 >= AC2) picks EmuDivNoSkip.
EmuDivCount: SAD_ LLSH1, :EmuDivStep;              SAD: a bit shifted left from 2; 0 at the 16th pass's end.
EmuDivTop: T_ AC1, SH<0, :EmuDivShift;             SH<0 (AC0[0] set) picks EmuDivShiftOne.
EmuDivShift: AC0_ LMLSH1, L_ 0+T, T_ 0, :EmuDivShiftAc1; AC0 left 1, AC1[0] in (MAGIC).
EmuDivDivisor: T_ AC2, SH=0, :EmuDivSubtract;      SH=0 picks EmuDivTry when that bit was clear.
EmuDivSubtract: L_ AC0-T, :EmuDivMust;
EmuDivNoBit: T_ AC1, :EmuDivLoop;
EmuDivStoreQuotient: AC1_ L, :EmuDivLoop;
EmuDivNextCount: SAD_ LLSH1, :EmuDivNextStep;
EmuMulSetup: XREG_ L, L_ 0, :EmuMulCount;          XREG: AC2-1, so XREG+T+1 adds AC2.
EmuMulCount: L_ 177770+1, TASK, :EmuMulSaveCount;  SAD counts 8 passes of 2 bits up from -7.
EmuMulByZero: T_ AC0, :EmuMulByZeroAc0;
EmuMulBit: L_ AC1, BUSODD, :EmuMulHigh;            BUSODD picks EmuMulAdd when AC1[15] is 1.
EmuMulDone: SINK_ R0, :EmuPcCheck;                 PC CALL's return (9.2.1).
EmuMulShift: AC1_ LMRSH1, L_ T, T_ 0, :EmuMulShiftHigh; AC1 right 1, T's bit 15 in (MAGIC).
EmuMulAdd: L_ T_ XREG+T+1, :EmuMulAddCarry;        AC0 plus AC2.
EmuMulShiftHigh: AC0_ LMRSH1, :EmuMulBit2;         AC0 right 1, T's bit 15 (the carry) in.
EmuMulCarry: T_ 1, :EmuMulShiftHigh;
EmuMulShift2: AC1_ LMRSH1, L_ T, T_ 0, :EmuMulShiftHigh2;
EmuMulAdd2: L_ T_ XREG+T+1, :EmuMulAddCarry2;
EmuMulShiftHigh2: AC0_ LMRSH1, :EmuMulNext;
EmuMulCarry2: T_ 1, :EmuMulShiftHigh2;
EmuMulSaveCount: SAD_ L, :EmuMulBit;
EmuMulHigh: T_ AC0, :EmuMulShift;
EmuMulAddCarry: L_ AC1, ALUCY, :EmuMulShift;       ALUCY picks EmuMulCarry when the add carried.
EmuMulBit2: L_ AC1, BUSODD, :EmuMulHigh2;          The second bit of the pass, the same way.
EmuMulHigh2: T_ AC0, :EmuMulShift2;
EmuMulAddCarry2: L_ AC1, ALUCY, :EmuMulShift2;     ALUCY picks EmuMulCarry2.
EmuMulNext: L_ SAD+1, TASK, BUS=0, :EmuMulSaveNext; BUS=0 (SAD 0: the 8th pass) picks EmuMulDone.
EmuMulSaveNext: SAD_ L, :EmuMulBit;
EmuMulByZeroAc0: AC0_ L, L_ T, TASK, :EmuMulByZeroAc1; AC0 0; AC1 the old AC0.
EmuMulByZeroAc1: AC1_ L, :EmuMulDone;
EmuCycleCount: XREG_ L, L_ 0, :EmuCycleStart;      XREG: the count.
EmuCycleAc1Count: T_ AC1, :EmuCycleAc1Bits;        IR[12-15] 0: AC1[12-15] instead.
EmuCycleWord: T_ AC0, :EmuCycleCount;
EmuCycleRight1: L_ T_ XREG, TASK, :EmuCycleBy17;   Then right 1 more.
EmuCycleAc1Bits: L_ 17ANDT, :EmuCycleWord;
EmuCycleRight2: L_ T_ XREG, TASK, :EmuCycleBy16;
EmuCycleStart: SAD_ L, L_ 0+T, :EmuCycleDispatch;  SAD: the return (CYCLE 0, RAMCYCX 1); L and T: the word.
EmuCycleRight3: L_ T_ XREG, TASK, :EmuCycleBy15;
EmuCycleDispatch: SINK_ XREG, BUS, :EmuCycleTask;  BUS: the count picks EmuCycleBy0-17.
EmuCycleLeft1: L_ T_ XREG, TASK, :EmuCycleBy1;     Then left 1 more.
EmuCycleTask: SINK_ R0, TASK, :EmuCycleBy0;
EmuCycleLeft2: L_ T_ XREG, TASK, :EmuCycleBy2;
EmuCycleReturn: SINK_ SAD, TASK, BUS, :EmuCycleReturnTask; BUS: SAD picks the caller's word, 600B+SAD (9.2.1).
EmuCycleLeft3: L_ T_ XREG, TASK, :EmuCycleBy3;
EmuCycleReturnTask: SINK_ R0, :EmuCycleStore;
EmuConvertDbaMask: T_ 17, :EmuConvertDbaBits;      Word 1 is DBA.
EmuConvertSkipLine: T_ SAD, :EmuConvertNextLine;   Each skipped line adds NWRDS.
EmuConvertMask: T_ 460, :EmuConvertFetchMask;      MASKTAB (460B).
EmuConvertHigh: L_ XREGANDNOTT, :EmuConvertMerge;  L: the rest, for the next word.
EmuConvertStoreNext: MD_ XREG, :EmuConvertRow;     The next word; after a mask of 0, the word itself.
EmuConvertRowCount: R10_ L, :EmuConvertLineWords;
EmuConvertDone: L_ AC1-1, :EmuConvertRestoreDba;
EmuConvertDbaBits: L_ MDANDT, :EmuConvertPointer;
EmuConvertPointer: MAR_ T_ R0, :EmuConvertStoreDba; AC3: FONTBASE plus the character code.
EmuConvertStoreDba: AC1_ L, :EmuConvertXw;         AC1: DBA AND 17B.
EmuConvertXw: L_ MD+T, TASK, :EmuConvertStoreXw;   The self-relative pointer: the address of word XW.
EmuConvertStoreXw: R0_ L, :EmuConvertHeight;       AC3: the address of XW.
EmuConvertHeight: MAR_ R0+1, :EmuConvertHdMask;    XW+1: HD in the left byte, XH in the right.
EmuConvertHdMask: T_ 177400, :EmuConvertHd;
EmuConvertHd: L_ MDANDT, IR_ MD, :EmuConvertStoreHd; IR: DISP gives XH; IR_'s OR can't change 577B (3.4).
EmuConvertStoreHd: R10_ LLCY8, :EmuConvertDestination; R10: HD, the scan lines to skip.
EmuConvertNextLine: L_ R35+T, :EmuConvertLine;
EmuConvertLine: R35_ L, :EmuConvertSkipCount;      R35: the line above the next row's, AC0 first.
EmuConvertSkipCount: L_ R10-1, TASK, BUS=0, :EmuConvertSkipStore; BUS=0 (R10 0) picks EmuConvertMask.
EmuConvertSkipStore: R10_ L, :EmuConvertSkipLine;
EmuConvertFetchMask: MAR_ AC1+T, T_ AC1, :EmuConvertRows; MASKTAB plus DBA AND 17B.
EmuConvertNextWord: MAR_ R35+1, :EmuConvertHighBits;
EmuConvertRow: L_ T_ R10-1, BUS=0, :EmuConvertFetchRow; BUS=0 (no rows left) picks EmuConvertDone.
EmuConvertRows: L_ DISP, :EmuConvertStoreRows;
EmuConvertStoreRows: R10_ L, :EmuConvertMaskWord;  R10: XH, the rows left.
EmuConvertMaskWord: L_ MD, :EmuConvertStoreMask;
EmuConvertStoreMask: R36_ L, L_ 0+T+1, TASK, :EmuConvertRotation; R36: the mask; L: DBA AND 17B, plus 1.
EmuConvertRotation: AC1_ L, :EmuConvertReturnIndex; AC1: the rotation left, DBA AND 17B plus 1.
EmuConvertReturnIndex: L_ 5, :EmuConvertWords;
EmuConvertWords: IR_ SAD, TASK, :EmuConvertSetReturn; IR: NWRDS (under 128) for DISP; IR_'s OR can't change 777B.
EmuConvertSetReturn: SAD_ L, :EmuConvertRow;       SAD 5: the cycle returns to EmuConvertCycled (9.2.1).
EmuConvertFetchRow: MAR_ R0-T-1, :EmuConvertRowCount; XW-R10: the rows top first; XW itself after the last.
EmuConvertLineWords: T_ DISP, :EmuConvertLineAdvance;
EmuConvertLineAdvance: L_ R35+T, :EmuConvertRowWord;
EmuConvertRowWord: T_ MD, :EmuConvertCycle;
EmuConvertCycle: SINK_ AC1, BUS, :EmuConvertNextDestination; BUS: AC1 picks EmuCycleBy1-17; 20B lands on EmuCycleBy0.
EmuConvertNextDestination: R35_ L, L_ T, TASK, :EmuCycleBy0; R35: the next line; L and T: the row word.
EmuConvertSplit: T_ R36, BUS=0, :EmuConvertLow;    BUS=0 (mask 0) picks EmuConvertStoreNext.
EmuConvertLow: T_ XREG.T, :EmuConvertHigh;         T: the rotated bits under the mask, for this word.
EmuConvertMerge: T_ MDORT, :EmuConvertSaveHigh;    ORed into the destination word.
EmuConvertSaveHigh: XREG_ L, L_ T, :EmuConvertHold;
EmuConvertHold: R25_ L, :EmuConvertWrite;
EmuConvertWrite: MAR_ R35, :EmuConvertCheckHigh;
EmuConvertCheckHigh: SINK_ XREG, TASK, BUS=0, :EmuConvertStore; BUS=0 (nothing for the next word) picks EmuConvertRow.
EmuConvertStore: MD_ R25, :EmuConvertNextWord;
EmuConvertHighBits: T_ XREG, :EmuConvertMergeNext;
EmuConvertMergeNext: L_ MDORT, :EmuConvertWriteNext;
EmuConvertWriteNext: MAR_ R35+1, :EmuConvertSaveNext;
EmuConvertSaveNext: XREG_ L, TASK, :EmuConvertStoreNext;
EmuConvertRestoreDba: AC1_ L, :EmuConvertShiftIr;  AC1: DBA AND 17B again.
EmuConvertShiftIr: IR_ 14023, :EmuConvertWidthWord; IR 14023B: shift right into AC3, carry 0, SNC.
EmuConvertWidthWord: L_ MD, TASK, :EmuRightShift;  Word XW over 2 into AC3; its low bit 1 (a width) skips.
EmuRclkLow: L_ R37, :EmuRclkAc1;
EmuRclkAc1: AC1_ L, :EmuLoadWord;                  AC1: R37.
EmuSioMask: T_ 77777, :EmuSioHost;
EmuSioHost: L_ RSNFANDT, :EmuSetAc0;               RSNF: the host address in bits 8-15; bit 0 cleared.
EmuSetAc0: AC0_ L, TASK, :EmuPcCheckEnd;
EmuVersValue: L_ 3+T, :EmuSetAc0;                  30003B: an Alto II with XM, version 3.
EmuBltSource: AC0_ L, :EmuBltWord;
EmuBlockPending: SINK_ DISP, SINK_ 7&DISP, BUS, :EmuPcCallSetPc;
EmuBlockNext: SINK_ DISP, SINK_ 7&DISP, BUS, :EmuBlockLoop; BUS: DISP picks BLT or BLKS again.
EmuBltWord: L_ MD, :EmuBlockCount;
EmuBlockCount: T_ R0+1, BUS=0, :EmuBlockAddress;   BUS=0 (AC3 0) picks EmuPcCheck: done.
EmuBlockAddress: MAR_ AC1+T, :EmuBlockData;        AC1+AC3+1 (3.1).
EmuBlockCountStore: R0_ L, TASK, :EmuBlockStore;   AC3 counts up to 0.
EmuBlockStore: MD_ XREG, :EmuBlockNww;
EmuBlockNww: L_ NWW, BUS=0, :EmuBlockBackUp;       BUS=0 picks EmuBlockNext when NWW is 0.
EmuBlockBackUp: L_ PC-1, SH<0, :EmuBlockPending;   SH<0 (interrupts off) picks EmuBlockLoop.
EmuPcCheckSum: L_ PC+T+1, :EmuPcCheckLow;          Carries when PC is 177000B or above.
EmuPcCheckLow: L_ PCANDT, TASK, ALUCY, :EmuPcCheckEnd; ALUCY (EmuPcCheckSum's carry) picks EmuPcCallJump.
EmuPcCheckEnd: XREG_ L, :EmuStart;
EmuNovem: SINK_ R0, :EmulatorTask;                 NOVEM (0) ORed with the BUS, in SWMODE's bank (8.4).
EmuRdramData: L_ 177777, TASK, :EmuLoadStore;      The halfword ANDs onto this bus (8.5).
EmuWrtramHigh: L_ AC0, WRTRAM, :EmuWrtramLow;      M: AC0, the high half (8.5).
EmuWrtramLow: L_ R0, :EmuPcCheck;                  AC3, the low half.
EmuDreadWait: SINK_ R0, :EmuDreadFirst;
EmuDreadFirst: L_ MD, :EmuDreadSecond;
EmuDreadSecond: T_ MD, :EmuDreadAc0;               AC3 XOR 1 (2.3).
EmuDreadAc0: AC0_ L, L_ T, TASK, :EmuDreadAc1;
EmuDreadAc1: AC1_ L, :EmuStart;
EmuDwriteWait: SINK_ R0, :EmuDwriteFirst;
EmuDwriteFirst: MD_ AC0, TASK, :EmuDwriteSecond;
EmuDwriteSecond: MD_ AC1, :EmuStart;
EmuDexchWait: SINK_ R0, :EmuDexchFirst;
EmuDexchFirst: MD_ AC0, :EmuDexchSecond;
EmuDexchSecond: MD_ AC1, :EmuDreadFirst;           Then DREAD's end loads AC0 and AC1 from MD.
EmuDiagnose1Wait: SINK_ R0, :EmuDiagnose1Store;
EmuDiagnose1Store: MD_ AC2, :EmuDwrite;
EmuDiagnose2Ac0: T_ AC0, :EmuDiagnose2Xor;
EmuDiagnose2Xor: L_ AC1XORT, :EmuDiagnose2First;
EmuDiagnose2First: MD_ AC0, :EmuDiagnose2Again;
EmuDiagnose2Again: MAR_ R0, :EmuDiagnose2Ac0Store;
EmuDiagnose2Ac0Store: AC0_ L, TASK, :EmuDiagnose2Second;
EmuDiagnose2Second: MD_ AC0, :EmuStart;            AC0 XOR AC1, to the same word.
EmuInterruptNww: T_ NWW, :EmuWaiting;
EmuWaiting: T_ MDORT, :EmuActiveWaiting;           WW OR NWW.
EmuActiveWaiting: L_ MDANDT, :EmuSaveActive;       ACTIVE AND the waiting channels.
EmuSaveActive: SAD_ L, L_ T, SH=0, :EmuMergeWaiting; SH=0 picks EmuUpdateWw when none is active.
EmuMergeWaiting: NWW_ L, L_ 0+1, :EmuSavePc;
EmuNewNww: L_ SAD, :EmuStoreWw;
EmuStoreWw: MD_ NWW, TASK, :EmuSetNww;
EmuSetNww: NWW_ L, :EmuStart;
EmuFirstChannel: XREG_ L, L_ 0, :EmuStorePc;       XREG: the channel's bit, from channel 15 (bit 15) down.
EmuStorePc: MD_ PC, TASK, :EmuChannelIndex;
EmuChannelIndex: PC_ L, :EmuActiveBits;            PC counts the channels passed.
EmuActiveBits: T_ SAD, :EmuTestChannel;
EmuTestChannel: L_ XREGANDT, T_ XREG, :EmuChannelResult;
EmuChannelResult: L_ T, T_ PC, SH=0, :EmuShiftChannel; SH=0 picks EmuNextChannel unless active and waiting.
EmuShiftChannel: XREG_ LLSH1, :EmuVector;
EmuChannelBit: XREG_ L, :EmuClearChannel;
EmuClearChannel: T_ XREG, :EmuClearWaiting;
EmuClearWaiting: L_ NWWXORT, :EmuVectorWord;
EmuVectorWord: T_ MD, :EmuStoreWaiting;
EmuStoreWaiting: NWW_ L, L_ T, :EmuJumpVector;
EmuJumpVector: PC_ L, L_ T_ 0+1, TASK, :EmuDisable;
EmuDisable: SAD_ LMRSH1, :EmuUpdateWw;             MAGIC shifts T's 1 in: 100000B, interrupts off.
EmuBitBltRamCheck: SINK_ S0, BUSODD, :EmuBitBltFetchSize; BUSODD (M undriven, reading 1s: no RAM) picks EmuBitBltNoRam.
EmuBitBltFetchDest: L_ T_ 4, :EmuBitBltFetch;      Words 4 and 5: DLX and DTY.
EmuBitBltDone: AC1_ L, :EmuPcCheck;                AC1 gets L (0 when finished, DH-AC1 if negative); PC CALL's return.
EmuBitBltFetch: MAR_ AC2+T, :EmuBitBltFetchDispatch; T and M: the pair's first word number; MD then gives T+1.
EmuBitBltNoRam: SINK_ R0, TASK, :EmuNoparTrap;     No RAM: BITBLT traps like an unused opcode (3.1).
EmuBitBltFetchSize: L_ T_ 6, :EmuBitBltFetch;      Words 6 and 7: DW and DH.
EmuBitBltSaveWidth: XREG_ L, L_ T, TASK, :EmuBitBltHeight; XREG: DW.
EmuBitBltHeight: S1_ M, :EmuBitBltLinesDone;       S1: DH.
EmuBitBltLinesDone: T_ AC1, :EmuBitBltLinesLeft;   AC1: the lines done (0, or as an interrupt left it).
EmuBitBltLinesLeft: L_ S1-T, :EmuBitBltStoreLinesLeft;
EmuBitBltStoreLinesLeft: S1_ M, TASK, SH<0, :EmuBitBltCheckLines; S1: DH-AC1, the lines left; SH<0 picks EmuBitBltDone.
EmuBitBltCheckLines: SINK_ R0, :EmuBitBltFetchDest;
EmuBitBltSaveDlx: R36_ L, L_ T, TASK, :EmuBitBltSaveDty; R36: DLX.
EmuBitBltSaveDty: R10_ L, :EmuBitBltFetchSource;   R10: DTY.
EmuBitBltFetchSource: L_ T_ 12, :EmuBitBltFetch;   Words 10 and 11 (12B, 13B): SLX and STY.
EmuBitBltSaveSlx: S3_ M, L_ T, TASK, :EmuBitBltSaveSty; S3: SLX.
EmuBitBltSaveSty: S4_ M, :EmuBitBltCompareX;       S4: STY.
EmuBitBltFetchDispatch: SINK_ S0, BUS, :EmuBitBltPairFirst; BUS: M, the word number, picks the pair's handler.
EmuBitBltCompareX: T_ R36, :EmuBitBltSourceLeft;
EmuBitBltPairFirst: L_ MD, :EmuBitBltPairFirst;
EmuBitBltSourceLeft: L_ S3-T-1, :EmuBitBltSkewDifference;
EmuBitBltLeftToRight: AC0_ L, L_ 0+1, TASK, :EmuBitBltDirection; AC0: the skew; S7 1: words go left to right.
EmuBitBltRightToLeft: AC0_ L, L_ 0-1, TASK, :EmuBitBltDirection; S7 -1: right to left, safe for a block moving right.
EmuBitBltDestWords: T_ MD, :EmuBitBltSaveDlx;
EmuBitBltSkewDifference: T_ S0+1, SH<0, :EmuBitBltSkew; T: SLX-DLX; SH<0 (SLX <= DLX) picks EmuBitBltRightToLeft.
EmuBitBltSizeWords: T_ MD, :EmuBitBltSaveWidth;    T: DH.
EmuBitBltSkew: L_ 17.T, :EmuBitBltLeftToRight;     The skew: (SLX-DLX) AND 17B.
EmuBitBltDirection: S7_ M, :EmuBitBltLeftEdge;     S7: the direction.
EmuBitBltLeftEdge: T_ R36, :EmuBitBltLeftBit;
EmuBitBltSourceWords: T_ MD, :EmuBitBltSaveSlx;
EmuBitBltLeftBit: T_ 17.T, :EmuBitBltLeftMask;
EmuBitBltFromRight: T_ XREG-1, :EmuBitBltSourceRight; Right to left: start at the right edge.
EmuBitBltFirstBits: T_ R35+1, :EmuBitBltOtherBits; T: the first word's bits.
EmuBitBltRightBit: T_ 17.T, :EmuBitBltRightMask;
EmuBitBltNothing: L_ 0, TASK, :EmuBitBltDone;      DW <= 0: nothing to do (3.1).
EmuBitBltLeftMask: MAR_ 500-T-1, :EmuBitBltLeftBits; MASKTAB+15-n (n: DLX AND 17B): bits n-15.
EmuBitBltLeftBits: L_ 17-T, :EmuBitBltSaveLeftBits;
EmuBitBltSaveLeftBits: R35_ L, :EmuBitBltLeftMaskWord; R35: the left word's bits less 1.
EmuBitBltLeftMaskWord: L_ MD, TASK, :EmuBitBltSaveLeftMask;
EmuBitBltSaveLeftMask: R0_ L, :EmuBitBltCheckWidth; AC3: the left edge's mask.
EmuBitBltCheckWidth: L_ XREG-1, :EmuBitBltWidth;
EmuBitBltWidth: T_ S0-1, SH<0, :EmuBitBltRightEdge; SH<0 (DW <= 0) picks EmuBitBltNothing.
EmuBitBltRightEdge: T_ R36+T+1, :EmuBitBltRightBit; T: DLX+DW-1, the right edge.
EmuBitBltRightMask: MAR_ 477-T-1, :EmuBitBltRightComplement; MASKTAB+14-n (n: the edge AND 17B; 457B, 0, for 15).
EmuBitBltRightComplement: T_ 177777, :EmuBitBltCheckDirection;
EmuBitBltCheckDirection: L_ S7-1, :EmuBitBltRightMaskWord;
EmuBitBltRightMaskWord: L_ MDXORT, TASK, SH=0, :EmuBitBltSaveRightMask; Bits 0-n; SH=0 (S7 1) picks EmuBitBltFirstBits.
EmuBitBltSaveRightMask: S11_ M, :EmuBitBltFromRight; S11: the right edge's mask.
EmuBitBltSourceRight: L_ S3+T, :EmuBitBltSaveSourceRight;
EmuBitBltSaveSourceRight: S3_ M, :EmuBitBltDestRight; S3: SLX+DW-1.
EmuBitBltDestRight: L_ R36+T, :EmuBitBltSaveDestRight;
EmuBitBltSaveDestRight: R36_ L, :EmuBitBltRightWord; R36: DLX+DW-1.
EmuBitBltRightWord: T_ R36, :EmuBitBltRightBits;
EmuBitBltRightBits: L_ 17.T, TASK, :EmuBitBltSaveRightBits;
EmuBitBltSaveRightBits: R35_ L, :EmuBitBltSwapMasks; R35: the right word's bits less 1.
EmuBitBltSwapMasks: T_ R0, :EmuBitBltSwapRight;    AC3 (the first word's mask) and S11 (the last's) swap.
EmuBitBltSwapRight: L_ S11, :EmuBitBltSwapStore;
EmuBitBltSwapStore: R0_ L, L_ T, TASK, :EmuBitBltSwapDone;
EmuBitBltSwapDone: S11_ M, :EmuBitBltFirstBits;
EmuBitBltCountWords: L_ 4, :EmuBitBltShiftCount;
EmuBitBltOneWord: T_ R0, :EmuBitBltBothMasks;
EmuBitBltOtherBits: L_ XREG-T-1, :EmuBitBltCheckOneWord; L: DW less those, less 1.
EmuBitBltCheckOneWord: T_ 177760, SH<0, :EmuBitBltWordBits; SH<0 (the block fits the first word) picks EmuBitBltOneWord.
EmuBitBltWordBits: T_ S0.T, :EmuBitBltCountWords;
EmuBitBltShiftCount: SAD_ L, L_ T, TASK, :EmuCycleBy14; SAD 4: right 4, then EmuBitBltWordCount.
EmuBitBltBothMasks: L_ S11.T, :EmuBitBltSaveBothMasks; AC3: both masks.
EmuBitBltSaveBothMasks: R0_ L, L_ 0-1, :EmuBitBltSaveWordCount;
EmuBitBltSaveWordCount: S10_ M, :EmuBitBltCompareY; S10: the line's words less 2.
EmuBitBltCompareY: T_ S4, :EmuBitBltYDifference;
EmuBitBltBottomUp: L_ 177777, :EmuBitBltSaveVertical; DTY >= STY: bottom to top, from the last line left.
EmuBitBltTopDown: T_ AC1, :EmuBitBltSaveVertical;  Top to bottom, from the lines done.
EmuBitBltYDifference: L_ R10-T, :EmuBitBltLastLine;
EmuBitBltLastLine: T_ S1-1, SH<0, :EmuBitBltCheckVertical; SH<0 (DTY < STY) picks EmuBitBltTopDown.
EmuBitBltCheckVertical: L_ 0, :EmuBitBltBottomUp;
EmuBitBltSaveVertical: S6_ M, :EmuBitBltSourceY;   S6: 0 top to bottom, -1 bottom to top.
EmuBitBltSourceY: L_ S4+T, :EmuBitBltSaveSourceY;
EmuBitBltSaveSourceY: S4_ M, :EmuBitBltDestY;      S4: the source's first line.
EmuBitBltDestY: L_ R10+T, :EmuBitBltSaveDestY;
EmuBitBltSaveDestY: R10_ L, L_ 0+1, TASK, :EmuBitBltTwoPasses; R10: the destination's first line.
EmuBitBltTwoPasses: S5_ M, :EmuBitBltSourcePass;   S5 1: addresses for the source, then the destination.
EmuBitBltSourcePass: L_ S4, :EmuBitBltPassY;
EmuBitBltPassY: AC1_ L, :EmuBitBltSourceTable;     AC1: the line, to multiply by BMR.
EmuBitBltSourceTable: T_ 10, :EmuBitBltSourceX;    Words 8 and 9 (10B, 11B): SBCA and SBMR.
EmuBitBltSourceX: L_ S3, :EmuBitBltFetchBitMap;
EmuBitBltFetchBitMap: MAR_ AC2+T, :EmuBitBltPassX; BCA and BMR.
EmuBitBltPassX: XREG_ L, :EmuBitBltWordReturn;     XREG: the X.
EmuBitBltWordReturn: L_ 3, :EmuBitBltSetWordReturn;
EmuBitBltSetWordReturn: SAD_ L, :EmuBitBltBca;     SAD 3: the cycle returns to EmuBitBltWordOffset.
EmuBitBltBca: L_ MD, :EmuBitBltBmr;
EmuBitBltBmr: T_ MD, :EmuBitBltSaveBca;
EmuBitBltSaveBca: R35_ L, L_ T, TASK, :EmuBitBltSaveBmr; R35: BCA.
EmuBitBltSaveBmr: S4_ M, :EmuBitBltWordMask;       S4: BMR.
EmuBitBltWordMask: T_ 177760, :EmuBitBltXWord;
EmuBitBltXWord: L_ T_ XREG.T, TASK, :EmuCycleBy14; X AND 177760B, right 4: its word.
EmuBitBltAddWord: L_ R35+T, :EmuBitBltSaveAddress;
EmuBitBltSaveAddress: R35_ L, :EmuBitBltMultiplier; R35: BCA plus X's word.
EmuBitBltMultiplier: L_ S4, :EmuBitBltCheckLine;
EmuBitBltNoAdd: L_ AC1, TASK, SH=0, :EmuBitBltDoubleLine; SH=0 (XREG was 0) picks EmuBitBltLineStep.
EmuBitBltAddLine: T_ AC1, :EmuBitBltAddLineAddress;
EmuBitBltMultiply: L_ XREG, BUSODD, :EmuBitBltShiftMultiplier; BUSODD (XREG[15]) picks EmuBitBltAddLine.
EmuBitBltLineStep: L_ T_ S7-1, :EmuBitBltStepWords; The step from one line's end to the next's start.
EmuBitBltCheckLine: SINK_ AC1, TASK, BUS=0, :EmuBitBltSaveMultiplier; BUS=0 (line 0) picks EmuBitBltLineStep.
EmuBitBltSaveMultiplier: XREG_ L, :EmuBitBltMultiply; XREG: BMR, right 1 a pass.
EmuBitBltShiftMultiplier: XREG_ LRSH1, :EmuBitBltNoAdd;
EmuBitBltDoubleLine: AC1_ LLSH1, :EmuBitBltMultiply; AC1 left 1.
EmuBitBltAddLineAddress: L_ R35+T, :EmuBitBltSaveSum;
EmuBitBltSaveSum: R35_ L, L_ T, TASK, :EmuBitBltDoubleLine; R35 plus AC1.
EmuBitBltStepBmr: T_ S4, :EmuBitBltStepDown;
EmuBitBltNegateWords: L_ 177776-T, :EmuBitBltVerticalStep; Left to right: less the line's words.
EmuBitBltStepDown: L_ S0+T, TASK, :EmuBitBltSaveStep; Plus BMR.
EmuBitBltStepUp: L_ S0-T, TASK, :EmuBitBltSaveStep; Less BMR.
EmuBitBltStepWords: L_ S10-T, T_ S10, SH=0, :EmuBitBltVerticalStep; SH=0 (S7 1) picks EmuBitBltNegateWords.
EmuBitBltVerticalStep: SINK_ S6, BUSODD, :EmuBitBltStepBmr; BUSODD (S6 -1: bottom to top) picks EmuBitBltStepUp.
EmuBitBltSaveStep: S4_ M, :EmuBitBltNextPass;      S4: the step, the source's, then the destination's.
EmuBitBltNextPass: L_ S5-1, :EmuBitBltCountPass;
EmuBitBltSaveSourceStep: S2_ M, :EmuBitBltDestPass; S2: the source's step.
EmuBitBltCheckSkew: L_ AC0, TASK, BUS=0, :EmuBitBltNoSourceAhead; BUS=0 (skew 0) picks EmuBitBltSkewMask.
EmuBitBltCountPass: S5_ M, SH<0, :EmuBitBltStep;   SH<0 (both passes done) picks EmuBitBltCheckSkew.
EmuBitBltStep: L_ S4, :EmuBitBltSaveSourceStep;
EmuBitBltDestPass: L_ R10, TASK, :EmuBitBltDestLine;
EmuBitBltDestLine: AC1_ L, :EmuBitBltSourceAddress; AC1: the destination's line.
EmuBitBltSourceAddress: L_ R35, :EmuBitBltDestX;
EmuBitBltDestX: T_ R36, :EmuBitBltSaveSourceStart;
EmuBitBltSaveSourceStart: R36_ L, L_ T, :EmuBitBltDestTable; R36: the source address; L: the destination's X.
EmuBitBltDestTable: T_ 2, :EmuBitBltFetchBitMap;   Words 2 and 3: DBCA and DBMR.
EmuBitBltSkewed: T_ S3, :EmuBitBltSkewDirection;
EmuBitBltSkewMask: T_ AC0, BUS=0, :EmuBitBltSkewMaskWord; BUS=0 (skew 0) picks EmuBitBltSkewComplement.
EmuBitBltRightSkewTest: T_ S0, :EmuBitBltNegateSkewTest;
EmuBitBltCheckSourceAhead: T_ S7, SH<0, :EmuBitBltNextSource; SH<0 (two source words) picks EmuBitBltSourceAhead.
EmuBitBltSourceInPlace: SINK_ S7, TASK, BUSODD, :EmuBitBltNoSourceAhead; BUSODD (S7, odd) ends at EmuBitBltSkewMask.
EmuBitBltSourceAhead: R36_ L, TASK, :EmuBitBltSetSourceAhead; R36 on a word; IR 100B: each line loads the one before.
EmuBitBltNoSourceAhead: IR_ 0, :EmuBitBltSkewed;   IR 0.
EmuBitBltSkewDirection: L_ S7-1, :EmuBitBltSourceBit;
EmuBitBltSourceBit: T_ 17.T, SH=0, :EmuBitBltSkewTest; SH=0 (S7 1) picks EmuBitBltCheckSourceAhead.
EmuBitBltSkewTest: L_ AC0-T-1, :EmuBitBltRightSkewTest; L: the skew less the source's first bit, less 1.
EmuBitBltNextSource: L_ R36+T, :EmuBitBltSourceInPlace;
EmuBitBltNegateSkewTest: L_ 0-T-1, :EmuBitBltCheckSourceAhead; Right to left: the reverse.
EmuBitBltSetSourceAhead: IR_ 100, :EmuBitBltSkewMask;
EmuBitBltSkewMaskWord: MAR_ 500-T-1, :EmuBitBltSkewMaskDirection; MASKTAB+15-skew: the low 16-skew bits.
EmuBitBltSkewMaskDirection: L_ S7-1, :EmuBitBltSkewMaskSide;
EmuBitBltSkewComplement: T_ 177777, :EmuBitBltHighSkewBits;
EmuBitBltHighSkewBits: L_ MDXORT, :EmuBitBltFunction; Right to left, or skew 0 (0): the complement.
EmuBitBltLowSkewBits: L_ MD, :EmuBitBltFunction;
EmuBitBltSkewMaskSide: SINK_ R0, SH=0, :EmuBitBltSkewComplement; SH=0 (S7 1) picks EmuBitBltLowSkewBits.
EmuBitBltFunction: MAR_ AC2, :EmuBitBltSaveSkewMask; Word 0: FUNCTION.
EmuBitBltSaveSkewMask: S3_ M, :EmuBitBltFunctionWord; S3: the skew mask, the bits from the previous source word.
EmuBitBltFunctionWord: T_ MD, :EmuBitBltAddFlag;
EmuBitBltAddFlag: L_ DISP+T, TASK, :EmuBitBltLoadIr; IR's 100B joins FUNCTION, whose bits 0-9 are 0.
EmuBitBltLoadIr: IR_ S0, :EmuBitBltNextLine;       IR: FUNCTION, for DISP.
EmuBitBltSaveMiddleCount: S6_ M, SH<0, :EmuBitBltMiddleWord; SH<0 (none left) picks EmuBitBltNoMiddle.
EmuBitBltEndLine: T_ R36, :EmuBitBltSourceLine;
EmuBitBltSourceLine: L_ S2+T, :EmuBitBltSaveSourceLine; Each address plus its step.
EmuBitBltSaveSourceLine: R36_ L, :EmuBitBltDestLineAddress;
EmuBitBltDestLineAddress: T_ R35, :EmuBitBltDestLineStep;
EmuBitBltDestLineStep: L_ S4+T, TASK, :EmuBitBltSaveDestLine;
EmuBitBltSaveDestLine: R35_ L, :EmuBitBltNextLine;
EmuBitBltNextLine: L_ T_ S1-1, :EmuBitBltSaveLines; Each line: S1 counts down.
EmuBitBltGrayIndex: L_ 3.T, SH<0, :EmuBitBltInterruptCheck; S1 AND 3; SH<0 (NWW[0]) picks EmuBitBltLine.
EmuBitBltFinished: L_ 0, TASK, :EmuBitBltDone;     AC1 0.
EmuBitBltInterruptCheck: SINK_ DISP, SINK_ 10&DISP, TASK, BUS=0, :EmuBitBltInterrupted; BUS=0 (no gray) skips it.
EmuBitBltNoInterrupt: SINK_ DISP, SINK_ 10&DISP, TASK, BUS=0, :EmuBitBltLine; The same.
EmuBitBltInterrupted: SINK_ R0, :EmuBitBltTable;   An interrupt waits: AC1 the lines done, PC backed up (3.1).
EmuBitBltLine: S5_ M, :EmuBitBltFetchGray;         S5: the gray index, S1 AND 3.
EmuBitBltFetchGray: T_ S5-1, :EmuBitBltGrayWord;
EmuBitBltLineStart: SINK_ DISP, SINK_ 100&DISP, TASK, BUS=0, :EmuBitBltSaveGray; BUS=0 (IR 100B 0) skips the load.
EmuBitBltSaveLines: S1_ M, SH<0, :EmuBitBltCheckInterrupt; SH<0 (no lines left) picks EmuBitBltFinished.
EmuBitBltCheckInterrupt: L_ NWW, BUS=0, :EmuBitBltGrayIndex; BUS=0 (NWW 0) picks EmuBitBltNoInterrupt.
EmuBitBltFetchHeight: MAR_ 7+T, :EmuBitBltLinesNotDone; Word 7: DH.
EmuBitBltTable: T_ AC2, :EmuBitBltFetchHeight;
EmuBitBltLinesNotDone: T_ S1, :EmuBitBltBackUp;
EmuBitBltBackUp: L_ PC-1, :EmuBitBltSavePc;
EmuBitBltSavePc: PC_ L, :EmuBitBltSaveLinesDone;   PC less 1 runs BITBLT again.
EmuBitBltSaveLinesDone: L_ MD-T-1, TASK, :EmuBitBltDone; DH less the lines left.
EmuBitBltLoadAhead: SINK_ DISP, SINK_ 40&DISP, BUS=0, :EmuBitBltAheadAddress; BUS=0 (FUNCTION[10] 0): MAR, else XMAR.
EmuBitBltFirstWord: L_ 3, :EmuBitBltWordKind;      AC1 3: the first word, under AC3's mask.
EmuBitBltGrayWord: T_ 14+T+1, :EmuBitBltGrayAddress; Word 12 (14B) plus the index.
EmuBitBltGrayAddress: MAR_ AC2+T, :EmuBitBltGrayWait;
EmuBitBltGrayWait: SINK_ R0, :EmuBitBltGray;
EmuBitBltGray: L_ MD, :EmuBitBltLineStart;
EmuBitBltSaveGray: S5_ M, :EmuBitBltLoadAhead;     S5: the gray word.
EmuBitBltAheadAddress: T_ S7, :EmuBitBltAheadAlternate;
EmuBitBltAheadAlternate: XMAR_ R36-T, :EmuBitBltAheadWait;
EmuBitBltAheadMain: MAR_ R36-T, :EmuBitBltAheadWait;
EmuBitBltAheadWait: SINK_ R0, :EmuBitBltAheadWord;
EmuBitBltAheadWord: L_ MD, TASK, :EmuBitBltSaveAhead;
EmuBitBltSaveAhead: R10_ L, :EmuBitBltFirstWord;   R10: the source word before the first.
EmuBitBltSaveMiddle: S6_ M, SH<0, :EmuBitBltMiddleCount; SH<0 (S10 -1: one word) picks EmuBitBltEndLine.
EmuBitBltSetKind: AC1_ L, :EmuBitBltSourceBlock;   AC1: 3 the first word, 2 the last, else a middle word.
EmuBitBltNoMiddle: SINK_ R0, :EmuBitBltLastWord;
EmuBitBltMiddleWord: L_ DISP, SINK_ 14&DISP, TASK, BUS, :EmuBitBltSetKind; L, for AC1: FUNCTION AND 14B; BUS: the type.
EmuBitBltWordKind: SINK_ DISP, SINK_ 14&DISP, TASK, BUS, :EmuBitBltSetKind; BUS: FUNCTION[12-13], the source type.
EmuBitBltMiddleCount: L_ S6-1, :EmuBitBltSaveMiddleCount;
EmuBitBltLastWord: L_ 2, :EmuBitBltWordKind;       AC1 2: the last word, under S11's mask.
EmuBitBltLineDone: SINK_ R0, :EmuBitBltEndLine;
EmuBitBltAfterFirst: L_ S10, :EmuBitBltSaveMiddle; S6 counts the middle words.
EmuBitBltBrushAlternate: XMAR_ R35, :EmuBitBltBrushGray;
EmuBitBltBrushMain: MAR_ R35, :EmuBitBltBrushGray;
EmuBitBltComplementWord: L_ 177777XORT, TASK, :EmuBitBltSaveSourceWord;
EmuBitBltSourceBlock: SINK_ DISP, SINK_ 40&DISP, BUS=0, :EmuBitBltFetchSourceWord; Type 0; XMAR if FUNCTION[10].
EmuBitBltBrushComplement: L_ 177777XORT, :EmuBitBltBrushBank;
EmuBitBltBrushBank: SINK_ DISP, SINK_ 20&DISP, BUS=0, :EmuBitBltSaveComplement; BUS=0 (FUNCTION[11] 0): MAR, else XMAR.
EmuBitBltSaveComplement: SAD_ L, :EmuBitBltBrushAlternate;
EmuBitBltSourceComplement: SINK_ DISP, SINK_ 40&DISP, BUS=0, :EmuBitBltFetchSourceWord; Type 1, the same.
EmuBitBltBrushGray: L_ S5ANDT, :EmuBitBltBrushNot; The gray AND the source.
EmuBitBltBrushNot: T_ SAD, :EmuBitBltBrushDest;
EmuBitBltBrushDest: T_ MD.T, :EmuBitBltBrushMerge; The destination AND NOT the source.
EmuBitBltSourceBrush: SINK_ DISP, SINK_ 40&DISP, BUS=0, :EmuBitBltFetchSourceWord; Type 2, the same.
EmuBitBltBrushMerge: L_ S0ORT, TASK, :EmuBitBltSaveSourceWord;
EmuBitBltSaveSourceWord: XREG_ L, :EmuBitBltDestBank; XREG: the source word.
EmuBitBltOperation: SINK_ DISP, SINK_ 3&DISP, BUS, :EmuBitBltDestAlternate; BUS: FUNCTION[14-15], the operation.
EmuBitBltSourceGray: L_ S5, TASK, :EmuBitBltSaveSourceWord; Type 3: the gray word.
EmuBitBltDestAlternate: XMAR_ T_ R35, :EmuBitBltReplace;
EmuBitBltDestMain: MAR_ T_ R35, :EmuBitBltReplace;
EmuBitBltNextDest: L_ S7+T, :EmuBitBltStore;
EmuBitBltDestBank: SINK_ DISP, SINK_ 20&DISP, BUS=0, :EmuBitBltOperation; BUS=0 (FUNCTION[11] 0): MAR, else XMAR.
EmuBitBltOr: L_ MDORT, :EmuBitBltResultBank;
EmuBitBltXor: L_ MDXORT, :EmuBitBltResultBank;
EmuBitBltNotSource: L_ 0-T-1, :EmuBitBltEraseMask;
EmuBitBltComplement: T_ XREG, :EmuBitBltComplementWord; Type 1.
EmuBitBltEraseMask: T_ S0, :EmuBitBltAnd;
EmuBitBltAnd: L_ MDANDT, :EmuBitBltResultBank;
EmuBitBltResultBank: SINK_ DISP, SINK_ 20&DISP, TASK, BUS=0, :EmuBitBltSaveResult; BUS=0 (FUNCTION[11] 0): MAR.
EmuBitBltBrush: T_ XREG, :EmuBitBltBrushComplement; Type 2: gray where the source is 1, else the destination.
EmuBitBltReplace: SINK_ AC1, BUS, :EmuBitBltNextDest; Operation 0, and each store: BUS (AC1 3 or 2) picks EmuBitBltEdge.
EmuBitBltPaint: T_ XREG, :EmuBitBltOr;             Operation 1.
EmuBitBltInvert: T_ XREG, :EmuBitBltXor;           Operation 2.
EmuBitBltErase: T_ XREG, :EmuBitBltNotSource;      Operation 3.
EmuBitBltSaveResult: XREG_ L, :EmuBitBltDestAlternate;
EmuBitBltEdgeKind: SINK_ AC1, TASK, BUSODD, :EmuBitBltSaveOld; BUSODD (AC1 3: the first word) picks EmuBitBltFirstMask.
EmuBitBltLastMask: T_ S11, :EmuBitBltMaskNew;
EmuBitBltFirstMask: T_ R0, :EmuBitBltMaskNew;
EmuBitBltEdgeAlternate: XMAR_ T_ R35, :EmuBitBltNextDest;
EmuBitBltEdgeMain: MAR_ T_ R35, :EmuBitBltNextDest;
EmuBitBltSaveOld: SAD_ L, :EmuBitBltLastMask;
EmuBitBltMaskNew: L_ XREGANDT, :EmuBitBltSaveMasked;
EmuBitBltSaveMasked: XREG_ L, L_ 0-T-1, :EmuBitBltOutside;
EmuBitBltOutside: T_ S0, :EmuBitBltKeepOld;
EmuBitBltKeepOld: T_ SAD.T, :EmuBitBltMergeEdge;
EmuBitBltMergeEdge: L_ XREGORT, :EmuBitBltEdgeBank;
EmuBitBltEdgeBank: SINK_ DISP, SINK_ 20&DISP, TASK, BUS=0, :EmuBitBltSaveEdge; BUS=0 (FUNCTION[11] 0): MAR, else XMAR.
EmuBitBltStore: MD_ XREG, :EmuBitBltWordDone;
EmuBitBltSaveEdge: XREG_ L, :EmuBitBltEdgeAlternate;
EmuBitBltEdge: L_ MD, :EmuBitBltEdgeKind;          The first or last word keeps the bits outside its mask.
EmuBitBltWordDone: SINK_ AC1, TASK, BUS, :EmuBitBltSaveDestAddress; BUS: AC1 picks what follows.
EmuBitBltSaveDestAddress: R35_ L, :EmuBitBltMiddleCount; R35: the next destination word.
EmuBitBltCycle: SAD_ LLSH1, L_ T, :EmuCycleBy0;    SAD 2: left by the skew, then EmuBitBltRotated.
EmuBitBltSourceNext: T_ R36, :EmuBitBltNextSourceAddress;
EmuBitBltSourceWord: T_ MD, :EmuBitBltThisPart;
EmuBitBltUnskewed: L_ MD, TASK, :EmuBitBltSaveUnskewed;
EmuBitBltSourceAlternate: XMAR_ R36, :EmuBitBltPreviousPart;
EmuBitBltSourceMain: MAR_ R36, :EmuBitBltPreviousPart;
EmuBitBltFetchSourceWord: L_ T_ S3, :EmuBitBltSourceAlternate; T: the skew mask.
EmuBitBltPreviousPart: L_ R10.T, SH=0, :EmuBitBltSavePreviousPart; From R10; SH=0 (skew 0) picks EmuBitBltUnskewed.
EmuBitBltSavePreviousPart: XREG_ L, L_ 0-T-1, :EmuBitBltSourceWord;
EmuBitBltSaveUnskewed: XREG_ L, :EmuBitBltSourceNext;
EmuBitBltThisPart: L_ S0.T, :EmuBitBltSaveThisPart;
EmuBitBltSaveThisPart: SAD_ L, L_ T, TASK, :EmuBitBltKeepSource;
EmuBitBltKeepSource: R10_ L, :EmuBitBltMergeParts; R10: this source word, for the next.
EmuBitBltNextSourceAddress: L_ S7+T, :EmuBitBltTypeDispatch;
EmuBitBltMergeParts: T_ SAD, :EmuBitBltMerged;
EmuBitBltMerged: L_ T_ XREGORT, :EmuBitBltSkewReturn;
EmuBitBltSkewReturn: XREG_ L, L_ 0+1, SH=0, :EmuBitBltRotate; SH=0 (0) skips the cycle, to EmuBitBltSourceNext.
EmuBitBltRotate: SINK_ AC0, BUS, :EmuBitBltCycle;  BUS: the skew picks EmuCycleBy0-17.
EmuBitBltTypeDispatch: SINK_ DISP, SINK_ 14&DISP, TASK, BUS, :EmuBitBltSaveSourceAddress; BUS: the type's last step.
EmuBitBltSaveSourceAddress: R36_ L, :EmuBitBltDestBank; R36: the next source word.
KsecCommand: T_ 2, :KsecFetchCommand;
KsecIdle: L_ 177777, CLRSTAT, :KsecSleep;          No command: wait a sector.
KsecFetchAddress: T_ 10, :KsecAddressDiskAddress;
KsecStrobeOn: L_ 177777, :KsecSleep;               A seek strobe is still on: wait a sector.
KsecBadSeal: KSTAT_ 7, :KsecAbandon;               Not a disk command.
KsecValidCommand: KNMAR_ L, :KsecFetchCurrentAddress; KNMAR holds the disk address.
KsecSaveDifference: R32_ L, :KsecAddressCurrent;
KsecIllegalSector: KSTAT_ 7, :KsecWaitSector;      Completes with an error next sector.
KsecStoreAddress: MD_ KNMAR, :KsecSameCylinder;    KBLK+2: the address with its drive bit folded.
KsecNotReady: SINK_ R0, NFER, :KsecWaitSector;     NFER: a fatal error completes, else waits.
KsecSeek: SINK_ R0, CLRSTAT, :KsecStrobe;
KsecCheckSector: T_ KNMAR, NFER, :KsecCompareSector; NFER picks KsecSaveSector.
KsecWaitSector: SINK_ R0, BLOCK, :KsecWaitSectorTask; KsecNotReady's NFER retries; else complete next.
KsecSaveSector: R32_ L, XFRDAT, :KsecReadSector;   XFRDAT picks KsecTransfer.
KsecNoTransfer: KSTAT_ 4, :KsecWaitSector;         C[14]: no transfer.
KsecTransfer: L_ 170000ANDT, :KsecSleep;           Zero at the command's sector.
KsecRetry: KSTAT_ 177774, :KsecFetchKblk;          Not yet: try again next sector.
KsecStartWords: KCOMM_ 44000, :KsecComplete;       WDINHIB off: the word task runs (6.1).
KsecWaitSectorTask: SINK_ R0, TASK, :KsecBeforeComplete;
KsecSleepTask: SINK_ R0, TASK, :KsecRetry;
KsecOtherDrive: L_ 2XORT, TASK, :KsecBadSeal;      A[14] XOR C[15]: the drive (6.0).
KsecSameDrive: L_ T, SINK_ R0, TASK, :KsecBadSeal;
KsecClearLatches: SINK_ R0, CLRSTAT, :KsecForgetAddress;
KsecForgetAddress: L_ 177777+1, MD_ 177777, :KsecSetDcbr; KBLK+2 = -1, so the next command seeks; DCBR 0.
KsecFetchKblk: MAR_ 521, :KsecWaitKblk;            A sector that ends no command starts here.
KsecWaitKblk: SINK_ R0, :KsecReadKblk;
KsecReadKblk: L_ MD, :KsecSetDcbr;
KsecSetDcbr: DCBR_ L, TASK, :KsecSetKcom;          DCBR: the current command block, or 0.
KsecSetKcom: KCOMM_ 66000, :KsecFetchSectorMask;   XFEROFF, WDINHIB, WFFO, SENDADR (6.1).
KsecFetchSectorMask: MAR_ 524, :KsecReadNww;       KBLK+3, the sector interrupt mask.
KsecReadNww: T_ NWW, :KsecMergeSectorMask;
KsecMergeSectorMask: L_ MDORT, :KsecAddressStatus;
KsecAddressStatus: MAR_ 521+1, :KsecSectorInterrupt; KBLK+1.
KsecSectorInterrupt: NWW_ L, TASK, :KsecStoreSectorStatus;
KsecStoreSectorStatus: MD_ KSTAT, :KsecAddressKblk; The status at the sector's start.
KsecAddressKblk: MAR_ 521, :KsecPresetStatus;
KsecPresetStatus: KSTAT_ 5, :KsecCheckCommand;
KsecCheckCommand: L_ DCBR, TASK, BUS=0, :KsecStoreKblk; BUS=0 picks KsecIdle when DCBR is 0.
KsecStoreKblk: MD_ DCBR, :KsecCommand;             KBLK gets DCBR.
KsecFetchCommand: MAR_ DCBR+T, :KsecSeal;          DCB+2, the command.
KsecSeal: T_ 44000, :KsecCheckSeal;                C[0-7]'s seal, 110B (6.0).
KsecCheckSeal: L_ MDXORT, TASK, STROBON, :KsecSaveCommand; STROBON picks KsecStrobeOn.
KsecSaveCommand: R31_ L, :KsecFetchAddress;        R31: the command, its seal 0 if valid.
KsecAddressDiskAddress: MAR_ DCBR+T+1, :KsecReadCommand; DCB+11B, the disk address.
KsecReadCommand: T_ R31, :KsecDriveBit;
KsecDriveBit: L_ 1ANDT, :KsecCheckSealByte;        C[15].
KsecCheckSealByte: L_ 177400ANDT, SH=0, :KsecReadDiskAddress; SH=0 picks KsecSameDrive when C[15] is 0.
KsecReadDiskAddress: T_ MD, SH=0, :KsecOtherDrive; A; SH=0 picks KsecValidCommand for a good seal.
KsecFetchCurrentAddress: MAR_ 523, :KsecSectorLimit; KBLK+2.
KsecSectorLimit: T_ 40000, :KsecLoadAddress;
KsecLoadAddress: L_ KNMAR+T, KDATA_ T_ KNMAR, :KsecLoadKadr; Carries if A[0-3] is 14B or more.
KsecLoadKadr: KADR_ R31, ALUCY, :KsecCompareAddress; ALUCY picks KsecIllegalSector.
KsecCompareAddress: L_ MDXORT, TASK, :KsecSaveDifference; KBLK+2 XOR the new address.
KsecAddressCurrent: MAR_ 523, :KsecCylinderMask;
KsecCylinderMask: T_ 7772, SWRNRDY, :KsecCompareCylinder; Cylinder and disk; SWRNRDY picks KsecNotReady.
KsecCompareCylinder: L_ R32ANDT, :KsecStoreAddress;
KsecSameCylinder: SINK_ R0, TASK, SH=0, :KsecAfterCompare; SH=0 picks KsecCheckSector when no seek is needed.
KsecAfterCompare: SINK_ R0, :KsecSeek;
KsecCompareSector: L_ KSTATXORT, :KsecWaitSector;  KSTAT XOR A: [0-3] 0 at the sector.
KsecReadSector: T_ R32, :KsecNoTransfer;
KsecSleep: SINK_ R0, BLOCK, SH=0, :KsecSleepTask;  SH=0 picks KsecStartWords.
KsecComplete: T_ 277, :KsecErrorBits;              Ending a command: S[8], S[10-15] are errors.
KsecErrorMask: T_ 7, :KsecFetchMask;               DCB+7: error interrupts (6.0).
KsecGoodMask: T_ 6, :KsecFetchMask;                DCB+6: no-error interrupts.
KsecRestart: SINK_ R0, :DiskSectorTask;            An error abandons the chain (6.1).
KsecNextCommand: MAR_ DCBR, :KsecWaitKblk;         Fetch the link.
KsecErrorBits: L_ KSTATANDT, :KsecAddressDcbStatus;
KsecAddressDcbStatus: MAR_ DCBR+1, :KsecSaveErrors; DCB+1.
KsecSaveErrors: R31_ L, TASK, SH=0, :KsecStoreDcbStatus; SH=0 picks KsecGoodMask.
KsecStoreDcbStatus: MD_ KSTAT, :KsecErrorMask;
KsecFetchMask: MAR_ DCBR+T, :KsecReadNwwForMask;
KsecReadNwwForMask: T_ NWW, :KsecMergeMask;
KsecMergeMask: L_ MDORT, :KsecCheckErrors;
KsecCheckErrors: SINK_ R31, TASK, BUS=0, :KsecCompletionInterrupt; BUS=0 picks KsecNextCommand.
KsecCompletionInterrupt: NWW_ L, :KsecRestart;
KsecAbandon: SINK_ R0, BLOCK, :KsecAbandonTask;
KsecAbandonTask: SINK_ R0, TASK, :KsecRestart;     The next sector restarts at DiskSectorTask.
KsecBeforeComplete: SINK_ R0, :KsecComplete;
KsecStrobe: L_ 177777, STROBE, :KsecSaveSector;    Start the seek (6.1).
KwdHeaderCount: KNMAR_ L, :KwdHeaderMode;
KwdNextWord: R32_ L, :KwdDecrement;                R32: the checksum.
KwdLastWord: R32_ L, :KwdChecksumOut;
KwdCheckWord: L_ R32XORT, SH=0, :KwdCheckTask;     SH=0 picks KwdCheckMatch when equal.
KwdCheckChecksum: L_ R32-T, :KwdChecksumResult;    The extra word is the checksum.
KwdCheckTask: SINK_ R0, TASK, :KwdCheckError;
KwdFillWord: MAR_ KNMAR, :KwdFillChecksum;         Memory held 0: store the disk word (6.0).
KwdCheckError: KCOMM_ 44000, :KwdCheckErrorStatus; Unequal: transfers off, error (6.1).
KwdCheckMatch: R32_ L, :KwdDecrement;
KwdDelayCount: L_ R32+1, BLOCK, INIT, :KwdFinishDelay; INIT picks KwdNewSector.
KwdNextRecord: SINK_ R0, BLOCK, RECNO, :KwdRecordDispatch; RECNO: header KwdLabel, label KwdData, data KwdSectorDone.
KwdStartTransfer: T_ KNMAR, :DiskWordTask;         T: the word count.
KwdStartDelayCount: L_ R32+1, BLOCK, INIT, :KwdStartDelay; INIT picks KwdNewSector.
KwdHeaderMode: T_ KNMAR, BLOCK, RWC, :KwdHeaderPointer; RWC: write picks KwdHeaderWriteDelay.
KwdFillChecksum: R32_ L, L_ 0+T, :KwdFillHold;
KwdReadMode: KCOMM_ 10000, :KwdChecksumSeed;       KCOM: WFFO 0 awaits the sync bit (6.1); also check, by KwdCheckBase.
KwdStartDelayWord: KDATA_ 0, :KwdStartTransfer;
KwdCheckMode: L_ R31-1, :KwdCheckBase;              Check takes one word more: the checksum.
KwdWriteSync: KDATA_ 1, :KwdChecksumSeed;          The sync word (6.1).
KwdHeaderPointer: MAR_ DCBR+T+1, :KwdHeaderReadCheckDelay; DCB+3.
KwdDelayWord: KDATA_ 0, :KwdDelayCount;
KwdReadCheckStartDelay: T_ 177774, :KwdLoadPointer;
KwdWriteStartDelay: T_ 177775, :KwdLoadPointer;
KwdLabel: L_ 10, INCRECNO, :KwdLabelPointer;       After the header, the label: 10B words.
KwdLabelPointer: T_ 4, :KwdFetchPointer;           DCB+4.
KwdData: L_ 400, INCRECNO, :KwdDataPointer;        After the label, the data: 400B words.
KwdSectorDone: KSTAT_ 4, :KwdDelayCount;           After the data: wait for the next sector.
KwdChecksumError: KSTAT_ 0, :KwdFinishDelay;       The command goes on.
KwdFinishDelay: R32_ L, TASK, SH=0, :KwdDelayWord; R32 counts up; SH=0 picks KwdNextRecord when it ends.
KwdHeaderReadCheckDelay: T_ 177757, BLOCK, :KwdLoadPointer; Record 0's delays are longer (6.1).
KwdHeaderWriteDelay: T_ 177744, BLOCK, :KwdLoadPointer;
KwdRead: T_ R32, BLOCK, SH=0, :KwdStoreDiskWord;   SH=0 picks KwdLastWord.
KwdDataPointer: T_ 5, :KwdFetchPointer;            DCB+5.
KwdCheck: T_ KDATA, BLOCK, SH=0, :KwdCompare;      SH=0 picks KwdCheckChecksum.
KwdWrite: T_ R32, BLOCK, :KwdSendWord;
KwdFetchPointer: MAR_ DCBR+T, RWC, :KwdSetCount;
KwdChecksumResult: L_ 177775, SH=0, :KwdTransferOff; SH=0 skips KwdChecksumError.
KwdSetCount: KNMAR_ L, :KwdReadCheckStartDelay;         KNMAR: the word count for now.
KwdWriteFinishDelay: L_ 177773, TASK, :KwdWriteFinishStore;
KwdLoadPointer: L_ MD, :KwdSetPointer;
KwdHeader: L_ 2, TASK, :KwdHeaderCount;            The header: 2 words (6.0).
KwdSetPointer: R31_ L, L_ T, :KwdTransferOn;       R31: the block's address.
KwdNewSector: SINK_ R0, BLOCK, :KwdHeader;         A sector's transfer starts with the header.
KwdTransferOn: KCOMM_ 4000, :KwdStartDelay;        KCOM: XFEROFF 0, WFFO 1.
KwdStartDelay: R32_ L, TASK, SH<0, :KwdStartDelayWord; R32 counts up; while negative SH<0 picks KwdStartDelayCount.
KwdSetAddress: KNMAR_ L, BLOCK, :KwdReadMode;
KwdCheckBase: R31_ L, :KwdReadMode;
KwdChecksumSeed: L_ 521, TASK, :KwdNextWord;       The checksum starts at 521B.
KwdDecrement: L_ T_ KNMAR-1, :KwdStoreAddress;     Downward, high to low (6.1).
KwdStoreAddress: KNMAR_ L, :KwdAddressWord;
KwdAddressWord: MAR_ KNMAR, RWC, :KwdCountLeft;    RWC picks the transfer below.
KwdCountLeft: L_ R31-T, :KwdRead;                  Zero at the last word.
KwdStoreDiskWord: L_ KDATAXORT, MD_ KDATA, TASK, :KwdNextWord;
KwdSendWord: L_ MDXORT, KDATA_ MD, SH=0, :KwdWriteTask; SH=0 picks KwdLastWord.
KwdWriteTask: SINK_ R0, TASK, :KwdNextWord;
KwdCompare: L_ MDXORT, BUS=0, :KwdCheckWord;       BUS=0 picks KwdFillWord for a memory word of 0.
KwdFillHold: R25_ L, TASK, :KwdFillStore;
KwdFillStore: MD_ R25, :KwdDecrement;
KwdChecksumOut: T_ KDATA_ R32, RWC, :KwdChecksumIn; Writing sends the checksum.
KwdChecksumIn: L_ KDATA-T, BLOCK, :KwdChecksumResult; Reading: the disk's checksum less ours.
KwdTransferOff: KCOMM_ 44000, :KwdChecksumError;
KwdWriteFinishStore: R32_ L, :KwdDelayCount;
KwdRecordDispatch: SINK_ R0, :KwdLabel;
KwdCheckErrorStatus: L_ KSTAT_ 6, :KwdDelayWord;   KSTAT[14-15] 2: check error (6.0).
ParDisableErrors: L_ 177777, :ParAddressMecr;      All ones in MECR disables its interrupts (5.5).
ParAddressMecr: MAR_ 177026, :ParHold;             MECR, 177026B.
ParAddressSave: MAR_ 612+T, :ParHold;              612B+T: the register's word, 614B-621B (5.5).
ParHold: R25_ L, L_ T, :ParStore;
ParStore: MD_ R25, :ParCount;
ParCount: R21_ L, :ParDispatch;                    R21, a temporary here: the count.
ParDispatch: T_ R21-1, BUS, :ParNextRegister;      BUS ORs the count into ParNextRegister's NEXT.
ParNextRegister: SINK_ R0, :ParStoreNww;           10B-3B: a ParSave word; 2: ParInterrupt.
