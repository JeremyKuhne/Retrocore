; The Alto II XM's ROM1 microcode, the Mesa emulator of Mesa 5.1 for the 2K ROM configuration (Alto Hardware Manual, May
; 1979, sections 2.4 and 8.4), in the language of Mu, Xerox's microassembler. Mesa's byte codes run here; the double
; precision codes, the block transfers and RR and WR go on in the control RAM, whose microcode RunMesa loads, and
; multiplication, BITBLT and field cycles in ROM0's subroutines (9.2.1).
;
; Retrocore's source: its statements come from the dumped PROMs of an Alto II XM (XM51.U52, U54 and U70 to U75), which
; it assembles to with Retrocore's AltoMicroassembler bit for bit. The statements are in routine order. Mu puts a
; statement without a reserved address (! and %) at the lowest free one, and each routine reads from top to bottom. A
; label is needed only where another statement goes; a statement that takes a branch goes to the first of its targets,
; and the condition ORs into that address, so "SH=0" in one statement and ":MesaMeets" in the next means the one after
; MesaMeets when it is true.
;
; The byte codes are named as Xerox's Mesa 6.0 Bytecodes names them, and behave as the Mesa Processor Principles of
; Operation says, except where the memo Mesa 4.0 Microcode Update (May 31, 1978) says the Alto differs: an aligned code
; has its one operand byte in its own word, or its two in the word after, and is the last code in its word; a minimal
; stack code finds only its operands on the stack. What each routine does was checked with the listing of a later
; version, 41 (Mesa 6.0, July 24, 1981); the names and comments are Retrocore's.
; Functions are AltoII.Definitions.mu's, all of them the emulator task's.
;
#AltoII.Definitions.mu;
#AltoII.Constants.mu;
;
; The registers. ROM0's emulator uses R0 to R7 too, so all but NWW, which has the same use there, are lost
; whenever Nova code runs.
$BRKBYTE$R0;         The code a breakpoint took the place of; ROM0 uses it, and idle words read it.
$MX$R1;              The destination link of a transfer; also AC2 for ROM0 and Nova code.
$RETURN$R2;          A return number, and values kept across calls; also AC1.
$FIELD$R3;           A field's new value, and scratch; also AC0.
$NWW$R4;             Interrupts waiting; bit 0 set turns them off (3.2).
$COUNT$R5;           Scratch: counts and shifts.
$PC$R6;              The Nova program counter, and the return address for ROM0's subroutines (9.2.1).
$HELD$R7;            Scratch, to hold a value across a TASK; RAMCYCX's result (ROM0's XREG).
$IB$R10;             The byte code word's odd byte, still to run; 0 when there is none.
$MPC$R15;            The byte codes' program counter: the word last read.
$STKP$R16;           The stack pointer: 0 empty, 10B full.
$XTS$R17;            The transfer trap state.
$TEMP$R35;           Scratch; BITBLT uses it.
$TEMP2$R36;          Scratch; BITBLT uses it.
$CLOCK$R37;          The clock's low bits, which the memory refresh task keeps.
$MASK$R41;           A byte's or field's mask; the right half of a split byte.
$ALPHA$R44;          RBL and WBL's operand byte.
$INDEX$R45;          A field's cycle count; the left half of a split byte.
$ENTRY$R46;          The allocation vector entry's address; RBL and WBL's step.
$FRAME$R47;          The frame being allocated or freed; an address kept.
$MY$R51;             The source link of a transfer.
$LP$R52;             The local frame's address plus 6.
$GP$R53;             The global frame's address plus 4.
$CP$R54;             The code segment's address.
$ATP$R55;            The allocation trap's parameter.
$OTP$R56;            The other traps' parameter.
$XTP$R57;            The transfer trap's parameter.
$STK0$R60;           The evaluation stack, STK0 its bottom.
$STK1$R61;
$STK2$R62;
$STK3$R63;
$STK4$R64;
$STK5$R65;
$STK6$R66;
$STK7$R67;
$WDC$R70;            The wakeup disable counter: 0 allows interrupts.
;
; Entries in the other banks, which a SWMODE two words before turns to.
$MesaRom0Start$L004020,0,0;             ROM0: the emulator's start (EmuStart).
$MesaRom0Cycle$L004022,0,0;             ROM0: RAMCYCX (9.2.1).
$MesaRom0Multiply$L004120,0,0;          ROM0: MUL.
$MesaRom0Divide$L004121,0,0;            ROM0: DIV.
$MesaRom0BitBlt$L004124,0,0;            ROM0: BITBLT.
$MesaRamTransfer$L004403,0,0;           The RAM: BLT and BLTC's loop.
$MesaRamInterrupt$L004405,0,0;          The RAM: the end of an interrupted transfer.
$MesaRamRoutine$L004410,0,0;            The RAM: its table of routines, RR's first.
;
; Locations the PROM leaves unprogrammed, reserved so no statement takes them.
!1755,1,BLANK1755;
!1773,1,BLANK1773;
;
; Instruction fetch.
; The loop that picks up Mesa's byte codes. A word's even byte, which runs first, is its right half. MPC points at the
; word last read; IB holds the odd byte still to run, or 0 when the next word is wanted. A byte code starts with T 1,
; and with L 0 and a branch pending when IB is 0 (the byte was the odd one), else L 1. The branch, kept alive to the end
; of a byte code, turns :MesaNext into MesaNextWord, so a byte code runs the odd byte without testing IB; code that must
; not branch absorbs it at a location that is odd already. A TASK belongs in the word before each entry.
%7,1777,0,,,,MesaNextAt,,,MesaNextWordInterrupt,MesaNextWordRun;
%1,1777,10,MesaNextWordHeld,MesaNextWordStop;
%7,1777,20,MesaNextOddKeep,MesaNextOddStop,,,MesaNextOddInterrupt,MesaNextOddRun;
%7,1777,400,MesaNext,MesaNextWord,,,,,MesaTakeInterrupt;
!1400,1,MesaNOOP;
MesaNext: L_ 0;                                    The odd byte: run IB. RAM and Nova code enter here too.
MesaNextByte: SINK_ IB, BUS;                       BUS: the byte picks its code, from 1400B on, a word later.
    IB_ L, T_ 0+1, BUS=0, :MesaNOOP;               IB 0. BUS=0, always true as R loads (2.1), leaves the branch pending.
MesaNextWord: XMAR_ L_ MPC+1, :MesaNextWordFetched; A new word, the even byte first.
MesaNextAt: TEMP_ L;                               The same with the word's address already in L.
    XMAR_ L_ TEMP, :MesaNextWordFetched;
MesaNextWordDeaf: XMAR_ L_ MPC+1;                  A new word without looking for interrupts.
MesaNextWordRead: MPC_ L, BUS=0, :MesaNextWordTest; BUS=0, always true as R loads, picks MesaNextWordRun.
MesaNextWordFetched: MPC_ L;
    SINK_ NWW, BUS=0;                              NWW 0 (no interrupt pending) picks MesaNextWordRun.
MesaNextWordTest: T_ 177400, :MesaNextWordInterrupt; T: the mask for the odd byte, the left half.
MesaNextWordRun: L_ MDANDT, BUS;                   BUS: the even byte, the right half, picks its code.
MesaNextWordKeep: IB_ LLCY8, L_ T_ 0+1, :MesaNOOP; IB: the odd byte.
MesaNextWordInterrupt: L_ MD;                      An interrupt is pending.
    SINK_ WDC, BUS=0;                              WDC 0 (interrupts allowed) picks MesaNextWordStop.
    T_ S0.T, :MesaNextWordHeld;
MesaNextWordHeld: L_ T, SINK_ S0, BUS, :MesaNextWordKeep; WDC holds it off: run the even byte after all.
MesaNextWordStop: L_ MPC-1;                        Take the interrupt: back MPC up to the word before.
    MPC_ L, L_ 0, :MesaNextOddStop;                L 0: the even byte is next.
