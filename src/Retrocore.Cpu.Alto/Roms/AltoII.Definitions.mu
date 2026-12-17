; Retrocore's symbols for Mu, Xerox's Alto microassembler, in its literal form, $name$Lw1,w2,w3: the type and
; value as a destination or function, the type and value as a source, and the attributes (Mu: Alto
; Microassembler, appendix I). The names are the Alto Hardware Manual's (May 1979) where it gives one, with
; blanks left out as Mu ignores them (L LSH 1 is LLSH1, BUS AND NOTT is ANDNOTT after a bus source), and
; Retrocore's where it gives none (BS3, BS4, ALUF16, ALUF17, F1=10-F1=17, F2=10-F2=17).
;
; The processor's registers and memory (sections 2.1-2.3).
$L$L040000,036000,140200;        L<- takes the ALU's output; <-L feeds the shifter.
$T$L052000,054001,120040;        T<- takes the bus or the ALU (2.1); <-T is ALUF 1.
$MAR$L020001,000000,140000;      F1 1: starts a memory reference at the ALU's output.
$XMAR$L072000,000000,140000;     F1 1 with F2 6: a reference in the alternate bank (Alto II XM, 2.3).
$MD$L026006,014005,120100;       MD<- is F2 6, storing the bus; <-MD is BS 5.
$SINK$L044000,000000,120000;     Takes the bus for no destination, so a source can be named.
;
; Bus sources (BS, section 2.1).
$NONE$L000000,014002,000100;     BS 2: no source, leaving the bus all ones (2.1).
$MOUSE$L000000,014006,000100;    BS 6: the mouse's bits in BUS[12-15], the rest ones (2.1).
$DISP$L000000,014007,000100;     BS 7: IR[8-15], possibly sign-extended (2.1, 3.4).
$BS3$L000000,014003,000100;      BS 3 in a task that gives it no meaning.
$BS4$L000000,014004,000100;      BS 4 in a task that gives it no meaning.
;
; The ALU's functions after a bus source (ALUF, section 2.1's table): MD+T, R5 AND NOT T. ALUF 0, the bus, and
; ALUF 1, T, need no suffix: <-T is T's own source.
$ORT$L000000,050002,000002;      ALUF 2B.
$ANDT$L000000,050003,000002;     ALUF 3B.
$XORT$L000000,050004,000002;     ALUF 4B.
$+1$L000000,050005,000002;       ALUF 5B.
$-1$L000000,050006,000002;       ALUF 6B.
$+T$L000000,050007,000002;       ALUF 7B.
$-T$L000000,050010,000002;       ALUF 10B.
$-T-1$L000000,050011,000002;     ALUF 11B.
$+T+1$L000000,050012,000002;     ALUF 12B.
$+SKIP$L000000,050013,000002;    ALUF 13B.
$.T$L000000,050014,000002;       ALUF 14B.
$ANDNOTT$L000000,050015,000002;  ALUF 15B.
$ALUF16$L000000,050016,000002;   ALUF 16B.
$ALUF17$L000000,050017,000002;   ALUF 17B.
;
; The shifter (F1 4-6, section 2.1), as the source of an R register's load from L.
$LLSH1$L000000,022004,000200;    F1 4: L shifted left one.
$LRSH1$L000000,022005,000200;    F1 5: L shifted right one.
$LLCY8$L000000,022006,000200;    F1 6: L cycled left eight.
$LMLSH1$L000000,062004,000200;   F1 4 with the emulator's MAGIC (F2 11B): the shift brings in T[0] (3.4).
$LMRSH1$L000000,062005,000200;   F1 5 with MAGIC: the shift brings in T[15].
;
; F1 and F2 functions 0-7, the same in every task but BLOCK, which only the convention gives (2.1).
$TASK$L016002,000000,000000;     F1 2: switch tasks if a higher-priority wakeup is pending (2.4).
$BLOCK$L016003,000000,000000;    F1 3: disable the task until its hardware wakes it again, by convention only.
$BUS=0$L024001,000000,000000;    F2 1: NEXT |= 1 if the bus is 0.
$SH<0$L024002,000000,000000;     F2 2: NEXT |= 1 if the shifter's output is negative.
$SH=0$L024003,000000,000000;     F2 3: NEXT |= 1 if the shifter's output is 0.
$BUS$L024004,000000,000000;      F2 4: NEXT |= BUS[6-15].
$ALUCY$L024005,000000,000000;    F2 5: NEXT |= the ALU's carry from the last instruction that loaded L.
;
; The control RAM's F1 functions for RAM-related tasks (section 8).
$SWMODE$L016010,000000,000000;   F1 10B: switch the task's bank after the next instruction (8.4).
$WRTRAM$L016011,000000,000000;   F1 11B: write the control RAM (8.2).
$RDRAM$L016012,000000,000000;    F1 12B: read the control RAM (8.2).
$RMR$L020013,000000,120000;      F1 13B: load the reset mode register from the bus (8.4).
$SRB$L020013,000000,120000;      F1 13B, other RAM-related tasks, 3K RAM: their S register bank from BUS[12-14] (8.7).
;
; The emulator's F1 and F2 functions (section 3.4).
$ESRB$L020015,000000,120000;     F1 15B: the emulator's S register bank from BUS[12-14] (8.7).
$RSNF$L016016,070016,000100;     F1 16B: the Ethernet host address onto BUS[8-15] (3.4).
$STARTF$L016017,000000,000000;   F1 17B: an I/O command from the bus, as SIO gives it (3.4).
$BUSODD$L024010,000000,000000;   F2 10B: NEXT[9] |= BUS[15] (3.4).
$MAGIC$L024011,000000,000000;    F2 11B: L LSH 1 brings in T[0], L RSH 1 brings in T[15] (3.4).
$DNS$L024012,000000,000000;      F2 12B: the Nova shift into R 3-IR[3-4] unless IR[12]; CARRY, SKIP per 3.1 (3.4).
$ACDEST$L024013,032013,000100;   F2 13B: RSELECT's low bits from IR[3-4] XOR 3, the destination AC (3.4).
$IR$L026014,000000,120000;       F2 14B: IR<- the bus, which clears SKIP (3.4).
$IDISP$L024015,000000,000000;    F2 15B: a 16-way dispatch on IR (3.4).
$ACSOURCE$L024016,032016,000100; F2 16B: RSELECT's low bits from IR[1-2] XOR 3, the source AC; a dispatch (3.4).
$F2=17$L024017,000000,000000;    F2 17B, which the emulator doesn't use.
;
; The disk tasks' functions (KSEC, task 4, and KWD, task 16B; section 6).
$KSTAT$L020012,014003,120100;    <-KSTAT is BS 3; KSTAT<- is F1 12B (appendix A).
$KDATA$L020017,014004,120100;    <-KDATA is BS 4; KDATA<- is F1 17B (appendix A).
$STROBE$L016011,000000,000000;   F1 11B.
$INCRECNO$L016013,000000,000000; F1 13B.
$CLRSTAT$L016014,000000,000000;  F1 14B.
$KCOMM$L020015,000000,120000;    F1 15B.
$KADR$L020016,000000,120000;     F1 16B.
$INIT$L024010,000000,000000;     F2 10B.
$RWC$L024011,000000,000000;      F2 11B.
$RECNO$L024012,000000,000000;    F2 12B.
$XFRDAT$L024013,000000,000000;   F2 13B.
$SWRNRDY$L024014,000000,000000;  F2 14B.
$NFER$L024015,000000,000000;     F2 15B.
$STROBON$L024016,000000,000000;  F2 16B.
;
; The Ethernet task's functions (task 7; section 7).
$EIDFCT$L000000,014004,000100;   BS 4: the input FIFO's next word, advancing it (7).
$EILFCT$L016013,070013,000100;   F1 13B: the input FIFO's next word, without advancing it (7).
$EPFCT$L016014,070014,000100;    F1 14B: the interface's status onto BUS[8-15], and a reset (7).
$EWFCT$L016015,000000,000000;    F1 15B: a wakeup on the next memory refresh tick (7).
$EODFCT$L026010,000000,120000;   F2 10B: the output FIFO takes the bus (7).
$EOSFCT$L024011,000000,000000;   F2 11B.
$ERBFCT$L024012,000000,000000;   F2 12B.
$EEFCT$L024013,000000,000000;    F2 13B.
$EBFCT$L024014,000000,000000;    F2 14B.
$ECBFCT$L024015,000000,000000;   F2 15B.
$EISFCT$L024016,000000,000000;   F2 16B.
;
; The display tasks' functions (DWT, task 11B; CURT, 12B; DHT, 13B; DVT, 14B; section 4).
$DDR$L026010,000000,120000;      F2 10B in DWT: the display buffer takes the bus (4).
$XPREG$L026010,000000,120000;    F2 10B in CURT: the cursor's X position from the bus (4).
$CSR$L026011,000000,120000;      F2 11B in CURT: the cursor's shift register from the bus (4).
$EVENFIELD$L024010,000000,000000;F2 10B in DHT and DVT: NEXT |= 1 in the even field (4).
$SETMODE$L024011,000000,000000;  F2 11B in DHT: bit clock and polarity from BUS[0-1]; NEXT |= BUS[0] (4).
;
; F1 and F2 functions a task gives no meaning to.
$F1=10$L016010,000000,000000;
$F1=11$L016011,000000,000000;
$F1=12$L016012,000000,000000;
$F1=13$L016013,000000,000000;
$F1=14$L016014,000000,000000;
$F1=15$L016015,000000,000000;
$F1=16$L016016,000000,000000;
$F1=17$L016017,000000,000000;
$F2=10$L024010,000000,000000;
$F2=11$L024011,000000,000000;
$F2=12$L024012,000000,000000;
$F2=13$L024013,000000,000000;
$F2=14$L024014,000000,000000;
$F2=15$L024015,000000,000000;
$F2=16$L024016,000000,000000;
;
; The R registers by number, and from 40B the S registers of the RAM-related tasks, M reading as S0 (8.7).
$R0$R0;
$R1$R1;
$R2$R2;
$R3$R3;
$R4$R4;
$R5$R5;
$R6$R6;
$R7$R7;
$R10$R10;
$R11$R11;
$R12$R12;
$R13$R13;
$R14$R14;
$R15$R15;
$R16$R16;
$R17$R17;
$R20$R20;
$R21$R21;
$R22$R22;
$R23$R23;
$R24$R24;
$R25$R25;
$R26$R26;
$R27$R27;
$R30$R30;
$R31$R31;
$R32$R32;
$R33$R33;
$R34$R34;
$R35$R35;
$R36$R36;
$R37$R37;
$S0$R40;
$UNDEFINED$L000000,036000,000100;  The bus while an S register loads from M (BS 4): undefined (8.7).
$M$L000000,036000,000200;         S registers load from M with BS 4: Sn<- M (8.7).
$S1$R41;
$S2$R42;
$S3$R43;
$S4$R44;
$S5$R45;
$S6$R46;
$S7$R47;
$S10$R50;
$S11$R51;
$S12$R52;
$S13$R53;
$S14$R54;
$S15$R55;
$S16$R56;
$S17$R57;
$S20$R60;
$S21$R61;
$S22$R62;
$S23$R63;
$S24$R64;
$S25$R65;
$S26$R66;
$S27$R67;
$S30$R70;
$S31$R71;
$S32$R72;
$S33$R73;
$S34$R74;
$S35$R75;
$S36$R76;
$S37$R77;