MesaNOOP: L_ MPC+T, TASK, :MesaNextAt;             Also the jumps to an even byte, in the word at MPC+T.
MesaNextOdd: XMAR_ L_ MPC+T;                       A new word at MPC+T, the odd byte only (a jump's target).
    SINK_ NWW, BUS=0;
    MPC_ L, :MesaNextOddInterrupt;
MesaNextOddInterrupt: SINK_ WDC, BUS=0;
MesaNextOddRun: L_ MD, TASK, :MesaNextOddKeep;
MesaNextOddKeep: IB_ LLCY8, :MesaNext;
MesaNextOddStop: IB_ L, :MesaTakeInterrupt;        IB: nonzero for the odd byte, 0 for the even one (from 22B).
;
; Subroutine returns.
; A caller names its return by number, in IR or in RETURN (IR<- dispatches too, so the word after it goes to an address
; that has the constant's dispatch bits already), and the subroutine ends in IDISP or BUS over one of these tables. The
; first table is IDISP's, for the subroutines that pop the stack or fetch a byte; IR values with dispatch bits 13B go
; through MesaReturn to the second, on DISP; and MesaPopFor's callers return through the third. The tables start at
; MesaFieldSplit, MesaBreakRun and MesaWSTRByte: a goto to one of those with a dispatch pending is a return, not a jump
; there.
!53,1,MesaReturn;
!60,1,MesaBreakRun;
MesaReturn: SINK_ DISP, BUS;                       BUS: DISP picks the return in the second table, after the next word.
MesaReturnTwo: SINK_ R0, :MesaBreakRun;
MesaReturnTwoWord: SINK_ 0, BUS=0, :MesaBreakRun;  A branch was pending: BUS=0 keeps it.
;
; Popping the stack.
; MesaPopStack pops the top of the stack into T and L and returns through IR. MesaPopFor, for the third table's callers,
; takes the return number in L.
!33,1,MesaPopStack;
%3,1777,34,,MesaPopFor,,MesaPopAt;
!57,1,MesaPopForReturn;
!100,1,MesaWSTRByte;
!120,1,MesaPopNumbered;
MesaPopFor: RETURN_ L;
MesaPopNumbered: IR_ 77400;                        IR: MesaPopForReturn. An empty stack comes here too.
MesaPopStack: L_ STKP-1, TASK, BUS, :MesaPopAt;    BUS: the old STKP picks the stack register.
MesaPopAt: STKP_ L, :MesaPopNumbered;
MesaPopForReturn: SINK_ RETURN, BUS;
    SINK_ R0, :MesaWSTRByte;
;
; Fetching the operand byte.
; MesaByte puts the byte after the code (alpha) in T: IB, if the code was the even byte, else the next word's even byte,
; and leaves the pending branch and L as instruction fetch does. MesaPair fetches a word that holds two, alpha in
; its left half and beta in its right, for an aligned code.
%7,1777,40,MesaFieldSplit,MesaCall,MesaPushT,MesaPushTWord,MesaLLBReturn,MesaLGBReturn,MesaSLBReturn,MesaSGBReturn;
%3,1777,50,MesaLADRBReturn,MesaGADRBReturn,MesaRFReturn;
%3,1777,54,MesaINCReturn,MesaRBReturn,MesaWBReturn;
!61,1,MesaKernelCall;
%1,1777,62,MesaLFCBReturn,MesaEFCNumber;
%3,1777,64,MesaWSDBTop,MesaDBLReturn,MesaLINBReturn,MesaLDIVDivisor;
%7,1777,70,MesaPushDouble,MesaStoreDouble,MesaRD0Return,MesaSplitByte,MesaRXLPIndex,MesaWXLPIndex,MesaRCLK,
  MesaLongReturn;
!101,1,MesaWSTREvenByte;
%1,1777,102,MesaJRAMReturn,MesaWRReturn;
%3,1777,104,MesaSTARTIOReturn,MesaPORTOPort,MesaWD0Return,MesaALLOCReturn;
%7,1777,110,MesaFREEReturn,MesaNEGReturn,MesaRFSBytes,MesaRFSPointer,MesaWFSBytes,MesaDescriptor,MesaRFCReturn,
  MesaNILCKReturn;
!121,1,MesaPopStack0;
%1,1777,122,MesaPopStack1,MesaPopStack2;
%3,1777,124,MesaPopStack3,MesaPopStack4,MesaPopStack5,MesaPopStack6;
%7,1777,130,MesaPopStack7,,MesaByte,MesaByteWord,,,,MesaByteHeld;
!147,1,MesaByteFetch;
!157,1,MesaPairFetch;
!160,1,MesaLIWReturn;
MesaByte: T_ IB, IDISP;
MesaByteHeld: IB_ LRSH1, L_ 0, BUS=0, :MesaFieldSplit; BUS=0, always true: IB is 0 now, so a new word is next.
MesaByteWord: XMAR_ L_ MPC+1;                      The branch was pending: the byte is in the next word.
MesaByteFetch: MPC_ L;
    T_ 177400;
    L_ MDANDT, T_ MD;
MesaByteSplit: T_ 377.T, IDISP;                    T: a word; its even byte is wanted, and IB gets the odd one.
    IB_ LLCY8, L_ 0+1, :MesaFieldSplit;
MesaPair: XMAR_ L_ MPC+1;
MesaPairFetch: MPC_ L, IDISP;
    T_ MD, :MesaLIWReturn;
;
; Splitting the operand byte.
; MesaSplit fetches alpha and puts its left four bits in INDEX and its right four in MASK; RETURN picks the return.
; There is no shift by four, so the left half's low three bits pick a word that loads them.
%1,1777,144,MesaSplitLow,MesaSplitHigh;
!170,1,MesaRILPReturn;
!217,1,MesaSplit0;
!237,1,MesaSplit1;
!257,1,MesaSplit2;
!277,1,MesaSplit3;
!317,1,MesaSplit4;
!337,1,MesaSplit5;
!357,1,MesaSplit6;
!377,1,MesaSplit7;
MesaSplit: RETURN_ L, L_ 0+1, :MesaSplitFetch;
MesaSplitWord: RETURN_ L, L_ 0, BUS=0;
MesaSplitFetch: IR_ 65413, :MesaByte;
MesaSplitByte: L_ 17ANDT;                          L: the right half.
MesaSplitRight: MASK_ M, L_ T, TASK;
    TEMP_ L;
    L_ TEMP, BUS;                                  BUS: bits 1-3 of alpha; the table's address has 1s for the rest.
    TEMP_ LLCY8, SH<0, :MesaSplit0;                SH<0: bit 0 of alpha.
MesaSplit0: L_ T_ 0, :MesaSplitLow;
MesaSplit1: L_ T_ 1, :MesaSplitLow;
MesaSplit2: L_ T_ 2, :MesaSplitLow;
MesaSplit3: L_ T_ 3, :MesaSplitLow;
MesaSplit4: L_ T_ 4, :MesaSplitLow;
MesaSplit5: L_ T_ 5, :MesaSplitLow;
MesaSplit6: L_ T_ 6, :MesaSplitLow;
MesaSplit7: L_ T_ 7, :MesaSplitLow;
MesaSplitHigh: L_ 10+T;                            Bit 0 was set: 8 more.
MesaSplitLow: SINK_ RETURN, TASK, BUS;
    INDEX_ M, :MesaRILPReturn;
;
; The pop's registers.
; One word for each stack register, picked by the old STKP; the return is delayed one word so the caller's TASK holds.
MesaPopStack0: L_ T_ STK0, IDISP, :MesaPopDone;
MesaPopStack1: L_ T_ STK1, IDISP, :MesaPopDone;
MesaPopStack2: L_ T_ STK2, IDISP, :MesaPopDone;
MesaPopStack3: L_ T_ STK3, IDISP, :MesaPopDone;
MesaPopStack4: L_ T_ STK4, IDISP, :MesaPopDone;
MesaPopStack5: L_ T_ STK5, IDISP, :MesaPopDone;
MesaPopStack6: L_ T_ STK6, IDISP, :MesaPopDone;
MesaPopStack7: L_ T_ STK7, IDISP;
MesaPopDone: SINK_ R0, :MesaFieldSplit;
;
; Pushing memory.
; The reference is started by the caller. MesaPushMemory returns to MesaNext and MesaPushMemoryWord to MesaNextWord.
!161,1,MesaJWReturn;
%1,1777,164,MesaPushMemory,MesaPushMemoryWord;
!440,1,MesaPush0;
MesaPushMemory: L_ STKP+1, IR_ STKP;               IR<- STKP: bits 0 and 5-7 are 0, so no dispatch.
    STKP_ L, T_ 0+1, :MesaPushMemoryRead;
MesaPushMemoryWord: L_ STKP+1, IR_ STKP;
    STKP_ L, T_ 0;
MesaPushMemoryRead: L_ T, SINK_ DISP, BUS;         SH=0 on L, 0 for MesaPushMemoryWord, renews the branch.
    L_ MD, TASK, SH=0, :MesaPush0;
;
; Pushing T.
!163,1,MesaPushDoubleAddress;
%1,1777,166,MesaStore,MesaStoreWord;
!171,1,MesaRIGPReturn;
%1,1777,172,MesaWILPReturn,MesaRXLPReturn;
%1,1777,174,MesaWXLPReturn,MesaFieldMask;
!441,1,MesaPush1;
%1,1777,442,MesaPush2,MesaPush3;
%3,1777,444,MesaPush4,MesaPush5,MesaPush6,MesaPush7;
!450,1,MesaPush8;
!471,1,MesaPushDouble9;
MesaPushT: L_ STKP+1, BUS, :MesaPushTStore;        T is pushed; a pending branch is kept.
MesaPushTWord: L_ STKP+1, BUS, :MesaPushTStoreWord; T is pushed, and the next word is wanted.
MesaPushTStore: STKP_ L, L_ T, TASK, :MesaPush0;
MesaPushTStoreWord: STKP_ L, L_ T, TASK, BUS=0;
MesaPush0: STK0_ M, :MesaNext;
MesaPush1: STK1_ M, :MesaNext;
MesaPush2: STK2_ M, :MesaNext;
MesaPush3: STK3_ M, :MesaNext;
MesaPush4: STK4_ M, :MesaNext;
MesaPush5: STK5_ M, :MesaNext;
MesaPush6: STK6_ M, :MesaNext;
MesaPush7: STK7_ M, :MesaNext;
MesaPush8: SINK_ R0, :MesaPushDouble9;             Overflow, a word later, as the caller's TASK allows nothing here.
;
; Pushing two words.
; MesaPushDouble pushes the word at T+alpha and the one after it, for an aligned code, whose alpha is in IB;
; MesaPushDoubleAt takes the offset in L. MesaPushDoubleHigh pushes L, then the word from memory, by the new STKP.
%1,1777,200,MesaPushDoubleByte,MesaPushDoubleWord;
%7,1777,460,MesaPushDoubleHigh,,MesaPushDouble2,MesaPushDouble3,MesaPushDouble4,MesaPushDouble5,MesaPushDouble6,
  MesaPushDouble7;
!470,1,MesaPushDouble8;
!472,1,MesaPushDouble10;
MesaPushDouble: MAR_ L_ IB+T, :MesaPushDoubleWord;
MesaPushDoubleAt: SINK_ IB, BUS=0;
    MAR_ L_ S0+T, :MesaPushDoubleByte;
MesaPushDoubleByte: IR_ 0, :MesaPushDoubleAddress; IR: ACSOURCE will OR 0, for MesaNext.
MesaPushDoubleWord: IR_ 2000;                      IR: ACSOURCE will OR 1, for MesaNextWord.
MesaPushDoubleAddress: TEMP_ L, :MesaPushDoubleLow;
MesaPushDoubleLow: L_ MD, TASK, :MesaPushDoubleKeep;
MesaPushClock: L_ CLOCK;                           RCLK: the clock's low word for memory's.
MesaPushDoubleKeep: HELD_ L;
    T_ 0+1;
    L_ STKP+T+1;
    MAR_ TEMP+1;
    STKP_ L;
    L_ HELD;
    SINK_ STKP, BUS;
MesaPushDoubleHigh: T_ MD, :MesaPushDoubleHigh;
MesaPushDouble2: STK0_ M, L_ T, TASK, ACSOURCE, :MesaPush1; ACSOURCE sees an S register, so it only dispatches.
MesaPushDouble3: STK1_ M, L_ T, TASK, ACSOURCE, :MesaPush2;
MesaPushDouble4: STK2_ M, L_ T, TASK, ACSOURCE, :MesaPush3;
MesaPushDouble5: STK3_ M, L_ T, TASK, ACSOURCE, :MesaPush4;
MesaPushDouble6: STK4_ M, L_ T, TASK, ACSOURCE, :MesaPush5;
MesaPushDouble7: STK5_ M, L_ T, TASK, ACSOURCE, :MesaPush6;
MesaPushDouble8: STK6_ M, L_ T, TASK, ACSOURCE, :MesaPush7;
MesaPushDouble9: T_ 2, :MesaKernelCall;            Stack error (2): overflow.
MesaPushDouble10: T_ 2, :MesaKernelCall;
;
; Memory at the top of the stack plus T.
; The top of the stack, already popped, plus T is a memory address, to push or, through IR, to store at. The old STKP
; picks the word; MesaAddTop itself, after a store of two words, returns to the store.
%17,1777,500,,MesaAddTop0,MesaAddTop1,MesaAddTop2,MesaAddTop3,MesaAddTop4,MesaAddTop5,MesaAddTop6,MesaAddTop7;
MesaAddTop0: MAR_ STK0+T, :MesaPushMemory;
MesaAddTop1: MAR_ STK1+T, :MesaPushMemory;
MesaAddTop2: MAR_ STK2+T, :MesaPushMemory;
MesaAddTop3: MAR_ STK3+T, :MesaPushMemory;
MesaAddTop4: MAR_ STK4+T, :MesaPushMemory;
MesaAddTop5: MAR_ STK5+T, :MesaPushMemory;
MesaAddTop6: MAR_ STK6+T, :MesaPushMemory;
MesaAddTop7: MAR_ STK7+T, :MesaPushMemory;
;
; Setting the stack pointer.
; An odd address absorbs dispatches; the branch that may be pending goes on to MesaNext.
!527,1,MesaSetStkp;
!537,1,MesaPushFull;
!1777,1,MesaStackUnderflow;
MesaSetStkp: STKP_ L, :MesaNext;
MesaPushFull: SINK_ R0, :MesaPushDouble9;          PUSH with the stack full.
MesaStackUnderflow: T_ 2, :MesaKernelCall;         STKP -1 on the BUS, or byte code 377B. Stack error (2): underflow.
;
; Storing the top of the stack.
; The reference is started by the caller. MesaStore returns to MesaNext and MesaStoreWord to MesaNextWord.
!215,1,MesaStoreDoubleAddress;
!216,1,MesaStoreDoubleAt;
%17,1777,540,MesaStoreEmpty,MesaStore0,MesaStore1,MesaStore2,MesaStore3,MesaStore4,MesaStore5,MesaStore6,MesaStore7;
MesaStore: L_ STKP-1, BUS;
MesaStoreAt: STKP_ L, TASK, :MesaStoreEmpty;
MesaStoreWord: L_ STKP-1, BUS;
MesaStoreAtWord: STKP_ L, TASK, BUS=0, :MesaStoreEmpty;
MesaStore0: MD_ STK0, :MesaNext;
MesaStore1: MD_ STK1, :MesaNext;
MesaStore2: MD_ STK2, :MesaNext;
MesaStore3: MD_ STK3, :MesaNext;
MesaStore4: MD_ STK4, :MesaNext;
MesaStore5: MD_ STK5, :MesaNext;
MesaStore6: MD_ STK6, :MesaNext;
MesaStore7: MD_ STK7, :MesaNext;
;
; Storing two words.
; MesaStoreDouble pops two words into the word at T+alpha and the one after it, the second first; MesaStoreDoubleAt
; takes the offset in L.
!500,1,MesaAddTop;
%17,1777,560,MesaStoreDoubleWord,MesaStoreDouble1,MesaStoreDouble2,MesaStoreDouble3,MesaStoreDouble4,MesaStoreDouble5,
  MesaStoreDouble6,MesaStoreDouble7,MesaStoreDouble8;
MesaStoreDouble: L_ T_ IB+T+1;
MesaStoreEmpty: IR_ 0, :MesaStoreDoubleAddress;    A store from an empty stack comes here too, and pops to STKP -1.
MesaStoreDoubleAt: L_ T_ S0+T+1;
    IR_ IB;                                        DISP: 0 when the next word is wanted.
MesaStoreDoubleAddress: TEMP_ L, MAR_ T;
MesaStoreDoubleWord: L_ STKP-1, BUS;
    STKP_ L, TASK, :MesaStoreDoubleWord;
MesaStoreDouble1: SINK_ R0, :MesaStackUnderflow;   One word only: underflow.
MesaStoreDouble2: MD_ STK1, :MesaStoreDoubleNext;
MesaStoreDouble3: MD_ STK2, :MesaStoreDoubleNext;
MesaStoreDouble4: MD_ STK3, :MesaStoreDoubleNext;
MesaStoreDouble5: MD_ STK4, :MesaStoreDoubleNext;
MesaStoreDouble6: MD_ STK5, :MesaStoreDoubleNext;
MesaStoreDouble7: MD_ STK6, :MesaStoreDoubleNext;
MesaStoreDouble8: MD_ STK7;
MesaStoreDoubleNext: SINK_ DISP, BUS=0;
MesaAddTop: MAR_ TEMP-1, :MesaStore;               The first word, at the address less 1.
;
; Jumps.
; A jump's distance is in bytes from the last byte of the jump. The unconditional codes take it less 1 in L, which makes
; it one from the even byte of the word at MPC+1. J2 to J9 and JB are also the returns of the equality jumps.
!225,1,MesaJumpByte;
!227,1,MesaJumpHalf;
%7,1777,230,,MesaJump,,,MesaJumpForward,MesaJumpBackward;
%3,1777,240,MesaJumpEven,MesaJumpToOdd,MesaNoCarry,MesaCarry;
!251,1,MesaUnequalTest;
%17,1777,260,,,,,MesaCompareAdd,MesaCompareSubtract,,MesaCompare,MesaNoCarryNoJump,MesaNoCarryJump,MesaCarryJump,
  MesaCarryNoJump;
%1,1777,306,MesaJIWOut,MesaJIWIn;
%17,1777,1600,MesaJ2,MesaJ3,MesaJ4,MesaJ5,MesaJ6,MesaJ7,MesaJ8,MesaJ9,MesaJB,MesaJW,MesaJEQ2,MesaJEQ3,MesaJEQ4,
  MesaJEQ5,MesaJEQ6,MesaJEQ7;
%17,1777,1620,MesaJEQ8,MesaJEQ9,MesaJEQB,MesaJNE2,MesaJNE3,MesaJNE4,MesaJNE5,MesaJNE6,MesaJNE7,MesaJNE8,MesaJNE9,
  MesaJNEB,MesaJLB,MesaJGEB,MesaJGB,MesaJLEB;
%7,1777,1640,MesaJULB,MesaJUGEB,MesaJUGB,MesaJULEB,MesaJZEQB,MesaJZNEB,,MesaJIW;
MesaJ2: L_ 1, :MesaJumpEvenCode;                   The distance less 1.
MesaJ3: L_ 2, :MesaJumpEvenCode;
MesaJ4: L_ 3, :MesaJumpEvenCode;
MesaJ5: L_ 4, :MesaJumpEvenCode;
MesaJ6: L_ 5, :MesaJumpEvenCode;
MesaJ7: L_ 6, :MesaJumpEvenCode;
MesaJ8: L_ 7, :MesaJumpEvenCode;
MesaJ9: L_ 10;
MesaJumpEvenCode: L_ S0-1, :MesaJumpHalf;          The code was the even byte: one byte less.
MesaJB: T_ IB;
MesaJumpByte: L_ 400ORT;                           Bit 7 of IR makes DISP extend the sign (3.4).
    IR_ S0;
    L_ DISP-1, :MesaJump;
MesaJW: IR_ 60110, :MesaPair;
MesaJWReturn: L_ 177777+T;
MesaJump: T_ 0+1, SH<0;                            L: the distance in bytes. SH<0: backward.
MesaJumpHalf: SINK_ S0, TASK, BUSODD, :MesaJumpForward; BUSODD: the target is the odd byte.
MesaJumpForward: TEMP_ LRSH1, :MesaJumpEven;       Half of it is words.
MesaJumpBackward: TEMP_ LMRSH1;                    MAGIC: T's 1 is the sign shifted in.
MesaJumpEven: T_ TEMP+1, :MesaNOOP;
MesaJumpToOdd: T_ TEMP+1, :MesaNextOdd;
; JZEQB and JZNEB: jump by alpha if the top of the stack, popped, is zero or isn't.
MesaJZEQB: SINK_ STK0, BUS=0;
    L_ STKP-1, TASK, :MesaNoCarry;
MesaJZNEB: SINK_ STK0, BUS=0;
    L_ STKP-1, TASK, :MesaJZNEBTaken;
MesaJZNEBTaken: STKP_ L, :MesaJB;
MesaSetStkpWord: STKP_ L, :MesaNextWord;           Not taken.
; JEQ2 to JEQ9 and JEQB: jump if the two words on the stack, popped, are equal. IR has the return, a jump.
MesaJEQ2: L_ T, IR_ 70531, :MesaEqual;
MesaJEQ3: L_ T, IR_ 60110, :MesaEqual;
MesaJEQ4: L_ T, IR_ 61000, :MesaEqual;
MesaJEQ5: L_ T, IR_ 61400, :MesaEqual;
MesaJEQ6: L_ T, IR_ 62000, :MesaEqual;
MesaJEQ7: L_ T, IR_ 62400, :MesaEqual;
MesaJEQ8: L_ T, IR_ 67000, :MesaEqual;
MesaJEQ9: L_ T, IR_ 63400;
MesaEqual: TEMP_ LRSH1, L_ T, :MesaCompare;        TEMP: 0 for a code at the even byte, 1 at the odd.
MesaEqualOdd: TEMP_ L, L_ T, :MesaCompare;
MesaEqualTest: L_ STKP-T-1;
MesaEqualNot: SINK_ TEMP, TASK, BUS, :MesaSetStkp; No jump. BUS: TEMP gives MesaNext or MesaNextWord.
MesaEqualJump: STKP_ L, IDISP, :MesaCompareJump;
MesaCompare: T_ STK1;                              SH=0 on the caller's L: 1 for the JEQs, 0 for the JNEs.
    L_ STK0-T, SH=0;
    T_ 0+1, SH=0, :MesaEqualTest;                  SH=0: the words are equal.
MesaCompareJump: SINK_ TEMP, BUS, :MesaJ2;         BUS: TEMP takes the jump past MesaJumpEvenCode for an odd code.
MesaJEQB: IR_ 64024, :MesaEqualOdd;
; JNE2 to JNE9 and JNEB, the same for unequal words.
MesaJNE2: L_ T, IR_ 70531, :MesaUnequal;
MesaJNE3: L_ T, IR_ 60110, :MesaUnequal;
MesaJNE4: L_ T, IR_ 61000, :MesaUnequal;
MesaJNE5: L_ T, IR_ 61400, :MesaUnequal;
MesaJNE6: L_ T, IR_ 62000, :MesaUnequal;
MesaJNE7: L_ T, IR_ 62400, :MesaUnequal;
MesaJNE8: L_ T, IR_ 67000, :MesaUnequal;
MesaJNE9: L_ T, IR_ 63400, :MesaUnequal;
MesaJNEB: IR_ 64024, :MesaUnequalOdd;
MesaUnequal: TEMP_ LRSH1, L_ 0, :MesaCompare;
MesaUnequalOdd: TEMP_ L, L_ 0, :MesaCompare;
MesaUnequalTest: L_ STKP-T-1;
MesaUnequalJump: STKP_ L, IDISP, :MesaCompareJump;
MesaUnequalNot: SINK_ TEMP, TASK, BUS, :MesaSetStkp;
; The ordered jumps by alpha. IR's low bit subtracts the first word from the top one (else its complement is added), and
; the 10B bit jumps on a carry (else on none).
MesaJLB: IR_ 10, :MesaCompareSigned;
MesaJGEB: IR_ 0, :MesaCompareSigned;
MesaJGB: IR_ 1, :MesaCompareSigned;
MesaJLEB: IR_ 11, :MesaCompareSigned;
MesaJULB: IR_ 10, :MesaCompareUnsigned;
MesaJUGEB: IR_ 0, :MesaCompareUnsigned;
MesaJUGB: IR_ 1, :MesaCompareUnsigned;
MesaJULEB: IR_ 11, :MesaCompareUnsigned;
MesaCompareSigned: T_ 77777, :MesaCompareOrder;    Adding 100000B to both words orders signed ones as unsigned.
MesaCompareUnsigned: T_ 177777;
MesaCompareOrder: L_ STK1+T+1;
    TEMP_ L;
    SINK_ DISP, BUSODD;
    T_ STK0+T+1, :MesaCompareAdd;
MesaCompareAdd: L_ TEMP-T-1, :MesaCompareCarry;
MesaCompareSubtract: L_ TEMP-T;
MesaCompareCarry: T_ 1;                            T 1, for STKP-2; loading T leaves ALUCY alone.
    L_ STKP-T-1, ALUCY;
    SINK_ DISP, SINK_ 10&DISP, TASK, BUS=0, :MesaNoCarry; BUS=0: jump on no carry.
MesaNoCarry: STKP_ L, :MesaNoCarryNoJump;          Also JZEQB's word that isn't zero.
MesaCarry: STKP_ L, :MesaCarryJump;
MesaNoCarryNoJump: L_ MPC+1, TASK, :MesaNextAt;
MesaNoCarryJump: T_ IB, :MesaJumpByte;
MesaCarryJump: T_ IB, :MesaJumpByte;
MesaCarryNoJump: L_ MPC+1, TASK, :MesaNextAt;
; JIW: jump by the word at C+alphabeta plus the index below the top of the stack, if the index is less than the top.
MesaJIW: L_ STKP-T-1, TASK;
    STKP_ L;
    T_ STK0;
    XMAR_ L_ MPC+1;
    MPC_ L;
    L_ STK1-T-1;
    SINK_ R0, ALUCY;                               ALUCY: the index is in range.
    T_ MD, :MesaJIWOut;
MesaJIWOut: L_ MPC+1, TASK, :MesaNextAt;
MesaJIWIn: L_ CP+T, TASK;
    HELD_ L;
    T_ HELD;
    XMAR_ STK0+T;
    SINK_ R0;
    L_ MD-1, :MesaJump;
;
; Loads.
; The local frame's base plus 6 is in LP and the global frame's plus 4 in GP, which put the first few locals and
; globals within reach of one word. An SH=0 on L renews the pending branch for MesaPushMemory.
!325,1,MesaStoreDoubleLocal;
%7,1777,1410,MesaLL0,MesaLL1,MesaLL2,MesaLL3,MesaLL4,MesaLL5,MesaLL6,MesaLL7;
%1,1777,1420,MesaLLB,MesaLLDB;
!1437,1,MesaLG0;
%17,1777,1440,MesaLG1,MesaLG2,MesaLG3,MesaLG4,MesaLG5,MesaLG6,MesaLG7,MesaLGB,MesaLGDB,,,,,,MesaLI0,MesaLI1;
%17,1777,1460,MesaLI2,MesaLI3,MesaLI4,MesaLI5,MesaLI6,MesaLIN1,MesaLINI,MesaLIB,MesaLIW,MesaLINB;
MesaLL0: MAR_ LP-T-1, :MesaPushMemory;             Local 0, the word after the frame's four words of overhead.
MesaLL1: MAR_ LP-1, :MesaPushMemory;
MesaLL2: MAR_ LP, :MesaPushMemory;
MesaLL3: MAR_ LP+T, :MesaPushMemory;               T is 1 from instruction fetch.
MesaLL4: MAR_ LP+T+1, :MesaPushMemory;
MesaLL5: T_ 3, SH=0, :MesaLL3;
MesaLL6: T_ 4, SH=0, :MesaLL3;
MesaLL7: T_ 5, SH=0, :MesaLL3;
MesaLLB: IR_ 62000, :MesaByte;
MesaLLBReturn: T_ 177771+T+1, SH=0, :MesaLL3;      -6, for LP.
MesaLLDB: T_ LP;
MesaLoadDouble: T_ 177771+T+1, :MesaPushDouble;
MesaLG0: MAR_ GP-1, :MesaPushMemory;
MesaLG1: MAR_ GP, :MesaPushMemory;
MesaLG2: MAR_ GP+T, :MesaPushMemory;
MesaLG3: MAR_ GP+T+1, :MesaPushMemory;
MesaLG4: T_ 3, SH=0, :MesaLG2;
MesaLG5: T_ 4, SH=0, :MesaLG2;
MesaLG6: T_ 5, SH=0, :MesaLG2;
MesaLG7: T_ 6, SH=0, :MesaLG2;
MesaLGB: IR_ 62400, :MesaByte;
MesaLGBReturn: T_ 177773+T+1, SH=0, :MesaLG2;      -4, for GP.
MesaLGDB: T_ GP+T+1, :MesaLoadDouble;              GP+2 stands in for LP.
MesaLI0: L_ STKP+1, BUS, :MesaPushZero;
MesaLI1: L_ STKP+1, BUS, :MesaPushTStore;
MesaLI2: T_ 2, :MesaPushT;
MesaLI3: T_ 3, :MesaPushT;
MesaLI4: T_ 4, :MesaPushT;
MesaLI5: T_ 5, :MesaPushT;
MesaLI6: T_ 6, :MesaPushT;
MesaPushZero: STKP_ L, L_ 0, TASK, :MesaPush0;
MesaPushZeroWord: STKP_ L, L_ 0, TASK, BUS=0, :MesaPush0;
MesaLIN1: T_ 177777, :MesaPushT;
MesaLINI: T_ 100000, :MesaPushT;
MesaLIB: IR_ 61000, :MesaByte;
MesaLINB: IR_ 65406, :MesaByte;
MesaLINBReturn: T_ 177400ORT, :MesaPushT;
MesaLIW: IR_ 0, :MesaPair;
MesaLIWReturn: L_ STKP+1, BUS, :MesaPushTStoreWord;
;
; Stores.
!331,1,MesaPut;
%1,1777,1422,MesaSL0,MesaSL1;
%3,1777,1424,MesaSL2,MesaSL3,MesaSL4,MesaSL5;
%7,1777,1430,MesaSL6,MesaSL7,MesaSLB,MesaPL0,MesaPL1,MesaPL2,MesaPL3;
!1451,1,MesaSG0;
%1,1777,1452,MesaSG1,MesaSG2;
%1,1777,1454,MesaSG3,MesaSGB;
%1,1777,1562,MesaSLDB,MesaSGDB;
MesaSL0: MAR_ LP-T-1, :MesaStore;
MesaSL1: MAR_ LP-1, :MesaStore;
MesaSL2: MAR_ LP, :MesaStore;
MesaSL3: MAR_ LP+T, :MesaStore;
MesaSL4: MAR_ LP+T+1, :MesaStore;
MesaSL5: T_ 3, SH=0, :MesaSL3;
MesaSL6: T_ 4, SH=0, :MesaSL3;
MesaSL7: T_ 5, SH=0, :MesaSL3;
MesaSLB: IR_ 67000, :MesaByte;
MesaSLBReturn: T_ 177771+T+1, SH=0, :MesaSL3;
MesaSLDB: T_ LP;
MesaStoreDoubleLocal: T_ 177771+T+1, :MesaStoreDouble;
MesaSG0: MAR_ GP-1, :MesaStore;
MesaSG1: MAR_ GP, :MesaStore;
MesaSG2: MAR_ GP+T, :MesaStore;
MesaSG3: MAR_ GP+T+1, :MesaStore;
MesaSGB: IR_ 63400, :MesaByte;
MesaSGBReturn: T_ 177773+T+1, SH=0, :MesaSG2;
MesaSGDB: T_ GP+T+1, :MesaStoreDoubleLocal;
; PL0 to PL3 store the top of the stack and leave it there.
MesaPL0: MAR_ LP-T-1, SH=0, :MesaPut;
MesaPL1: MAR_ LP-1, SH=0, :MesaPut;
MesaPL2: MAR_ LP, SH=0, :MesaPut;
MesaPL3: MAR_ LP+T, SH=0;
MesaPut: L_ STKP, BUS, :MesaStoreAt;               STKP goes back unchanged.
;
; Two operands.
; MesaTwo pops the top of the stack into T and the word under it into L, for the return in IR and T, and leaves the
; push of a result pending on the caller's next word. Entered with the branch pending, it sets IR so that ACSOURCE
; ORs 1 (MesaNextWord) at the end.
%1,1777,332,MesaTwo,MesaTwoWord;
!334,1,MesaTwoStkp;
%7,1777,620,MesaTwoIr,MesaTwo1,MesaTwo2,MesaTwo3,MesaTwo4,MesaTwo5,MesaTwo6,MesaTwo7;
!1000,1,MesaADDReturn;
MesaTwo: L_ T_ STKP-1;
MesaTwoStkp: STKP_ L, L_ T;
    L_ S0-1, TASK, BUS;                            BUS: STKP less 1 picks the pair.
MesaTwoPush: TEMP2_ L, :MesaTwoIr;                 TEMP2 picks the result's push.
MesaTwoWord: L_ 2000ORT;
MesaTwoIr: IR_ S0, :MesaTwo;
MesaTwo1: T_ STK1;
    L_ STK0, :MesaTwoReturn;
MesaTwo2: T_ STK2;
    L_ STK1, :MesaTwoReturn;
MesaTwo3: T_ STK3;
    L_ STK2, :MesaTwoReturn;
MesaTwo4: T_ STK4;
    L_ STK3, :MesaTwoReturn;
MesaTwo5: T_ STK5;
    L_ STK4, :MesaTwoReturn;
MesaTwo6: T_ STK6;
    L_ STK5, :MesaTwoReturn;
MesaTwo7: T_ STK7;
    L_ STK6;
MesaTwoReturn: SINK_ DISP, BUS;                    BUS: the return.
    SINK_ TEMP2, BUS, :MesaADDReturn;              BUS: the push, for the word after the return's.
;
; Arithmetic and logic.
!350,1,MesaADD01Push;
!354,1,MesaMultiplySwitch;
%17,1777,360,,,MesaShiftLeft,MesaShiftRight,MesaShiftOne,MesaShiftDone,,MesaMultiply,MesaShiftOneRight,
  MesaShiftOneLeft,,MesaShiftPush;
!404,1,MesaCheckRange;
!407,1,MesaPushL;
%1,1777,416,MesaMultiplyCall,MesaDivideCall;
!427,1,MesaShiftCount;
!437,1,MesaBNDCKTest;
%3,1777,674,,MesaDivideOverflow,MesaMultiplyDone;
!1001,1,MesaSUBReturn;
%1,1777,1002,MesaANDReturn,MesaORReturn;
%3,1777,1004,MesaXORReturn,MesaMULReturn,MesaDIVReturn,MesaLDIVReturn;
!1010,1,MesaSHIFTReturn;
!1022,1,MesaBNDCKReturn;
%3,1777,1570,,MesaNILCK,,MesaBNDCK;
%7,1777,1650,MesaADD,MesaSUB,MesaMUL,,MesaDIV,MesaLDIV;
%17,1777,1660,MesaAND,MesaOR,MesaXOR,MesaSHIFT,MesaDADD,MesaDSUB,MesaDCOMP,MesaDUCOMP,MesaADD01;
MesaADD: T_ IR_ 0, :MesaTwo;
MesaADDReturn: L_ S0+T, TASK, ACSOURCE, :MesaPush0; ACSOURCE: MesaNext, or MesaNextWord.
MesaADD01: T_ STK1-1;                              ADD when the stack holds just the two words.
    T_ STK0+T+1, SH=0;
MesaADD01Push: L_ STKP-1, :MesaPushTStore;
MesaSUB: T_ IR_ 1, :MesaTwo;
MesaSUBReturn: L_ S0-T, TASK, ACSOURCE, :MesaPush0;
MesaAND: T_ IR_ 2, :MesaTwo;
MesaANDReturn: L_ S0ANDT, TASK, ACSOURCE, :MesaPush0;
MesaOR: T_ IR_ 3, :MesaTwo;
MesaORReturn: L_ S0ORT, TASK, ACSOURCE, :MesaPush0;
MesaXOR: T_ IR_ 4, :MesaTwo;
MesaXORReturn: L_ S0XORT, TASK, ACSOURCE, :MesaPush0;
; MUL, DIV and LDIV run in ROM0's subroutines (the manual's 9.2.1), with the operands in AC0 to AC2, and come back at
; 676B, or 675B for a quotient that overflows. The high half of the product, or the remainder, stays above the stack's
; top, where PUSH finds it.
MesaMUL: T_ IR_ 5, :MesaTwo;
MesaMULReturn: RETURN_ L, L_ T;                    AC1.
MesaMultiply: MX_ L, L_ 0;                         AC2.
MesaMultiplyCall: FIELD_ L, T_ 0+1, :MesaMultiplySwitch; AC0 0. T 1: return at 676B.
MesaDivideCall: FIELD_ L, T_ 0, BUS=0;             T 0: return at 675B. BUS=0 on R's load is always true: DIV.
MesaMultiplySwitch: L_ 177675+T, SWMODE, :MesaToMultiply;
MesaToMultiply: PC_ L, :MesaRom0Multiply;
MesaToDivide: PC_ L, :MesaRom0Divide;
MesaDivideOverflow: SINK_ R0;                      No quotient; nothing is done about it.
MesaMultiplyDone: T_ RETURN;                       AC1, the low word or the quotient.
    L_ STKP+1;
    L_ T, SINK_ S0, BUS;
    T_ FIELD, :MesaPushDoubleHigh;                 AC0, the high word or the remainder.
MesaDIV: T_ IR_ 6, :MesaTwo;
MesaDIVReturn: RETURN_ L, L_ T, BUS=0, :MesaMultiply;
MesaLDIV: IR_ 65407, :MesaPopStack;
MesaLDIVDivisor: MX_ L;
    T_ IR_ 7, :MesaTwo;
MesaLDIVReturn: RETURN_ L, L_ T, IR_ 0, :MesaDivideCall;
; SHIFT: the word under the top shifted left by the top, or right if that is negative, one bit a turn.
MesaSHIFT: T_ IR_ 10, :MesaTwo;
MesaSHIFTReturn: TEMP_ L, L_ T, TASK;
MesaShiftCount: COUNT_ L;
    L_ T_ COUNT;
    L_ 0-T, SH<0;                                  SH<0: a negative count, a right shift.
    IR_ 60110, :MesaShiftLeft;                     IR: IDISP will be 1, a left shift.
MesaShiftLeft: L_ 37ANDT, TASK, :MesaShiftMasked;
MesaShiftRight: T_ IR_ 37;                         IR: IDISP will be 0.
    L_ S0ANDT, TASK, :MesaShiftMasked;
MesaShiftMasked: COUNT_ L;
MesaShiftLoop: L_ COUNT-1, BUS=0;                  BUS=0: no more.
    COUNT_ L, IDISP, :MesaShiftOne;
MesaShiftOne: L_ TEMP, TASK, :MesaShiftOneRight;
MesaShiftOneRight: TEMP_ LRSH1, :MesaShiftLoop;
MesaShiftOneLeft: TEMP_ LLSH1, :MesaShiftLoop;
MesaShiftDone: SINK_ TEMP2, BUS;
MesaShiftPush: L_ TEMP, TASK, :MesaPush0;
; Double-precision codes run in the RAM's part of the microcode, which L picks.
MesaDADD: L_ 4, SWMODE, :MesaDoubleInRam;
MesaDSUB: L_ 5, SWMODE, :MesaDoubleInRam;
MesaDCOMP: L_ 6, SWMODE, :MesaDoubleInRam;
MesaDUCOMP: L_ 7, SWMODE;
MesaDoubleInRam: SINK_ S0, TASK, BUS, :MesaRamRoutine; BUS: L picks the RAM's routine, from 410B on.
; NILCK and BNDCK trap when the top of the stack is 0, or when the word under it isn't less.
MesaNILCK: L_ 17, :MesaPopFor;
MesaNILCKReturn: T_ 1, SH=0;                       SH=0: a zero.
MesaCheckRange: L_ STKP+T, :MesaInRange;
MesaInRange: SINK_ IB, TASK, BUS=0, :MesaSetStkp;
MesaOutOfRange: T_ 17+T+1, :MesaKernelCall;        Bounds fault (20B), or pointer fault (21B) from NILCK.
MesaBNDCK: T_ IR_ 22, :MesaTwo;
MesaBNDCKReturn: L_ S0-T;
MesaBNDCKTest: T_ 0, ALUCY, :MesaCheckRange;       ALUCY: not in range.
;
; Reads.
%3,1777,420,MesaGo,,,MesaIndirectFrame;
%1,1777,452,MesaRIL0Byte,MesaRIL0Word;
%17,1777,1500,MesaR0,MesaR1,MesaR2,MesaR3,MesaR4,MesaRB,,,,,,,MesaRDB,MesaRD0;
%7,1777,1520,,,MesaRXLP,,MesaRILP,MesaRIGP,,MesaRIL0;
MesaR0: T_ 0, SH=0, :MesaRBReturn;
MesaR1: T_ 1, SH=0, :MesaRBReturn;
MesaR2: T_ 2, SH=0, :MesaRBReturn;
MesaR3: T_ 3, SH=0, :MesaRBReturn;
MesaR4: T_ 4, SH=0, :MesaRBReturn;
MesaRB: IR_ 66400, :MesaByte;
MesaRBReturn: L_ STKP-1, BUS;                      BUS: MesaAddTop's word.
MesaRead: STKP_ L, :MesaAddTop;
MesaReadWord: STKP_ L, BUS=0, :MesaAddTop;
MesaRDB: IR_ 65410, :MesaPopStack;
MesaRD0: IR_ 65412, :MesaPopStack;
MesaRD0Return: L_ 0, :MesaPushDoubleAt;
; RILP and RIGP read through a pointer in the first 16 locals or globals (alpha's left half) with an offset (its right
; half); RXLP adds the top of the stack, too.
MesaRILP: L_ 0, :MesaSplit;
MesaRILPReturn: T_ LP, :MesaIndirect;
MesaRIGP: L_ 1, :MesaSplit;
MesaRIGPReturn: T_ GP+1;                           GP+1 stands in for LP.
MesaIndirect: IR_ 0;
MesaIndirectFrame: T_ 177775+T+1;                  IR picks the push or the store.
    MAR_ INDEX+T;
    L_ MASK;
MesaIndirectPointer: T_ MD, IDISP;
    MAR_ S0+T, :MesaPushMemory;
MesaRIL0: MAR_ LP-T-1;
MesaRIL0Byte: L_ IR_ 0, :MesaIndirectPointer;
MesaRIL0Word: L_ 60110ANDT, IR_ 60110, :MesaIndirectPointer;
MesaRXLP: L_ 3, :MesaSplit;
MesaRXLPReturn: IR_ 65414, :MesaPopStack;
MesaRXLPIndex: L_ MASK+T, TASK;
    MASK_ M, :MesaRILPReturn;
;
; Writes.
%7,1777,430,MesaXferLocal,MesaXfer,MesaLeaveSaved,MesaPORTOSaved,MesaLSTSaved,MesaALLOCTrap;
%3,1777,454,MesaWrite,MesaWriteWord,,MesaWriteAt;
!477,1,MesaWSBAddress;
!517,1,MesaWS0Address;
!557,1,MesaWSDBAddress;
%1,1777,1014,MesaWSBReturn,MesaWS0Return;
!1020,1,MesaWSDBReturn;
%1,1777,1506,MesaW0,MesaW1;
%1,1777,1510,MesaW2,MesaWB;
%1,1777,1516,MesaWDB,MesaWD0;
!1523,1,MesaWXLP;
!1526,1,MesaWILP;
%3,1777,1530,MesaWS0,MesaWSB,,MesaWSDB;
MesaW0: T_ 0, :MesaWrite;
MesaW1: T_ 1, :MesaWrite;
MesaW2: T_ 2;
MesaWrite: IR_ 61000, :MesaWriteTo;                IR: MesaStore...
MesaWriteWord: IR_ 61400;                          ...or MesaStoreWord.
MesaWriteTo: L_ STKP-1, BUS, :MesaWriteAt;
MesaWriteAt: STKP_ L, IDISP, :MesaAddTop;
MesaWB: IR_ 63000, :MesaByte;
MesaWBReturn: SINK_ R0, :MesaWrite;
MesaWSB: T_ IR_ 14, :MesaTwoWord;
MesaWSBReturn: L_ T, T_ S0;
MesaWSBAddress: MAR_ IB+T;
MesaWriteSwapped: TEMP_ L;
MesaWriteSwappedWord: L_ STKP-1;
    MD_ TEMP;
    SINK_ ACSOURCE, TASK, :MesaSetStkp;
MesaWS0: T_ IR_ 15, :MesaTwo;
MesaWS0Return: L_ T, T_ S0;
MesaWS0Address: MAR_ T, SINK_ R0, :MesaWriteSwapped;
MesaWILP: L_ 2, :MesaSplit;
MesaWILPReturn: IR_ 61000;
    T_ LP, :MesaIndirectFrame;
MesaWXLP: L_ 4, :MesaSplit;
MesaWXLPReturn: IR_ 65415, :MesaPopStack;
MesaWXLPIndex: L_ MASK+T, TASK;
    MASK_ M, :MesaWILPReturn;
MesaWDB: IR_ 65411, :MesaPopStack;
MesaWD0: L_ 6, TASK, :MesaPopFor;
MesaWD0Return: L_ 0, :MesaStoreDoubleAt;
MesaWSDB: IR_ 65404, :MesaPopStack;
MesaWSDBTop: RETURN_ L;
    T_ IR_ 20, :MesaTwoWord;
MesaWSDBReturn: L_ T, T_ S0;
MesaWSDBAddress: MAR_ T_ IB+T+1;
    TEMP_ L, L_ T;
    TEMP2_ L, TASK;
    MD_ RETURN;
    MAR_ TEMP2-1, :MesaWriteSwappedWord;
;
; Long pointers.
; RBL and WBL read and write through a pointer of two words, the high one a value for the bank register at 177740B (the
; Alto II XM, 2.3): it goes there for the one reference and the old value comes back after.
!515,1,MesaLong;
%3,1777,520,MesaLongByte,MesaLongByteWord,,MesaLongAlpha;
%3,1777,530,MesaLongRead,MesaLongWrite,MesaLongWriteData;
!577,1,MesaLongBank;
%7,1777,600,MesaLongDone,MesaRBLDone,,MesaWBLDone,,,,MesaLongReference;
!1023,1,MesaLongPointer;
!1024,1,MesaLongWriteReturn;
!1537,1,MesaRBL;
!1540,1,MesaWBL;
MesaRBL: L_ S0ANDNOTT, T_ S0, SH=0, :MesaLong;     L 0, T: L as it was on entry.
MesaWBL: L_ T, T_ S0, SH=0;                        L 1.
MesaLong: ENTRY_ M, L_ T, :MesaLongByte;
MesaLongByte: IR_ 65417, :MesaByte;
MesaLongByteWord: IR_ 65417, :MesaByteWord;
MesaLongReturn: L_ T, IR_ 23;
MesaLongAlpha: ALPHA_ M, :MesaTwo;
MesaLongPointer: MAR_ 177740;
MesaLongBank: L_ T, T_ S0;
    TEMP_ L;
    L_ ALPHA+T;
    T_ MD;
    MAR_ 177740;
    FRAME_ M, L_ T;
    HELD_ L, TASK;
    MD_ TEMP;                                      The pointer's bank.
MesaLongReference: XMAR_ FRAME;                    XMAR uses the alternate bank.
    L_ ENTRY+1, BUS;                               BUS: ENTRY picks the read or the write.
    ENTRY_ M, L_ T, :MesaLongRead;
MesaLongRead: T_ MD, :MesaLongRestore;
MesaLongWrite: IR_ 24, :MesaTwo;
MesaLongWriteReturn: T_ S0, :MesaLongReference;
MesaLongWriteData: MD_ S0;
MesaLongRestore: MAR_ 177740;
    SINK_ ENTRY, BUS;
MesaLongDone: MD_ HELD, :MesaLongDone;             BUS: ENTRY is 1 for RBL and 3 for WBL.
MesaRBLDone: L_ TEMP2+1, BUS, :MesaPushTStore;
MesaWBLDone: L_ TEMP2, TASK, :MesaSetStkp;
;
; One operand.
!1653,1,MesaDBL;
%1,1777,1656,MesaNEG,MesaINC;
MesaINC: IR_ 66000, :MesaPopStack;
MesaINCReturn: T_ 0+T+1, :MesaPushT;
MesaNEG: L_ 11, TASK, :MesaPopFor;
MesaNEGReturn: L_ 0-T, :MesaPushL;
MesaDBL: IR_ 65405, :MesaPopStack;
MesaDBLReturn: L_ S0+T;
MesaPushL: T_ S0, :MesaPushT;                      Also an entry from the RAM's microcode.
;
; The stack.
!552,1,MesaEXCHPush;
%3,1777,554,MesaStringStkp,,MesaStringIndex;
!572,1,MesaStringHalf;
!574,1,MesaStringWord;
!1011,1,MesaEXCHReturn;
%1,1777,1472,MesaLADRB,MesaGADRB;
%3,1777,1564,MesaPUSH,MesaPOP,MesaEXCH;
!1570,1,MesaDUP;
MesaPUSH: L_ STKP+1, BUS;
    SINK_ IB, TASK, BUS=0, :MesaSetStkp;
MesaPOP: L_ STKP-1, TASK, SH=0, :MesaSetStkp;
MesaDUP: IR_ 61000;
    L_ STKP, TASK, BUS, :MesaPopAt;
MesaEXCH: IR_ 11;
    L_ STKP-1, :MesaEXCHPush;
MesaEXCHPush: L_ S0+1, TASK, BUS, :MesaTwoPush;
MesaEXCHReturn: L_ T, T_ S0, :MesaPushDoubleHigh;
MesaLADRB: IR_ 64024, :MesaByte;
MesaLADRBReturn: T_ 177771+T+1;
    L_ LP+T, :MesaPushL;
MesaGADRB: IR_ 64400, :MesaByte;
MesaGADRBReturn: T_ 177773+T+1;
    L_ GP+T, :MesaPushL;
;
; Strings.
; RSTR and WSTR read and write a byte of a string: the base under the top of the stack, the byte's number on top, and
; alpha the offset. MesaString leaves the word's reference started and the byte's mask in L and MASK.
%1,1777,604,MesaWriteFieldCycle,MesaWriteFieldDone;
%7,1777,610,MesaStringEven,MesaStringOdd,MesaFieldCycled,,MesaRSTRWord,MesaWSTRWord,,MesaString;
%7,1777,630,MesaRSTROdd,MesaRSTREven,MesaRSTRPush,,MesaWSTROdd,MesaWSTREven;
%1,1777,1012,MesaRSTRReturn,MesaWSTRReturn;
%1,1777,1520,MesaRSTR,MesaWSTR;
MesaRSTR: T_ IR_ 12, :MesaTwo;
MesaRSTRReturn: TEMP_ L, :MesaString;
MesaRSTRWord: L_ MDANDT, TASK;
MesaRSTROdd: TEMP_ L, :MesaRSTRPush;
MesaRSTREven: TEMP_ LLCY8;
MesaRSTRPush: T_ TEMP, :MesaPushTWord;
MesaString: L_ STKP-1;
MesaStringStkp: STKP_ L;
MesaStringIndex: L_ IB+T;
MesaStringHalf: SINK_ S0, TASK, BUSODD;            BUSODD: the odd byte.
MesaStringWord: COUNT_ LRSH1, :MesaStringEven;
MesaStringEven: L_ 177400, :MesaStringMask;
MesaStringOdd: L_ 377;
MesaStringMask: T_ TEMP;
    MAR_ COUNT+T;
    T_ S0;
    SINK_ DISP, BUSODD;                            BUSODD: IR's return, 12B or 13B.
    MASK_ M, SH<0, :MesaRSTRWord;
MesaWSTR: T_ IR_ 13, :MesaTwo;
MesaWSTRReturn: TEMP_ L, :MesaString;
MesaWSTRWord: L_ MDANDNOTT;                        The word without the byte.
MesaWSTROdd: TEMP2_ L, L_ 0, TASK, :MesaPopFor;
MesaWSTREven: TEMP2_ L, L_ 0+1, TASK, :MesaPopFor;
MesaWSTREvenByte: HELD_ LLCY8;
    T_ HELD;
MesaWSTRByte: T_ MASK.T;
    L_ TEMP2ORT;
    T_ TEMP;
    MAR_ COUNT+T;
    SINK_ R0, TASK;
    MD_ S0, :MesaNextWord;
;
; Fields.
; RF and WF and their relatives read and write a field of a word: the pointer on the stack plus alpha is the word, and
; beta gives the field, as the bits to the left of it and its length less 1. ROM0's RAMCYCX (9.2.1) cycles the word to
; bring the field to the right, and MASKTAB (460B) holds the masks. TEMP2 says which: 0 read, 1 write, 2 read from
; the code segment.
%1,1777,646,MesaReadField,MesaWriteField;
!657,1,MesaField;
%17,1777,660,,,MesaFieldBytes,MesaFieldBytesHeld,,MesaFieldBytesSplit,MesaFieldBytesAlpha,,,MesaFieldWord,,
  MesaFieldCode;
!713,1,MesaBITBLTInterrupted;
!714,1,MesaBITBLTDone;
%1,1777,1016,MesaWSFReturn,MesaWFReturn;
!1021,1,MesaWFSReturn;
%1,1777,1512,MesaRF,MesaWF;
!1532,1,MesaWSF;
%3,1777,1534,MesaRFC,MesaRFS,MesaWFS;
MesaRF: IR_ 65074, :MesaPopStack;
MesaRFReturn: L_ 0, :MesaField;
MesaReadField: T_ MASK.T, :MesaPushTWord;
MesaWF: T_ IR_ 17, :MesaTwo;
MesaWFReturn: FIELD_ L, L_ 0+1, :MesaField;
MesaWriteField: T_ MASK;                           L: the word cycled; clear the field...
    L_ S0ANDNOTT;
    TEMP_ L;
    T_ FIELD.T;
    L_ TEMPORT, TASK;                              ...put the new one in...
    HELD_ L;
    T_ INDEX, BUS=0;                               BUS=0: INDEX 0, no cycle to undo.
    L_ 605, :MesaWriteFieldCycle;
MesaWriteFieldCycle: PC_ L;                        ...and cycle on, to 20B in all. PC: back at MesaWriteFieldDone.
    L_ 20-T, SWMODE;
    T_ HELD, :MesaRom0Cycle;
MesaWriteFieldDone: MAR_ FRAME;
    L_ STKP-1;
    MD_ HELD, TASK, :MesaSetStkpWord;
MesaWSF: T_ IR_ 16, :MesaTwo;
MesaWSFReturn: L_ T, T_ S0, :MesaWFReturn;
MesaRFS: L_ 12, TASK, :MesaPopFor;
MesaRFSBytes: TEMP_ L;
    L_ 13, TASK, :MesaPopFor;
MesaRFSPointer: L_ 0, BUS=0, :MesaField;
MesaWFS: L_ 14, TASK, :MesaPopFor;
MesaWFSBytes: TEMP_ L;
    T_ IR_ 21, :MesaTwo;
MesaWFSReturn: FIELD_ L, L_ 0+1, BUS=0, :MesaField;
MesaRFC: L_ 16, TASK, :MesaPopFor;
MesaRFCReturn: L_ CP+T;
    T_ S0;
    L_ 2;
MesaField: TEMP2_ L, L_ T, IR_ 0, TASK;
MesaFieldBytes: FRAME_ M, :MesaByteWord;
MesaFieldBytesHeld: FRAME_ M;                      RFS and WFS have alpha and beta in TEMP.
MesaFieldBytesSplit: T_ 177400;
MesaFieldBytesAlpha: L_ TEMPANDT, T_ TEMP, :MesaByteSplit;
MesaFieldSplit: L_ 5;                              T: beta. The bits to its left go to INDEX, its length less 1 to MASK.
    RETURN_ L, :MesaSplitByte;
MesaFieldMask: T_ MASK;
    MAR_ 460+T;
    T_ INDEX+T+1;                                  The bits to its left and its length: the cycle to its right.
    L_ 17ANDT;
    INDEX_ M;
    L_ MD, TASK;
    MASK_ M;
    SINK_ TEMP2, BUS;
    T_ FRAME, :MesaFieldWord;
MesaFieldWord: MAR_ L_ IB+T, :MesaFieldAddress;
MesaFieldCode: XMAR_ IB+T, :MesaFieldCycle;
MesaFieldAddress: FRAME_ M;
MesaFieldCycle: L_ 612;                            PC: back at MesaFieldCycled.
    PC_ L;
    T_ MD, SWMODE;
    L_ INDEX, :MesaRom0Cycle;
MesaFieldCycled: SINK_ TEMP2, BUSODD;
    L_ T_ HELD, :MesaReadField;
;
; Frames.
; Mesa's local frames come from lists of free ones by size: the allocation vector at 1000B has one list head for each
; size index. The low two bits of a head or link say what it is: 0 a free frame, 1 an empty list, 2 or 3 another size
; index (times 4) to try. MesaAllocate takes the size index in T and leaves the frame in L, T and FRAME.
%1,1777,716,MesaALLOCDone,MesaXferAllocated;
%7,1777,720,MesaALLOCFailed,MesaXferNoFrame,,,MesaAllocateFrame,MesaAllocateNone,MesaAllocateOther,MesaAllocateOther3;
%7,1777,750,MesaReturnFreed,MesaFREEDone,MesaLSTFFreed,,,,,MesaFreeIndex;
%3,1777,764,,MesaSavePc,,MesaXferLocalLink;
%1,1777,776,MesaDSTLinks,MesaLeaveDone;
%1,1777,1750,MesaDESCB,MesaDESCBS;
%1,1777,1756,MesaALLOC,MesaFREE;
MesaAllocate: L_ 777+T+1, TASK;                    IR picks the return, ALLOC's or MesaXferProcedure's.
    ENTRY_ M;
    MAR_ L_ ENTRY;
    T_ 3;
    L_ MDANDT, T_ MD;
    TEMP_ L, MAR_ L_ T;
    SINK_ TEMP, BUS;                               BUS: the head's low two bits.
    FRAME_ M, :MesaAllocateFrame;
MesaAllocateFrame: L_ MD, TASK;                    The frame's first word, the next free frame, is the new head.
    TEMP_ L;
    MAR_ ENTRY;
    L_ T_ FRAME, IDISP;
    MD_ TEMP, :MesaALLOCDone;
MesaAllocateNone: L_ TEMP2, TASK, IDISP;           IDISP: the failure returns.
    TEMP2_ LLSH1, :MesaALLOCFailed;
MesaAllocateOther: TEMP_ LRSH1, :MesaAllocateShift; The other list's index is the head less its low two bits, over 4.
MesaAllocateOther3: TEMP_ LRSH1;                   3 is treated as 2.
MesaAllocateShift: L_ TEMP, TASK;
    TEMP_ LRSH1;
    T_ TEMP, :MesaAllocate;
; MesaFreeFrame puts FRAME back on the list that the word before it, its size index, names.
MesaFreeFrame: MAR_ FRAME-1;
MesaFreeIndex: SINK_ R0;
    T_ MD;
    MAR_ L_ 777+T+1;
    ENTRY_ M;
    L_ MD;
    MAR_ FRAME;
    TEMP_ L, TASK;
    MD_ TEMP;
    MAR_ ENTRY;
    SINK_ R0, TASK, IDISP;                         IDISP: the return.
    MD_ FRAME, :MesaReturnFreed;
MesaALLOC: L_ 7, TASK, :MesaPopFor;
MesaALLOCReturn: TEMP2_ LLSH1, IR_ 0, :MesaAllocate;
MesaALLOCDone: L_ STKP+1, BUS, :MesaPushTStore;
MesaALLOCFailed: IR_ 62400, :MesaSavePc;           IR: Savepc's return is MesaALLOCTrap.
MesaALLOCTrap: L_ TEMP2, TASK;
MesaAllocationTrap: ATP_ M;
    T_ 6, :MesaTrap;
MesaFREE: L_ 10, TASK, :MesaPopFor;
MesaFREEReturn: FRAME_ M, TASK;
    IR_ 60110, :MesaFreeFrame;
MesaFREEDone: SINK_ R0, :MesaNext;
; DESCB and DESCBS push a procedure descriptor: the global frame's table index, from its first word, with 2 alpha + 1.
MesaDESCB: T_ GP;
    T_ 177773+T+1;
MesaDescriptor: MAR_ 0+T;
    T_ 177600;
    T_ MD.T;
    L_ IB+T, T_ IB;
    T_ S0+T+1, :MesaPushTWord;
MesaDESCBS: L_ 15, TASK, :MesaPopFor;
;
; Saving the PC.
; MesaSavePc stores MPC, relative to the code segment, in the local frame's second word: positive for the even byte,
; negative for the odd one. LP and MY get the frame's address without its offset of 6, and IR picks the return.
!1026,1,MesaSavePcTest;
%1,1777,1030,MesaSavePcOdd,MesaSavePcEven;
MesaSavePc: T_ CP;
    L_ MPC-T;
MesaSavePcTest: SINK_ IB, BUS=0;                   BUS=0: IB 0, the next byte is an even one.
    T_ S0, :MesaSavePcOdd;
MesaSavePcOdd: L_ 0-T, TASK, :MesaSavePcStore;
MesaSavePcEven: L_ 0+T+1, TASK;                    The even byte of the next word.
MesaSavePcStore: HELD_ L;
    L_ 0;
    T_ 5;
    MAR_ LP-T, T_ LP;                              The frame's base plus 1.
    IB_ L;
    L_ 177771+T+1;
    MD_ HELD;
    MY_ M, TASK, IDISP;
    LP_ M, :MesaXferLocal;
;
; Loading the global frame.
; MesaLoadFrames takes a pair of words whose reference the caller started: a local frame's first two (its global frame
; and its PC) or a global frame table entry's (a global frame and an entry vector offset). It sets LP, MPC, CP and GP,
; and the bank register's alternate bank: the code segment's if it has a long address (a high byte of 0 in its high
; word), else the primary one.
%3,1777,1044,MesaXferFrameLoaded,MesaXferDescriptorLoaded,,MesaNullLink;
%7,1777,1050,MesaLoadCode,MesaUnboundFrame,MesaLoadCodeIn,MesaSwappedOut,MesaLoadCodeOnce,MesaLoadCodeTwice,
  MesaLoadCodeShort,MesaLoadCodeLong;
!1107,1,MesaLinkTrap;
MesaLoadFrames: L_ 6+T;                            LP is right only for a local frame.
    LP_ M;
    T_ MD;
    L_ MD;
    MAR_ 1+T;                                      The global frame's second word: the code segment's low address.
    MPC_ L, L_ T;
    L_ 1+T+1, SH=0;                                SH=0: no global frame.
    HELD_ L, :MesaLoadCode;
MesaLoadCode: L_ MD, TASK, BUSODD;                 BUSODD: the code segment is swapped out.
    CP_ M, :MesaLoadCodeIn;
MesaLoadCodeIn: MAR_ 177740;                       The bank register.
    T_ 14;
    L_ MDANDT;                                     The primary bank's two bits, times 4.
    TEMP2_ L;
MesaLoadCodeShift: FIELD_ LRSH1, L_ 0-T;           Twice: the first turn's L is negative, so SH<0 ends the second.
MesaLoadCodeOnce: L_ FIELD, TASK, SH<0, :MesaLoadCodeShift;
MesaLoadCodeTwice: MAR_ T_ HELD;
    L_ 2+T;
    GP_ M;
    T_ 177400;
    L_ MDANDT, T_ MD;
    T_ 3.T, SH=0;                                  T: the bank, if the high word is one of a long address (SH=0).
    MAR_ 177740, :MesaLoadCodeShort;
MesaLoadCodeShort: T_ FIELD;                       A short address: the primary bank.
MesaLoadCodeLong: L_ TEMP2ORT, TASK;
    MD_ S0;
    XMAR_ CP;                                      The code segment's first word is set to 1 to say it has been used.
    SINK_ R0, TASK, IDISP;
    MD_ 1, :MesaXferFrameLoaded;
MesaUnboundFrame: T_ 13, :MesaLinkTrap;            Unbound (13B).
MesaSwappedOut: T_ 10, :MesaLinkTrap;              Swapped out (10B).
MesaNullLink: T_ 7, :MesaTrap;                     Control fault (7).
;
; Transfers.
; Xfer goes to the control link in MX, whose low two bits give its kind: 0 a local frame, 1 a procedure descriptor, 2
; the address of another link, 3 unbound. With XTS odd, a transfer traps instead, with the kind of
; transfer in XTS's high byte and its parameter in XTP; with XTS even, XTS shifts right a bit and the transfer goes on.
%7,1777,1110,MesaXferLink,MesaXferProcedure,MesaReturnFrom,MesaTransferTrapKind,MesaNoTrap,MesaTransferTrap;
%17,1777,1120,,,,,,MesaXferDescriptor,MesaXferIndirect,MesaXferUnbound,MesaResumeBreak,MesaResume,MesaResumeEven,
  MesaResumeOdd,MesaBreakEven,MesaBreakOdd,MesaBreakRunEven,MesaBreakRunOdd;
MesaCheckTrap: L_ XTS, BUSODD;
    SINK_ DISP, BUS, :MesaNoTrap;                  BUS: IR's return.
MesaNoTrap: XTS_ LRSH1, :MesaXferLink;
MesaTransferTrap: L_ DISP;
MesaTransferTrapKind: XTS_ LLCY8, L_ T;
    XTP_ M;
    T_ 4, :MesaTrap;
MesaXfer: T_ MX;                                   Also an entry from the RAM's microcode.
    IR_ 0, :MesaCheckTrap;
MesaXferLink: L_ 3ANDT;
    L_ T, SINK_ S0, BUS;                           BUS: the link's kind.
    MAR_ T, SINK_ R0, SH=0, :MesaXferFrame;
MesaXferFrame: IR_ 0, :MesaLoadFrames;             SH=0: a link of 0.
MesaXferFrameLoaded: L_ T_ MPC;
    SINK_ BRKBYTE, BUS=0;                          BUS=0: no breakpoint to go on from.
    L_ 0, SH<0, :MesaResumeBreak;                  SH<0: the odd byte.
MesaResume: SINK_ R0;
MesaResumeEven: XMAR_ L_ CP+T, :MesaNextWordRead;
MesaResumeOdd: XMAR_ L_ CP-T;
    MPC_ L, :MesaNextOddRun;
; Going on from a breakpoint: the code the BRK took the place of is in BRKBYTE.
MesaResumeBreak: IB_ L;
MesaBreakEven: IR_ 65400;                          MesaByteFetch puts the odd byte in IB and returns to MesaBreakRun.
    XMAR_ L_ CP+T, :MesaByteFetch;
MesaBreakOdd: L_ CP-T;
    MPC_ L, L_ 0, BUS=0;
MesaBreakRun: SINK_ BRKBYTE, BUS, :MesaBreakRunEven; BUS: the code.
MesaBreakRunEven: BRKBYTE_ LRSH1, T_ 0+1, :MesaNOOP; L is 0 or 1, so the shift clears BRKBYTE.
MesaBreakRunOdd: BRKBYTE_ L, T_ 0+1, BUS=0, :MesaNOOP;
; A procedure descriptor: the global frame table's index in bits 0-8, the entry number in 9-13.
MesaXferDescriptor: TEMP_ LRSH1;
    COUNT_ LMLSH1;                                 T is the link, so MAGIC makes this a cycle by 1; then 8, and a shift.
    L_ COUNT, TASK;
    COUNT_ LLCY8;
    L_ COUNT, TASK;
    COUNT_ LLSH1;
    T_ COUNT;
    T_ 1777.T;                                     Twice the index.
    MAR_ 1377+T+1;                                 The table, at 1400B.
    IR_ 60110, :MesaLoadFrames;
MesaXferDescriptorLoaded: L_ TEMP, TASK;
    COUNT_ LRSH1;
    T_ COUNT;
    T_ 37.T;                                       The entry number, plus the entry vector's offset.
    L_ MPC+T+1, TASK;
    COUNT_ LLSH1, :MesaXferProcedure;
MesaXferIndirect: SINK_ R0;
    T_ MD, :MesaXferLink;
MesaXferUnbound: T_ 13, :MesaLinkTrap;             Unbound (13B).
; MesaXferProcedure takes the entry vector's word pair at COUNT from the code segment, the PC and the frame's size
; index, allocates the frame, and links it to the caller's in MY.
MesaXferLocal: T_ COUNT;
    IR_ 1, :MesaCheckTrap;
MesaXferProcedure: T_ COUNT;
    XMAR_ CP+T;
    T_ CP-1;
    IR_ 60110;
    L_ MD+T;
    T_ MD;
    MPC_ L;
    T_ 377.T, :MesaAllocate;
MesaXferAllocated: MAR_ 2+T;                       The frame's third word: the return link.
    L_ 6+T;
    LP_ M;
    MD_ MY;
    MAR_ T, SINK_ R0;                              Its first word: the global frame.
    T_ 4;
    L_ GP-T, TASK;
    MD_ S0, :MesaNextWordDeaf;
MesaXferNoFrame: L_ MX, BUS=0;                     BUS=0: a local call has no link; make its descriptor.
    T_ COUNT-1, :MesaAllocationTrap;
MesaXferLocalLink: L_ T, T_ 4;
    MAR_ GP-T;
    COUNT_ LLSH1;
    L_ COUNT-1;
    T_ 177600;
    T_ MD.T;
    L_ S0+T, :MesaAllocationTrap;
;
; Calls.
; An external call's link is found by its number, counting back from the global frame or from the code segment; the low
; bit of the global frame's first word says which.
%1,1777,1212,MesaEFCLink,MesaLLKBLink;
%3,1777,1214,MesaLinkInFrame,MesaLinkInCode,,MesaReadLink;
!1230,1,MesaLinkTrapStore;
!1240,1,MesaReturnLink;
!1256,1,MesaPORTIWait;
!1261,1,MesaPORTISource;
!1567,1,MesaLINKB;
%17,1777,1700,MesaEFC0,MesaEFC1,MesaEFC2,MesaEFC3,MesaEFC4,MesaEFC5,MesaEFC6,MesaEFC7,MesaEFC8,MesaEFC9,MesaEFC10,
  MesaEFC11,MesaEFC12,MesaEFC13,MesaEFC14,MesaEFC15;
%17,1777,1720,MesaEFCB,MesaLFC1,MesaLFC2,MesaLFC3,MesaLFC4,MesaLFC5,MesaLFC6,MesaLFC7,MesaLFC8;
%7,1777,1740,,MesaLFCB,MesaSFC,MesaRET,MesaLLKB,MesaPORTO,MesaPORTI,MesaKFCB;
!1776,1,MesaBRK;
MesaGetLink: T_ GP;                                TEMP: the link's number plus 1, negated.
    MAR_ T_ 177773+T+1;
    L_ TEMP+T, T_ TEMP;
    HELD_ L;
    L_ CP+T;
    SINK_ MD, TASK, BUSODD;                        BUSODD: links in the code segment.
    TEMP2_ L, :MesaLinkInFrame;
MesaLinkInFrame: MAR_ HELD, :MesaReadLink;
MesaLinkInCode: XMAR_ TEMP2;
MesaReadLink: SINK_ DISP, BUS=0;                   BUS=0: LLKB.
    L_ T_ MD, :MesaEFCLink;
MesaEFC0: T_ 1-1, IR_ 1, :MesaEFCNumber;
MesaEFC1: T_ IR_ 1, :MesaEFCNumber;
MesaEFC2: T_ IR_ 2, :MesaEFCNumber;
MesaEFC3: T_ IR_ 3, :MesaEFCNumber;
MesaEFC4: T_ IR_ 4, :MesaEFCNumber;
MesaEFC5: T_ IR_ 5, :MesaEFCNumber;
MesaEFC6: T_ IR_ 6, :MesaEFCNumber;
MesaEFC7: T_ IR_ 7, :MesaEFCNumber;
MesaEFC8: T_ IR_ 10, :MesaEFCNumber;
MesaEFC9: T_ IR_ 11, :MesaEFCNumber;
MesaEFC10: T_ IR_ 12, :MesaEFCNumber;
MesaEFC11: T_ IR_ 13, :MesaEFCNumber;
MesaEFC12: T_ IR_ 14, :MesaEFCNumber;
MesaEFC13: T_ IR_ 15, :MesaEFCNumber;
MesaEFC14: T_ IR_ 16, :MesaEFCNumber;
MesaEFC15: T_ IR_ 17, :MesaEFCNumber;
MesaEFCB: IR_ 65403, :MesaByte;
MesaEFCNumber: L_ 0-T-1, TASK;
MesaLinkNumber: TEMP_ L, :MesaGetLink;
MesaEFCLink: IR_ 60110, :MesaCall;
MesaSFC: IR_ 60110, :MesaPopStack;
MesaCall: MX_ L, :MesaSavePc;                      MX: the destination; then Xfer.
MesaKFCB: IR_ 65401, :MesaByte;
MesaKernelCall: T_ 777+T+1, IR_ 777;               The system dispatch vector, at 1100B.
    MAR_ 100+T, :MesaReadLink;
MesaBRK: IB_ L, T_ 0, :MesaKernelCall;
MesaLinkTrap: L_ MX;                               OTP gets the link.
MesaLinkTrapStore: OTP_ M;
MesaTrap: T_ 777+T+1;                              T: the trap's place in the system dispatch vector.
    MAR_ 100+T;
    SINK_ R0;
MesaTrapLink: L_ MD, TASK;
    MX_ L, :MesaXfer;
MesaLFC1: L_ 2, :MesaLocalCall;                    The entry number, plus 1.
MesaLFC2: L_ 3, :MesaLocalCall;
MesaLFC3: L_ 4, :MesaLocalCall;
MesaLFC4: L_ 5, :MesaLocalCall;
MesaLFC5: L_ 6, :MesaLocalCall;
MesaLFC6: L_ 7, :MesaLocalCall;
MesaLFC7: L_ 10, :MesaLocalCall;
MesaLFC8: L_ 11;
MesaLocalCall: COUNT_ LLSH1, L_ IR_ 0, :MesaCall;  L 0: a link of 0, for a local call. IR: the return is MesaXferLocal.
MesaLFCB: IR_ 65402, :MesaByte;
MesaLFCBReturn: L_ 0+T+1, :MesaLocalCall;
MesaRET: T_ LP;
    IR_ 2, :MesaCheckTrap;
MesaReturnFrom: MAR_ 177774+T;                     The frame's third word, the caller's link.
MesaReturnLink: L_ 177771+T+1;
    FRAME_ M;
    L_ MD;
    MX_ L, L_ IR_ 0, TASK;
    MY_ M, :MesaFreeFrame;
MesaReturnFreed: T_ MX, :MesaXferLink;
MesaLINKB: MAR_ LP-T-1;
    T_ IB;
    L_ MX-T, TASK;
    MD_ S0, :MesaNextWord;
MesaLLKB: T_ IB;
    L_ 0-T-1, IR_ 0, :MesaLinkNumber;
MesaLLKBLink: SINK_ R0, :MesaPushTWord;
MesaPORTO: IR_ 61400, :MesaSavePc;
MesaPORTOSaved: L_ 5, TASK, :MesaPopFor;
MesaPORTOPort: MAR_ T, SINK_ R0;                   The port's first word gets the frame...
    L_ T, SINK_ R0;
    MD_ MY;
    MAR_ S0+1;                                     ...and its second is the link to go to.
    MY_ M, :MesaTrapLink;
MesaPORTI: MAR_ MX;
    SINK_ MY, BUS=0;
MesaPORTIWait: SINK_ R0, TASK, :MesaPORTIClear;
MesaPORTIClear: MD_ 0;
    MAR_ MX+1;
    SINK_ R0, TASK;
MesaPORTISource: MD_ MY, :MesaNext;                The second word gets MY; but a MY of 0 goes in the first word alone.
;
; Process states.
; A process state is a block of the stack's registers in words 0 to 7, STKP in 10B, the destination link in 11B (a
; stopped process's own local frame) and the source link in 12B, which only DST stores. MesaSaveState stores one at L
; and MesaLoadState loads one, then goes to its destination link. Both start at the end, MesaSave11 following word 11B,
; and skip the stack's words that are more than two past its top.
%1,1777,1264,MesaSaveSome,MesaSaveAll;
%17,1777,1300,MesaSave0,MesaSave1,MesaSave2,MesaSave3,MesaSave4,MesaSave5,MesaSave6,MesaSave7,MesaSave10,MesaSave11,
  MesaDSTDone;
%17,1777,1320,MesaLoad0,MesaLoad1,MesaLoad2,MesaLoad3,MesaLoad4,MesaLoad5,MesaLoad6,MesaLoad7,MesaLoad10,MesaLoad11,
  MesaLoad12,,MesaLoadAll,MesaLoadWord,,MesaBITBLTEnd;
%3,1777,1770,MesaDST,MesaLST,MesaLSTF;
MesaSaveState: TEMP_ L;
MesaSaveStateAt: T_ 177766+1;                      COUNT runs from -11B up to 0.
    L_ LP, :MesaSaveWord;
MesaSave11: L_ STKP, :MesaSaveNext;
MesaSave10: T_ STKP+1;
    L_ 177771+T;                                   More than five words saves all of them.
    L_ 0+T+1, ALUCY;
    TEMP2_ L, L_ 0-T, :MesaSaveSome;
MesaSaveAll: T_ 177771;
    L_ STK7, :MesaSaveWord;
MesaSaveSome: SINK_ TEMP2, BUS;                    BUS: two words past the top.
    COUNT_ L, :MesaSave0;
MesaSave7: L_ STK6, :MesaSaveNext;
MesaSave6: L_ STK5, :MesaSaveNext;
MesaSave5: L_ STK4, :MesaSaveNext;
MesaSave4: L_ STK3, :MesaSaveNext;
MesaSave3: L_ STK2, :MesaSaveNext;
MesaSave2: L_ STK1, :MesaSaveNext;
MesaSave1: L_ STK0, :MesaSaveNext;
MesaSave0: SINK_ DISP, BUS;                        BUS: IR's return.
    T_ 177766, :MesaDSTLinks;
MesaSaveNext: T_ COUNT;
MesaSaveWord: TEMP2_ L, L_ 0+T+1;
    MAR_ TEMP-T;
    COUNT_ L, L_ 0-T;
    SINK_ S0, TASK, BUS;                           BUS: the word's number.
    MD_ TEMP2, :MesaSave0;
MesaLoadState: TEMP_ L, IR_ 0, :MesaInterruptsOn;
MesaLoadStateAt: T_ 12, :MesaLoadWord;
MesaLoad12: MY_ M, :MesaLoadNext;
MesaLoad11: MX_ L, :MesaLoadNext;
MesaLoad10: STKP_ L;                               The high byte of STKP is the code after a breakpoint.
    T_ STKP;
    L_ 177400ANDT;
    BRKBYTE_ LLCY8;
    L_ T_ 17.T;
    L_ 177771+T;
    L_ T, SINK_ R0, SH<0;
    STKP_ L, T_ 0+T+1, :MesaLoadAll;
MesaLoadAll: T_ 7, :MesaLoadWord;
MesaLoad7: STK7_ M, :MesaLoadNext;
MesaLoad6: STK6_ M, :MesaLoadNext;
MesaLoad5: STK5_ M, :MesaLoadNext;
MesaLoad4: STK4_ M, :MesaLoadNext;
MesaLoad3: STK3_ M, :MesaLoadNext;
MesaLoad2: STK2_ M, :MesaLoadNext;
MesaLoad1: STK1_ M, :MesaLoadNext;
MesaLoad0: STK0_ M, :MesaXfer;
MesaLoadNext: T_ COUNT;
MesaLoadWord: MAR_ TEMP+T;
    L_ 177777+T;
    COUNT_ L, L_ T;
    SINK_ S0, BUS;                                 BUS: the word's number.
    L_ MD, TASK, :MesaLoad0;
MesaDST: T_ IB;
    T_ LP+T+1;
    L_ 177770+T+1, TASK;
    TEMP_ L, IR_ 0, :MesaSaveStateAt;
MesaDSTLinks: L_ MY, :MesaSaveWord;
MesaDSTDone: TEMP_ L, L_ 0, TASK, BUS=0, :MesaSetStkp;
MesaLST: L_ IB;
    TEMP_ L, L_ 0, TASK;
    IB_ L;
    IR_ 62000, :MesaSavePc;
MesaLSTSaved: T_ TEMP;
    L_ LP+T, TASK, :MesaLoadState;
MesaLSTF: T_ 6;
    L_ LP-T, TASK;
    FRAME_ M;
    IR_ 61000, :MesaFreeFrame;
MesaLSTFFreed: T_ FRAME;
    L_ IB+T, TASK, :MesaLoadState;
;
; The RAM's codes.
; RR, WR and the moves run in the RAM's part of the microcode: L picks the routine, as for the double-precision codes.
!1767,1,MesaJRAM;
%1,1777,1774,MesaWR,MesaRR;
MesaRR: L_ 0, SWMODE;
MesaInRam: L_ T, SINK_ S0, BUS, :MesaRamRoutine;   T is 1, as fetch left it, or WR's word. BUS: L picks the routine.
MesaWR: L_ 3, TASK, :MesaPopFor;
MesaWRReturn: L_ 2, SWMODE, :MesaInRam;
MesaJRAM: L_ 2, TASK, :MesaPopFor;
MesaJRAMReturn: SINK_ S0, SWMODE, BUS, :MesaNext;  BUS: L is the RAM address.
;
; Processes.
; The process codes run in Nova code, which gets the parameters in the ACs and the code's number in the dispatch vector
; at 25B. ME, MRE and MXD first try to do the work here: a monitor lock is 100000B when free and 0 when taken.
%7,1777,1370,,MesaMoveLast,,MesaMoveSecond,,MesaMoveThree,,MesaMREIr;
!1401,1,MesaME;
%1,1777,1402,MesaMRE,MesaMXW;
%3,1777,1404,MesaMXD,MesaNOTIFY,MesaBCAST,MesaREQUEUE;
%3,1777,1474,,MesaMonitor,,MesaMonitorFree;
%1,1777,1542,MesaMonitorRead,MesaMonitorReadFree;
%3,1777,1544,MesaMoveOne,MesaMonitorDone,,MesaMonitorTest;
%7,1777,1550,MesaMoveTwo,MesaMREDone,,,MesaMXDWrite,MesaMEWrite,MesaMREWrite;
!1762,1,MesaSTOP;
MesaME: IR_ 6001, :MesaMonitor;                    IR: IDISP and ACSOURCE pick branches below; DISP is for Nova.
MesaMXD: IR_ 402, :MesaMonitor;
MesaMRE: MAR_ 20;                                  Location 20B, not 0, sends MRE to the Nova code.
MesaMREIr: IR_ 65403, :MesaMonitorRead;
MesaMonitor: MAR_ STK0, IDISP;
MesaMonitorFree: T_ 100000, :MesaMonitorRead;
MesaMonitorRead: L_ MD, ACSOURCE, :MesaMonitorTest; MXD: L 0 if the lock is taken. MRE: 0 if 20B is.
MesaMonitorReadFree: L_ MD-T, ACSOURCE;            ME: L 0 if the lock is free.
MesaMonitorTest: MAR_ STK0, SH=0, :MesaMXDWrite;
MesaMXDWrite: L_ T, T_ 0, :MesaMoveOne;            The lock becomes free, and the stack empty.
MesaMEWrite: T_ 0+1, :MesaMoveOne;                 The lock becomes taken. STKP 1: its address, not 0, is the result.
MesaMREWrite: L_ 0+1, TASK, :MesaMoveTwo;
MesaMonitorDone: L_ T, MD_ S0, TASK, :MesaSetStkp;
MesaMREDone: STKP_ L, :MesaME;                     Go on as ME.
MesaMXW: IR_ 4, :MesaMoveThree;
MesaNOTIFY: IR_ 5, :MesaMoveLast;
MesaBCAST: IR_ 6, :MesaMoveLast;
MesaREQUEUE: IR_ 7;
MesaMoveThree: L_ STK2, TASK, :MesaMoveTwo;
MesaMoveTwo: MX_ L;
MesaMoveSecond: L_ STK1, TASK;
MesaMoveOne: RETURN_ L;
MesaMoveLast: L_ STK0, TASK;
    FIELD_ L;
    L_ 0, TASK;
    STKP_ L;
    T_ DISP+1, :MesaSTOP;                          The code's number in the dispatch vector.
;
; Everything else.
!1541,1,MesaToNova;
!1553,1,MesaBLTSwitch;
!1557,1,MesaBLTCSwitch;
!1561,1,MesaBITBLTAc2;
!1577,1,MesaBITBLTSwitch;
%1,1777,1676,MesaInterruptsOff,MesaBITBLTCall;
%1,1777,1752,MesaBLT,MesaBLTL;
!1754,1,MesaBLTC;
!1763,1,MesaCATCH;
%3,1777,1764,MesaMISC,MesaBITBLT,MesaSTARTIO;
MesaCATCH: L_ MPC+1, TASK, :MesaNextAt;            Two bytes that do nothing.
MesaSTOP: L_ 25+T, :MesaToNova;
MesaSTARTIO: L_ 4, TASK, :MesaPopFor;
MesaSTARTIOReturn: SINK_ S0, STARTF, :MesaNext;
MesaMISC: IR_ 65416, :MesaByte;                    Always RCLK here, whatever alpha is.
MesaRCLK: L_ 430-1, IR_ 430, :MesaPushDoubleAddress; IR<-, bit 7 set: MesaPushDoubleLow's place goes to MesaPushClock.
; The block transfers run in the RAM. They can be interrupted, and leave the stack to start again from.
MesaBLT: STK7_ M, SWMODE;                          STK7 keeps L, which is 0 if a branch was pending.
MesaBLTSwitch: IR_ 0, :MesaRamTransfer;
MesaBLTL: STK7_ M, L_ T, SWMODE, :MesaInRam;
MesaBLTC: STK7_ M, SWMODE;
MesaBLTCSwitch: IR_ 60110, :MesaRamTransfer;
; BITBLT runs in ROM0 (the manual's 9.2.1), which comes back at 714B when done or 713B when interrupted.
MesaBITBLT: STK7_ M;
MesaBITBLTAc2: L_ STK0, TASK;
    MX_ L;                                         AC2: the table.
    L_ STK1, TASK;
    RETURN_ L;                                     AC1: the lines done.
    SINK_ WDC, BUS=0;                              BUS=0: WDC 0 leaves interrupts on.
MesaBITBLTDeaf: IR_ 61400, :MesaInterruptsOff;
MesaBITBLTCall: L_ 177714, SWMODE;
MesaBITBLTSwitch: PC_ L, L_ 0, :MesaRom0BitBlt;
MesaBITBLTInterrupted: L_ RETURN, SWMODE;          The lines done go back in the second word.
    STK1_ M, :MesaRamInterrupt;                    On to the RAM's end for an interrupted transfer.
MesaBITBLTDone: IR_ 60110, :MesaInterruptsOn;      IR: the return is MesaBITBLTEnd.
MesaBITBLTEnd: BRKBYTE_ L, TASK, BUS=0, :MesaSetStkp; L 0: the stack is empty. ROM0 used BRKBYTE.
;
; Interrupts and Nova code.
%1,1777,1672,MesaWdcNext,MesaWdcNextWord;
!1674,1,MesaLeave;
!1737,1,MesaInterruptsOffNww;
%1,1777,1760,MesaIWDC,MesaDWDC;
MesaInterruptsOff: T_ 100000;                      NWW's bit 0 set: ROM0 takes no interrupts.
MesaInterruptsOffNww: L_ NWWORT, TASK, IDISP;
MesaInterruptsOffDone: NWW_ L, :MesaLeave;         IDISP: the return.
MesaInterruptsOn: T_ 100000;
    L_ NWWANDNOTT, IDISP;
    NWW_ L, L_ 0, :MesaLoadStateAt;
MesaIWDC: L_ WDC+1, TASK;
MesaWdcNext: WDC_ M, :MesaNext;                    One code runs before an interrupt is taken.
MesaWdcNextWord: WDC_ M, :MesaNextWordDeaf;
MesaDWDC: MAR_ 452;                                Wakeups waiting in WW (452B) join NWW.
    T_ NWW;
    L_ MDORT, TASK;
    NWW_ L;
    SINK_ IB, BUS=0;
    L_ WDC-1, TASK, :MesaWdcNext;
MesaGo: L_ FIELD, :MesaLoadState;                  Start: AC0 is the process state's address (JMPRAM to 420B).
MesaToNova: PC_ L, IR_ 0, :MesaInterruptsOff;      L: the Nova code's address, in the dispatch vector.
MesaTakeInterrupt: L_ 25, TASK;                    Location 25B.
    PC_ L;
MesaLeave: IR_ 61000, :MesaSavePc;
MesaLeaveSaved: MAR_ 23;                           Location 23B: the current process state's address.
    IR_ 1;
    L_ MD, :MesaSaveState;
MesaLeaveDone: L_ 100000+1, SWMODE;                CP becomes the ROM's version, 100001B.
    CP_ M, :MesaRom0Start;
