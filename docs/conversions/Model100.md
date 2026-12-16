# Model 100: naming log

`src/Retrocore.Machines.Trs80Model100/Roms/`: the TRS-80 Model 100's 32K ROM in 27 modules and `Equates.asm`,
assembling byte for byte to the US Model 100's ROM and, with `MODEL = 102`, the Tandy 102's
(`Trs80Model100RomSourceTests`). Its labels are **named but not yet converted** to the maintained style, as
[MBASIC's](Mbasic.md) were ([ConvertingSources.md](../ConvertingSources.md)): each is a historical name where one is
known, not a current name with the old one in `Also:`. Unlike MBASIC's, the naming is not finished: this log records
the first stage, where each name came from, and what is left.

## Sources and citations

- **M100TR**: Tandy's
  [TRS-80 Model 100 Technical Reference Manual](https://archive.org/details/trs-80-model-100-technical-reference-manual)
  (1984), whose section 8, "ROM Subroutines", names 70 entry points and five variables with their addresses. Only
  the names and addresses come into the source, never the manual's text. The OCR of the archive's scan misreads
  some digits; each address was read against the code, and `CTON` is at $14A8 (the motor-on code, two bytes before
  `CTOFF`), not the OCR's $1448.
- **MBASIC**: the SDK's [MBASIC 5.21](../../src/Retrocore.Machines.Kaypro/Roms/Mbasic/Mbasic.asm), whose names are
  Microsoft's (from GW-BASIC's source, Level II's and memory; see [Mbasic.md](Mbasic.md)). The Model 100's BASIC is
  Microsoft's 8080 BASIC of the same family, much of its interpreter and string package the same code; a name taken
  from MBASIC is as good as MBASIC's own, and its doubts carry over.
- **MN2**: the statement and function handlers, named for their keyword (`ST_FOR`, `FN_LEFT`), as MBASIC's decision
  MN2 names them.
- **SDK**: names made for this source, in Microsoft's style, where neither source has one.

## How it was done

1. **Tracing the code.** The SDK's disassembler, with hints, found the code: RST 1 (SYNCHR) and RST 7 (a hook) each
   take the byte after them; the tables of routines (FUNDSP, STMDSP, the math dispatch, DEVDSP, TEXT's and TELCOM's
   keys, the screen's control characters and escape sequences, INLIN's keys) and the ROM's directory give entry
   points; so do Tandy's entries, and an LXI that a PUSH follows, which is a return address, and an LXI H that sets
   the error handler at $F652. A few runs of code reached in no other way were given as entries by hand, each after
   an unconditional jump or return. What is left untraced is mostly data (text, tables, the RAM image and the font),
   with a few runs of code the trace does not reach yet, written as bytes.
2. **Naming.** Tandy's names first, then the handlers' (with the functions the evaluator reaches by their tokens
   rather than FUNDSP: STRING$, INSTR, INKEY$, INPUT$, CSRLIN and DSKI$), then Microsoft's interpreter core by hand
   (NEWSTT, GONE, MAIN, ERROR, CONSTP, STPEND, ENDCON, DIRIS, SNGFOR, NTOERR, LETCON, BLTU, GETSTK and the string
   package's skip targets, read against MBASIC's code), then the rest of Microsoft's names by aligning the two
   programs' instruction streams: a diff of MBASIC's instructions against the ROM's, operands left out and the RSTs
   counted as the calls they stand for, gives blocks of the same code, and an MBASIC label in a block names the ROM's
   instruction it lines up with. Names were taken only in the interpreter ($0400-$12FF), the string package
   ($2700-$2B5F) and LINE INPUT #'s code ($4F00-$504F), from blocks of at least four instructions there, and six in
   LINE INPUT #'s; elsewhere blocks matched by chance (a `ST_WHILE` in a BASIC without WHILE, and a `CSKPCM`, CLEAR's
   in MBASIC, on CSAVE's `,A`). Within the ranges, the alignment also put `SNGFOR` on the double-precision FOR; it is
   on the single-precision one. `NTOERR` lined up with the Model 100's ON COM, KEY and TIME$ test; it is on the ON n
   dispatch that test falls through to, which is MBASIC's NTOERR. Variables took the name of MBASIC's operand at the
   same place, where at least two blocks and three quarters of them agree.
3. **Writing the source.** An emitter wrote the modules from the traced code, the names and both ROMs: the tables as
   entries (`KEYWORD`, `.word`, `DISPATCH`), each skip byte (an LXI or MVI whose operand is another entry) as a
   `.byte` saying what it skips, SYNCHR's byte with its character, and each difference between the ROMs as an
   `.if MODEL = 100` block. Both models were checked byte for byte at every step. From here the source is
   maintained by hand.

4. **The modules' naming (part 3 on).** Each module is named and documented by reading it beside MBASIC's and
   Level II's code: a script assembles both sources for their symbols, aligns the instruction streams again, and
   writes a working copy with each aligned instruction's MBASIC or Level II line beside it and each aligned
   label's doc block above it. A routine whose code is the same takes Microsoft's name and its comments, rewritten
   for the Model 100 where they differ (the 25-byte FOR entry, BCD numbers, string space down to STKTOP); the rest
   is named and documented from its own code. Every routine gets a doc block; the bytes are checked on both
   models after every step, and `SdkDocumentationTests.Trs80Model100DocumentationIsCleanInTheEditor` lints the
   modules. The first round covers Interpreter.asm, Statements.asm, Evaluator.asm, Strings.asm and Tables.asm; the
   second Variables.asm, Misc.asm, LineInput.asm and List.asm; the third Commands.asm's statements, up to LCOPY;
   the fourth its RAM files' part; the fifth the math package, Math1.asm and Math2.asm, read by hand
   (M100-20); the sixth the screen, keyboard and output drivers (M100-21); the seventh the devices' drivers, the
   serial port, the cassette and the cold start (M100-22); the eighth the files and the directory's helpers
   (M100-23); the ninth the menu, ADDRSS and SCHEDL (M100-24); the tenth TELCOM (M100-25); the eleventh TEXT and
   EDIT (M100-26); the twelfth the leftovers (M100-27).

## Decisions

The IDs are M100.

- M100-1. Tandy's name wins where an address has a documented name and another: `CLS` is also the CLS statement's
  handler, `MENU` MENU's and `PRTLCD` LCOPY's, so there is no `ST_CLS`, `ST_MENU` or `ST_LCOPY`.
- M100-2. A label the naming has not reached keeps the disassembler's name, `L_` and its address for code and `D_`
  for data and RAM, rather than a made-up name: the modules' naming, which follows, replaces them, and an address in
  the name is a clear sign of what is left.
- M100-3. The restarts are named for what BASIC uses them as, and the routines they jump to keep Microsoft's names:
  `CHRGET` at $0010 jumps to `CHRGTR`, `GETYPE` at $0028 to `GETYPR`. The 80C85's interrupt entries are `TRAP`,
  `RST55`, `RST65` and `RST75`; RST 7's is `RST38`, and the hook dispatcher it jumps to `HOOK`. `GONE3`, the `RZ`
  after GONE, is Level II's name (Level2.asm), which MBASIC lacks; so is `REASON` in the form it takes here, the
  stack-room check GETSTK falls into, where MBASIC's REASON checks string space.
- M100-4. The error entries are named for their two letters, as Microsoft's are (`SNERR`, `DV0ERR` for `/0`), and the
  Model 100's file errors from code 50 (`IEERR` to `CFERR`) by the same rule. Code 20 is `RWERR`, for the Model
  100's RW (RESUME without error), where MBASIC has `REERR`.
- M100-5. No names from MBASIC's math package by alignment: the Model 100's numbers are BCD, its math package other
  code, and the alignment found nothing there. The floating accumulator's first byte is `FAC` ($FC18, MBASIC's name
  for its exponent byte), which doc blocks name. The math package's round named it by hand (M100-20). The math package
  does use some of the interpreter's scratch variables, such as `TEMP3` and `TEMP8`, under those names.
- M100-6. One source for both machines, `MODEL` 100 or 102. 355 of the Tandy 102's bytes differ; counting differences
  with at most three equal bytes between them as one, and widening each to whole instructions in both ROMs, they make
  51 places, 30 of them in the font ($770B-$7D32), and places within 24 bytes of each other share a block, which
  makes 24 `.if` blocks. The font's glyphs and the other binary tables are written in hex, never as text.
- M100-7. The modules follow the ROM's subjects, at routine boundaries both ROMs share: Microsoft's BASIC in
  MBASIC's order, then the Model 100's own code by what it drives. The boundaries are a first cut, to be refined
  as each module is named.
- M100-8. `BEGLCD` names the screen's memory at $FE00. The manual's `ENDLCD`, $FF40, the byte after the screen, is not a
  label: the ROM keeps the RS-232 port's state there, and the name would read wrong at those uses.
- M100-9. The five bytes at $770B, first named `KEYTAB`, are a command the ROM sends to the device on ports $80-$83,
  not the keyboard's tables, which follow the character set at $7BF1; they are `IOCBTC` and, from $7BF1, `KBNORM` on
  (M100-21).
- M100-10. Tokens and error codes are `TK_` and `ERR_` constants in `Equates.asm`, as MBASIC's are (MN9): a word's
  token by its spelling without `$` or `(`, the operators by MBASIC's names, except that `^` is `TK_EXPONENT`
  because `TK_POWER` is the POWER statement's. Each error is named by its two letters (`ERR_UL`, `ERR_DV0` for
  `/0`). SYNCHR's byte is written as its character or its token.
- M100-11. CRUNCH is Level II's code, not MBASIC's, so its labels are Level II's (`KLOOP` to `CRDONE`), with
  `KRNSTR` for Level II's `STR1`, which stays the string package's (MBASIC's MN4).
- M100-12. A label inside a routine that no source names is the routine's name and a number (`ERROR_1`,
  `STPSGN_2`), MBASIC's MN3. A label nothing references and no source names is dropped, and the code under it, if
  nothing reaches it, commented as such (MBASIC's MN8, which keeps such a label when Microsoft named it): a
  `JMP ERROR` after `ENDCNJ` and a `JMP SNERR` after `ISMID`.
  Where neither MBASIC nor Level II has a routine, Microsoft's 6502 BASIC may: `OUTSPC`, a space through OUTDO,
  is its name (m6502.asm).
- M100-13. `D_FB97` stays unnamed: nothing in the ROM sets it, EDENT clears it, and RETURN and RESUME test it, so
  its branches never run. `D_FAD8`, a pointer that moves with DOSTRT and COSTRT when a line is typed, and `D_FCA7`,
  which ERROR clears, wait for the modules that use them most. (`D_FCA7` became `LODFLG` in M100-23; `D_FB97` and
  `D_FAD8` became `DIRSTP` and `LODOFS` in M100-27.)
- M100-14. The debugger looks up `NEWSTT`, `GONE`, `READY`, `MAIN`, `ERROR`, `ERRTAB`, `MENU`, `MNUERR`, `ST_RUN`,
  `ST_CONT`, `CONSTP`, `STPEND` and `ENDCON`
  ([the Model 100's BASIC thread](../../src/Retrocore.Hosting/Trs80Model100DebugTarget.Basic.cs) and
  [BasicRom](../../src/Retrocore.Hosting/BasicRom.cs), which it calls), and the ROM source's tests pin most of these and
  more names, `LCD` among them. A naming that renames one changes the debugger or the tests too.
- M100-15. Variables.asm is MBASIC's PTRGET with names of two characters, as Level II's are: in MBASIC's registers,
  the first in C and the second in B, and an entry the type, then the first and the second. It takes MBASIC's names,
  with Level II's `EATEM` and `FINPTR` where MBASIC's labels are for its long names. `ERSFIN`, and the jumps for ERASE
  on zero, stay, though nothing reaches them: there is no ERASE, and nothing sets SUBFLG to 1 (MN8).
- M100-16. Misc.asm, DIMCON, and List.asm's BUFLIN and DEL follow Level II, and take its names, with MBASIC's
  `BGNRST`, `ISFLIO`, `FRMQNT` and `FRQINT`, which Level II lacks; LIST is MBASIC's form, with its `NOSPAL` label.
  BUFLIN is the Model III's, which watches for quotes, DATA and remarks (`CPATC1` to `RESEXP` in Level2.asm, for the
  Model III). STKERR still clears MBASIC's user function words, so they take MBASIC's names (`PRMLEN`, `NOFUNS`,
  `PRMLN2`, `FUNACT`, `PRMSTK`), as does `PRMPRV`, the chain GARBA2 follows, though the Model 100 has no DEF FN. A
  `JMP FCERR` before ISLET, which nothing reaches, loses its label, and so does MBASIC's `MORLN1`: BUFLIN follows
  Level II, which has no label on that instruction, and nothing jumps to it. Microsoft's routines in other modules
  take their names where these modules use them: `POPHRT`, `UMULT`, `PUFOUT`, `CHKSTR`, `CRDO`, `CRDONZ`, `FINLPT`,
  `ISCNTC`, `LINPRT` and `DCXBRT`.
- M100-17. The Model 100's own code in these modules is named in Microsoft's style (SDK): the ON COM, ON KEY and ON
  TIME$ traps' states (`TRPON` to `TRPRUN`, `TRPTBL`, `TRPCNT`, `KEYTRP`), INLIN's editor (`INLBRK`, `INLBS`,
  `INLTAB`, `INLPOS`, `INLFIL`, `INLCOL`, with MBASIC's `INLINC`, `GOODCH` and `INLEND`, whose jobs are the same,
  and `INLCAN`, which erases the typed text where MBASIC's starts the line over), NEXT's double-precision step
  (`DBLNXT`), LIST's end (`LSTEND`) and `HIMEM`, the top of BASIC's memory that CLEAR sets.
- M100-18. Commands.asm is Tandy's own code, with no Microsoft source to follow, so its names are SDK names in
  Microsoft's style: the clock's arguments and its write (`CLKARG`, `TIMARG`, `TIMPAR`, `CLKDIG`, `SETTIM`, and
  Devices.asm's read, `GETCLK`), the trap statements (`TRPSET`, `TRPCMD`, `TIMCMD`, `KEYCMD`, `KEYALL`, `KEYTRS`,
  `TRPSEL`, `TRPLIN`), the 4 ms interrupt (`TICK`, `PWRRLD`), the function keys' listing (`KEYPRT`, `KEYTXT`), the
  graphics (`PSETC`, `GLINE`, `DRWLIN`, `GETXY`), PRINT @ (`PRTAT`), SCREEN's `SETSCR`, CSRLIN's `CSRLN1`, and the
  functions MAXFILES and MAXRAM (`FN_MAX`) and HIMEM (`FN_HIMEM`), by MN2. The RAM files' part follows (M100-19).
- M100-19. Commands.asm's RAM files' part documents Tandy's `KILASC` (M100TR) and takes SDK names: LOAD's and SAVE's
  RAM parts (`LODRAM`, `SAVRAM`, `SAVASC`, `SAVBA`), FILES' `DIRLST`, the deletes (`KILCO`, `KILEDT`, `KILBA`,
  `DELBA`, `DELBLK`, `DELLST`), the directory's search (`FNDFIL`, `FNDBA`, `FNDDO`, `FNDCO`, `FNDEXT`, `NXTDIR`,
  `FREDIR`), its relinking (`LNKFIL`, `NXTFIL`), NEW's `NEWPGM`, SAVE's `NEWBAS`, and `FILARG`, `ISUNSV`, `PRGDIR`
  (the running program's entry), `NAMLEN` and `NAMTXT`, which reads a name for MAKTXT. FILNAM's extension and the
  second name's are written `FILNAM+6` and `FILNAM+9+6`. `GETFNM` and `SKPFIL`, the first names given, are MBASIC's
  and Level II's for other routines, so they were not kept. The Technical Reference says MASDEL keeps BC; it returns
  minus the count deleted, which DELBLK, NEWPGM and KILASC_3 (through L_18DD) rely on.
- M100-20. The math package, Math1.asm and Math2.asm, is Microsoft's BCD package, which neither MBASIC nor Level II
  has: their numbers are binary. The alignment matches almost none of its code, so it was read by hand. A routine that
  does the job of one of theirs takes Microsoft's name, though the code under it is the Model 100's: `DADD`, `DADD3`,
  `DADDAA`, `DSUB`, `DMULT`, `DDIV`, `DNORML`, `DROUND`, `XDCOMP`, `DCOMP`, `FADDS`, `FADD`, `FSUB`, `FMULT`, `FDIVT`,
  `FDIV`, `FCOMP`, `ICOMP`, `ISUB`, `IADD`, `IMULT`, `IDIV`, `IMOD`, `IMULDV`, `INEG` and its family, `UMULT`, `VNEG`,
  `NEG`, `SIGN` and its entries, `VSIGN`, `ISIGN`, `ZERO`, `CONIA`, `MAKINT`, `VALINT`, `CONISD`, `CONIS1`, `CONIS2`,
  `CONSI`, `CONSIH`, `CONDS`, `VALDBL`, `VALSNG`, the moves (`PUSHF`, `MOVFM`, `MOVFR`, `MOVRF`, `MOVRM`, `GETBCD`,
  `INXHRT`, `MOVMF`, `MOVE1`, `MOVVFM`, `VMOVE`, `VMOVFA`, `VMOVFM`, `VMOVAF`, `VMOVMF`, `VMVVFM`, `PSHARG`,
  `POPARG`), the shifts (`DSHFTL`, `DSHFTR`, `DSHFRB`, by digits where MBASIC's go by bits), `POLY` and `POLYX`, `FIN`
  and its parts (`FINEX` to `FINDGD`, `FINEDO`), `FOUT`, `PUFOUT` and Level II's names for its parts (`FOUT1` to
  `FOUTCI`, `FOITBL`, `FOUINI`, `FOUTNV`), `INPRT`, `DCRART`, `DCXHRT`, Level II's `FPWR` for single ^, and the
  constants they name (`FONE`, `DHALF`, `FR4`, `PI2`, `IN2PI`, `SINCON`, `ATNCON`, `EXPCON`, and LOG's `LOGP` and
  `LOGQ`); RND's, `RNDX`, `RNDINI`, `RNDMUL` and `RNDADD`, are MBASIC's. The CINT, CSNG and CDBL handlers (`FN_CINT`,
  `FN_CSNG`, `FN_CDBL`) are Microsoft's FRCINT, FRCSNG and FRCDBL, and keep the handlers' names (MN2). The rest are
  SDK names in the same style (the table below): `DCMPM` takes its number at HL where MBASIC's `DCOMPD` takes it at
  DE, and `BCDADD` adds a count of bytes in B where Level II's `DADDS` adds seven, so neither takes the name; `ABSNEG`
  does MBASIC's `PSHNEG` after negating. `FAC` and its neighbours `FACLO` (an integer), `DFACLO` and `ARG` are
  MBASIC's names, written as offsets (`FAC+8`, `ARG+8`) for the guard bytes; `FBUFFR` is FOUT's buffer, as in MBASIC,
  which POLY, POLYX, POLYX2, DSWAP, DPWR and IPWR also borrow. The RST 6 vector was `VSIGN`, but it goes to `SIGN`,
  for a single or double only; it is `FSIGN` now, and `VSIGN` is Microsoft's, for any type. MBASIC's `MOVRM` reads E,
  D, C and B, low byte first; the Model 100 keeps the routine and the name for a single as PUSHF leaves it and for two
  words in that order, and `MOVRMN` reads a stored single, C, B, E and D. `L_7FF4`, in Startup.asm, which IPWR_11
  calls, waits for Startup.asm's round. A label inside one of Level II's or MBASIC's own named labels is numbered
  after the documented routine around it (M100-12), as MBASIC's `FFXFLV_1` is inside FFXLV3: `FOUTCV_1`, `FFXFLV_1`,
  `FOUBE1_1`.
- M100-21. The screen, keyboard and output drivers, Lcd.asm, LcdDriver.asm, Keyboard.asm and Output.asm, are Tandy's
  own code, read by hand. The screen's control codes and escape sequences take Level II's names for its video driver's
  handlers of the same codes (`DSP`, `DSPCTL`, `DSPHOM`, `DSPUP`, `DSPDWN`, `DSPLFT`, `DSPRHT`, `DSPEOL`, `DSPEOF`,
  `DSPCON`, `DSPCOF`); CR's and BS's handlers are `DSPCRH` and `DSPBS`, since Level II's `DSPCR` and `DSPBSP` do more
  (a new line, a blank: Level II's `DSPBSP` does the job of the Model 100's `DSPDEL`), and the routine that takes the
  new key is `KEYTAK`, since Level II's `KEYDWN` makes its key number. `DELAY` is Level II's name too. Tandy's `CRLF`
  and `BRKCHK` (M100TR) are also Level II's names for other jobs, a printer's new line and page, and BREAK's test;
  they keep Tandy's. MBASIC's are `NAMFIL`, `FILIDX` and `FILFRM` for the file names and numbers, `LPTOUT` for the
  printer (which here also drops a line feed after a carriage return, and CTRL-Z), `CRFIN` for setting the output's
  column (not a file's) to 0, `FININL` (Output.asm) and `QINLIN` (Lcd.asm) for the console. The rest are SDK names
  (the table below): the escape sequences' handlers, `SCRCHR`, which takes every character (Level II's `DSPCHR` is
  only its printable part), the screen's memory and reverse bitmap, TELCOM's previous screen, the LCD's ten HD44102
  drivers, the cursor, the keyboard's scan, queue and decoding, the clock chip, and the optional I/O controller on
  ports $80 to $83, the Technical Reference's term for the device there (`IOC`); the five bytes at $770B (M100-9) are
  `IOCBTC`, its boot command, and the keyboard's tables in Font.asm are named for the modifier they serve, KBFSHF and
  KBFUNC at their first entries, key $2C, with the code reading them from KBFSHF-$2C. `KEYSCN`, `KEYCTL` and `BLKCNT`
  are also the Model III ROM's names (Model3.asm and Model3Equates.asm) for its own keyboard scan, CTRL handling and
  blink counter. MBASIC's `FILPTR` is a table, so the routine that makes a file number current is `FILCUR`. `TBLJMP`,
  the search of a table of codes and routines, serves DSPCTL, DSPESC, INLIN and TEXT. The Model 100 and the Tandy 102
  put different routines at $7304: the 100's, `PIOBLK`, reads a block from ports $70 to $73 and nothing calls it; the
  102's, `USGSTR`, is PRINT USING's. The Technical Reference calls POSIT a routine that gets the cursor's position; it
  sets it, by ESC Y. The routines these call in modules not yet named wait for those modules' rounds: `L_63CD`
  (Text.asm, SCRLIN plus SYSLIN, the last line ESC Y allows; now `LSTROW`, M100-26); `POPALL` (Devices.asm) and
  `BAUDRS` (Io.asm) are named in M100-22, and `CLRMEM`, `DEVNAM`, `FILOUT`, `CPYMEM` and `MOVMEM` in M100-23.
- M100-22. The devices' drivers, the serial port, the cassette and the cold start, Devices.asm, Io.asm, Cassette.asm
  and Startup.asm, are Tandy's own code, read by hand. The Technical Reference's names stay (CHGET, CHSNS, PNOTAB,
  CTON, CTOFF, CASIN, CSOUT, SETSER, TIME, DATE, DAY, INITIO, IOINIT, PRINTR, RCVX, RV232C, SENDCQ, SENDCS, SD232C,
  BAUDST, INZCOM, CLSCOM, CARDET, SYNCW, DATAW, SYNCR, DATAR), and `ISCNTC` is MBASIC's (M100-16), though Level II has
  a keyword table's label TIME and Model III an equate DAY, the day of the month, for other jobs; the rest are SDK
  names (the table below). Each device's driver routines are named for the device and the job, open, close, output
  (`...OUT` or `...PUT`), input (`...IN` or `...GET`) and put back (`...BAK`), from the order DEVDSP's tables list
  them in, which L_5123 (Disk.asm) dispatches; LCD: and LPT: share `LCDOPN`, and COM: and MDM: their output, input and
  put-back. Most of the power's routines are `PWR...`: `PWROFF` saves the registers and stack pointer and marks the
  RAM ($9C0B in D_F5F2, now `PWRMRK`) so that COLD resumes the caller, and `PWRFAL` is the power failure's handler,
  which the RAM image's jump at $F602 reaches (its address is a byte in RAMIMG, not a label). `POPALL` and `POPBDH`
  are the common exits that pop AF, BC, DE and HL, or BC, DE and HL, used across modules. The RS-232 queue's RAM keeps
  its addresses' order: `RMTXOF`, `OWNXOF`, `XONENA`, `SEROPN`, `SNDOFF`, `PORTE8`, `RCVBUF`, 64 bytes, `RCVCNT`, the
  read index at RCVCNT+1, `RCVIN`, RCVERR (the place of a character received with an error), `AUTXOF`, `BAUDPT` and
  `RCVMSK`. `BAUDTB` is the table BAUDST reads from `BAUDTB-2`, for rates 1 to 9. `BYTFRE` and `HEDING` are MBASIC's
  names for the bytes-free message and the sign-on, so the routine that prints the bytes free is `PRTFRE`. The cold
  start's own setup is `COLDIN`, its RAM test `RAMSIZ` and the hook table's filling `HOOKIN`. The callees in modules
  not yet named wait for their rounds: `L_52E4` and `L_5316` (Telcom.asm), `L_5FDD` (Text.asm, now `TXTLP`, M100-26)
  and `L_1BA8` (Commands.asm; now `COLDLP`, M100-27); those in Disk.asm, Files.asm and Directory.asm are named in
  M100-23.
- M100-23. The files, the cassette's files and the directory's helpers, Disk.asm, Files.asm and Directory.asm, are
  read by hand. Disk.asm's file code follows MBASIC's design, so where a routine does the same job it takes MBASIC's
  name: `PRGFIL` (open a file number in a mode), `CLSFIL`, `CLSALL`, `LRUN`, `FILOUT`, `INDSKC`, `DIRDO`, `PRGFIN`,
  `DLINE`, `BINSAV` and `BINLOD` (a disk's binary SAVE and LOAD, here only hooks), beside the names the earlier rounds
  gave (`FILINP`, `FILGET`, `FILIND`, `INPDOR` to `STRCHR`); `RUNFLG` is MBASIC's too. MBASIC's `FILPTR` is its table
  of file blocks; the Model 100 keeps a pointer to its table, `FILTAB`, and the file number FILIDX stores, `FILNUM`.
  The Technical Reference's names stay (MAKTXT, INSCHR, MAKHOL, MASDEL; its MASDEL keeps BC, but the code returns it
  negated). The rest are SDK names: `DEVNAM` reads a device's name and `DEVCAL` jumps to a driver's routine (M100-22's
  tables), `FILCAL` does it for the current file's; the cassette's files are `CAS...` (headers
  `CASHBA`/`CASHDO`/`CASHCO` and `CASFBA`/`CASFDO`/`CASFCO` by the file's type, `CASHDR`, the data block's mark
  `CASWMK` and `CASRMK`, `CASEND`, `CASRDB`, `CASWRB`, `CASCMP`), the CO files' statements `SAVEM`, `CSAVEM`, `LOADM`
  and `CLOADM` by their keywords, with `SAVCO`, `LODCO`, `RUNCO` and the header's RAM `COTOP`, `COLEN` and `COEXE`;
  `CLDVFY` and `CLDVFM` are CLOAD? and CLOADM?. `MOVMEM` and `MOVDWN` copy up and down, `CPYMEM` copies a short block,
  and `CLRMEM` clears one. The ROM's directory, ROMDIR, ends with three hidden entries named after the programmers on
  the Model 100 (Suzuki, Hayashi, RickY): BASIC's unsaved program, the paste buffer and EDIT's file. The menu's
  `BASIC` keeps its name, though Level II's `BASIC` is its own restart at READY. The function keys' texts are
  `FNKTXT`, and BASIC's saved copy `FNKBAS`. The one unnamed callee, `L_5791` (Telcom.asm), which prints a message,
  waits for its module's round.
- M100-24. The main menu, ADDRSS and SCHEDL, Menu.asm, are read by hand. The Technical Reference's names stay (MENU,
  STFNK, CLRFLK, FNKSB, CHKDC, GTXTTB), and the programs' entries keep the names the menu shows (ADDRSS, SCHEDL). The
  rest are SDK names: the menu's own parts are `MNU...` (its slots, `MNUPOS` and `MNUREV`, the keys `MNUSEL`,
  `MNUARW`, with `MNUUP`, `MNULFT` and `MNURIT` for three arrows and `MNUMOV` moving the slot, `MNUENT`, `MNURUN`, the
  date line `MNUCLK`), its RAM `MNUTBL`, `MNUPTR`, `MNUCNT`, `MNUCUR`, `MNULST`, `MNUSCR`, `CLKTXT` and `FMTBUF`;
  ADDRSS's are `ADR...`, its commands `FIND` and `LFND` by their keywords, and the search `STRSRC`. ADDRSS reuses the
  menu's RAM, and TELCOM's FIND some of it: MNUCNT says ADDRSS or SCHEDL, MNUCUR whether LFND prints, MNULST the lines
  left on the page and MNUPTR the file; a missing file's name pointer goes in MNUCUR and MNULST, as a word, for ADRNF.
  TELCOM's FIND shares the search and the Call/More/Quit prompt (`CALPMT`). The Model 100 spells July Jly in the date
  line (`MONTHS`), the Tandy 102 Jul. The menu's error trap, now `MNUERR`, is one the debugger looks up by name, to
  tell the menu from BASIC. Unnamed callees wait for their modules: `L_6370`, `L_5F24`, `L_5F65`, `L_67DF` and
  `L_6A10` (Text.asm, now `FIXGAP`, `PRSSPC`, `TXTFIL`, `FMTLIN` and `LBFOUT`, M100-26) and TELCOM's key table, now
  `TELFNK` (M100-25), and the option ROM's RAM hook `D_F624` too (now `OPTRUN`, M100-27). `DIRRST` is the direct
  mode's reset, not the directory's. The Technical Reference's CHKDC gives HL = the file's start; the code gives its
  directory entry.
- M100-25. TELCOM, Telcom.asm, is read by hand. The Technical Reference's names stay (DISC, CONN, DIAL), TELCOM keeps
  the name the menu shows, and TELCMD and TRMFNK keep the earlier rounds' names. TELCOM's commands take a T before
  their keywords, `TSTAT`, `TCALL`, `TFIND` and `TTERM`, since CALL is an 8085 instruction and FIND is ADDRSS's, and
  STAT and TERM follow for consistency; MENU is the menu's own. The modem's control is named by what the code does:
  `RLYON`, `RLYOFF` and `MDMDIS` for port $A8's relay (bit 0, the telephone unit's signal selection in the Technical
  Reference's I/O map) and modem chip (bit 1), kept in `A8IMG`; `OFFHK` and `ONHOOK` for port $BA's bit 7, which
  DIAL's pulses toggle, break for set and make for clear; `MDMCON` and `CARWT` for the carrier; `PAUSE`, `PAUSEN`,
  `DLY400` and `DLY1MS` for the timed waits. Dialing is `DIALNO`, `PULSE` and `DIALND`, and the login sequence after a
  < is `LOGIN`. TERM's parts are `TRM...`, its function keys' routines by key (`PRVKEY`, `DUPKEY`, `ECOKEY`, `BYEKEY`,
  `UPLOAD`, `DOWNLD`) and their labels' (`DUPLBL`, `ECOLBL`, `WAILBL`, `SETLBL`). The RAM: `PPSFLG` (1 for 10 pulses a
  second, 20 for 20), `DUPLEX`, `PRTECO`, `DLFLG`, `ULFLG`, `DLPTR` (whose low byte LOAD borrows to count lines) and
  `LSTCHR`; the upload borrows TEXT's line buffer, `LINBUF`, and its pointer `LINPTR`, which ADDRSS's FIND uses too.
  `WAIMSG`, which LOAD prints, runs into F6's label `WAITXT`. Unnamed callees wait for TEXT's round: `L_67DF`,
  `L_634A`, `L_6370`, `L_6383`, `L_6396`, `L_6B2D` and `D_670C` (Text.asm, now `FMTLIN`, `OPNGAP`, `FIXGAP`, `CLSGAP`,
  `INSBYT`, `EOFSRC` and `WIDPMT`, M100-26); and `D_F65A`, `D_F67B` and `D_F650` kept their D_ names until M100-27
  (now `UPLLF`, `CURLIN+1` and `FNKMOD`), while `D_F920` and `D_F922` are now `FMTPRT` and `FMTWID` (M100-26).
- M100-26. TEXT and BASIC's EDIT, Text.asm, are read by hand. The Technical Reference names none of TEXT, so all its
  names are the SDK's, after what the code does. EDIT's steps are `EDT...`: it lists the program into a DO file with
  EDIT's own directory entry ($F9AF), TEXT edits it without word wrap, and `EDTLOD` loads it back, `EDTBAD` reopening
  it at the line that would not load. The editor's keys are `TXT...` for its commands (`TXTCPY`, `TXTCUT`, `TXTPST`,
  `TXTFND`, `TXTPRT`, `TXTSAV`, `TXTLOD`, `TXTSEL`), `CSR...` and `MOV...` for the arrows, `WRD...`, `LIN...`,
  `SCR...` and `TXT...` for the shifted and controlled ones. The text keeps a gap of zeros after its ^Z while it is
  edited (`OPNGAP`, `CLSGAP`; `FIXGAP` closes one left behind as the menu starts and TERM ends), so `INSBYT` and
  `DELBYT` move only the text after the cursor. The screen's rows are kept in `ROWTBL`, a word a row: the line before
  the cursor's row (for RDRROW), the line each row starts, the address after the last, $FFFF for a row past the text
  and $FEFE, or a high byte of $FE, for one to redraw.
  `FMTLIN` formats a line into `LINBUF` for a screen or the printer (`FMTPRT`, `FMTWRP`, `FMTWID`), and `RDRFRM` and
  `RDRROW` redraw. The RAM: `EDTFLG`, `EDTSYS`, `EDTADR` (EDIT's file's address, in its directory entry at $F9AF),
  `PSTADR` (the paste buffer's, in the entry at $F9A4), `TXTBEG`, `TXTEND`, `TXTRET`, `TXTPOS`, `SELBEG`, `SELEND`,
  `KEYLST`, `KEYPRV`, `MSGFLG`, `FNDSTR`, `TMPFLG`, `TXTTMP`, `LINSAV`, `LINCOL`, `PRTWID` (with the width's text
  after it), `SPRTXT` (what SHIFT+PRINT types), `LBLENA` (LABEL allowed) and `FILBF0` (file 0's buffer). `TXTPOS`
  holds a text offset, a saved cursor position or an address, by the routine, and `TMPFLG` the selection's reverse
  video while formatting or CPYPST's hole flag. `FMTPRT` is 0 for TEXT's screen, 1 for printing and TELCOM's upload,
  and $FF for FIND's screen. FMTPRT, FMTWRP and FMTWID were D_F920 to D_F922 in M100-24 and M100-25. Found while
  reading: under EDIT, F8's label is written as Exit by two LXI H of its letters, which the disassembly had read as an
  address inside the character set (`D_7845`, now gone); a Save to: or Load from: name without a device is the
  cassette's; CUT without room for a copy moves the selection 256 bytes at a time through file 0's buffer; and
  `ADRPOS` halts the computer (DI, HLT) for an address past the screen's text.
- M100-27. The last disassembler names go. The Tandy 102's four routines in Commands.asm are `NXTDR2` (its NXTDIR for
  LNKFIL, reading a $F0 entry as done), `TXTFN2` (TEXT's FIND's start on the 102), `RSTENT` (the reset, entering COLD
  with A = 0) and `COLDLP` (COLD's delay loop's jump back). The RAM image the cold start copies to $F5F0 gives its own
  names: `RAMMRK` ($8A4D, the RAM's mark), `PWRMRK` ($9C0B after POWER OFF), the hooks `INIHK` (called at a resume and
  at a reset that keeps the RAM, but not one back to EDIT), `R55HK`, `R65HK`, `R75HK` and `TRAPHK` (the interrupts'),
  `OPTCHK` (a routine that reads an option ROM's bytes at $40 and compares them with TC on the Model 100, AB on the
  102), `OPTRUN` (which runs the option ROM from 0) and `OPTROM` ($FF when one is there), and LINE's step instructions
  `STPSHR` and `STPLNG`. The clock's are `CLKBUF` ($F923, with its fields as offsets: `CLKBUF+8` the day of the week,
  `+9` the month, `+10` the year), `TICKCN`, `HLFCNT`, `CLKNOW`, `ALARM`, `ALMFLG` and `LSTMON`. The rest: `FNKMOD`
  (bit 7 for TEXT's PASTE, bit 6 for TERM's keys), `KEYWAT` ($FF while a key is awaited, 1 after a power failure),
  `LSTPNT` (LINE's last point), `UPLLF` (an upload's line feeds, which nothing sets), `FILKND` (LNKFIL's file kind),
  `UNSADR` (the unsaved program's address, in its entry at $F999), `IPLTXT` (IPL's name), `LSTFST` and `LSTNXT`
  (LIST's range for EDIT), `RAMBOT`, `NODRAW`, `MNUFLG` (set while the menu runs, read nowhere), `HOOKNO`, `LODOFS`
  (how far the DO file read through file 0, by LOAD or EDIT, has moved since its open as lines are stored), `DIRSTP`,
  `IOCSAV` and `IOCNBT` (the I/O controller's status and its boot's inhibit), and `IOCBUF` ($E000, where its boot
  loads). Bytes of named variables become offsets: TERM's $40 into `CURLIN+1`, which makes TICK keep the power on as
  for a running program, and `RAMBOT+1`, `VARTAB+1` and `IPLTXT+1`. `UNUSED` ($F787) is cleared at a cold start and
  read nowhere.

## Names that are not Microsoft's or Tandy's

| Names | What |
| --- | --- |
| `RESET`, `TRAP`, `CHRGET`, `GETYPE`, `FSIGN`, `RST55`, `RST65`, `RST38`, `RST75`, `HOOK` | The restarts and interrupts (M100-3; `FSIGN`, M100-20). |
| `DECDSP`, `RAMIMG`, `ERRMSG` | The interpreter's tables, beside `FUNDSP`, `RESLST`, `STMDSP`, `OPTAB`, `DBLDSP`, `SNGDSP`, `INTDSP` and `ERRTAB`, which are Microsoft's names for the same tables in MBASIC. `DECDSP` is the conversions before `DBLDSP`; each type has six routines, + - * / ^ and compare. |
| `RWERR`, `IEERR`, `BNERR`, `FFERR`, `AOERR`, `EFERR`, `NMERR`, `DSERR`, `FLERR`, `CFERR` | RESUME without error's entry and the file errors' (M100-4). |
| `LCDCTL`, `ESCTAB`, `INLCTL`, `DEVTAB`, `DEVDSP`, `LCDDEV` to `RAMDEV`, `TELCMD`, `TRMFNK`, `ADRCMD`, `TXTCTL`, `TXTINL`, `ROMDIR` | The Model 100's own tables: the screen's control characters and escape sequences, INLIN's keys, the devices' names, the devices' driver tables and each driver's own (LCD:, CRT: and LPT: have three routines, the others five), TELCOM's commands and terminal keys, ADDRSS's and SCHEDL's commands, TEXT's keys and the ROM's directory entries. |
| `BASIC`, `TEXT`, `TELCOM`, `ADDRSS`, `SCHEDL` | The ROM's programs, named as the menu shows them. |
| `COLD` | The cold start. |
| `DIRTBL`, `DOSTRT`, `COSTRT`, `MNUNAM` | The file directory, the starts of the DO and CO files, and the menu's file name: what is typed at Select:, each name it formats for the screen and the name CHKDC looks for. It was first `PRGNAM`, read as the running program's name, which it is only when a name is typed at Select:. |
| `ST_DEF_1` to `ST_DEF_3`, `DBLFOR`, `PUTFID`, `GOTOLN`, `ULERR`, `TRPGOS`, `DATAPH`, `ONTRAP`, `PRINTS`, `EXTIGN`, `LETCN7` | Points in the Model 100's own statements: DEFINT to DEFSTR as DEF and a word, FOR's double-precision path, the push of FOR's token, GOTO's search for the line in DE, the Undefined line entry (by its letters, M100-4, where MBASIC has `USERR`), the GOSUB an event trap makes, the skip of a statement for an empty INPUT reply, ON COM (or MDM), KEY and TIME$ GOSUB, a string PRINT prints without the fit check, ?Extra ignored, and LET's copy. |
| `VALPTR`, `VALCHR`, `ERRVEC`, `OUTSUB`, `INPSUB` | The byte VAL zeroes and its old value, the vector a program's own error routine sets ($F652), and the OUT and IN instructions in the RAM code's block. `OUTPRT` and `INPORT`, their port bytes, are MBASIC's SDK names. |
| `TRPON` to `TRPRUN`, `TRPTBL`, `TRPCNT`, `KEYTRP` | The ON COM, ON KEY and ON TIME$ traps' states and the routines that keep them (M100-17). |
| `INLBRK`, `INLBS`, `INLTAB`, `INLPOS`, `INLFIL`, `INLCOL` | INLIN's line editor and its reading of a LOADed file (M100-17). |
| `SETTIM`, `CLKARG` to `CLKDIG`, `GETCLK` (Devices.asm), `TIMCMD`, `TRPSET` to `TRPLIN`, `TICK`, `PWRRLD`, `KEYPRT`, `KEYTXT`, `PSETC`, `GLINE`, `DRWLIN`, `GETXY`, `PRTAT`, `SETSCR`, `CSRLN1` | Commands.asm's statements and the 4 ms interrupt (M100-18). |
| `LODRAM`, `SAVRAM`, `SAVASC`, `SAVBA`, `DIRLST`, `KILCO`, `KILEDT`, `KILBA`, `DELBA`, `FILARG`, `ISUNSV`, `FNDCO`, `FNDDO`, `FNDBA`, `FNDEXT`, `FNDFIL`, `NXTDIR`, `FREDIR`, `NEWPGM`, `DELLST`, `DELBLK`, `LNKFIL`, `NXTFIL`, `NEWBAS`, `NAMLEN`, `NAMTXT`, `PRGDIR` | Commands.asm's RAM files: LOAD, SAVE, FILES, KILL, NAME and NEW's parts, and the directory's routines (M100-19). |
| `DADDV`, `DADDM`, `DSUBM`, `DMULM`, `DDIVM`, `DCMPM`, `DSQUAR`, `MANSUB`, `BCDADD`, `MULDBL`, `FACINT`, `FACLEN`, `MOVAR`, `MOVRMN`, `VMOVAM`, `MOVE1D`, `MOVEUP`, `MOVEDN`, `MOV8HD`, `MOV8DH`, `DMOVAF` to `DMOVMF`, `PUSHDF`, `PUSHDM`, `POPDF`, `POPDM`, `DSWAP`, `ABSNEG`, `POLYX2`, `ATNLT1`, `ATNSER`, `RNDCLR`, `RNDSET`, `DPWR`, `IPWR`, `PWRMUL`, `PWRINT`, `FOUTLZ`, `FOUTDV`, `FOUTSD`, `CONTBL` | The math package's own: the double-precision operations on a number at HL, the BCD helpers, the 8-byte moves and pushes, the functions' parts, the ^ operator's, and FOUT's for BCD digits (M100-20). |
| `ESCRSM`, `REVIF`, `BOTLIN`, `SCRCHR`, `DRWCHK`, `LSTLIN`, `ESCY`, `ESCST`, `ESCEND`, `DSPESC`, `ESCNST`, `ESCRES`, `RVSON`, `RVSOFF`, `SYSON`, `SYSOFF`, `LCKON`, `LCKOFF`, `CSRSET`, `DSPTAB`, `DSPLF`, `DSPCRH`, `DSPBS`, `DSPDLN`, `DSPILN`, `DSPDEL`, `DSPERL`, `DSPCLS`, `DSPPUT`, `GETCEL`, `PUTCEL`, `CELADR`, `REVSET`, `REVBIT`, `REVFLP`, `PRVCLR`, `PRVSCR`, `PRVSHW`, `REDRAW` | The screen's escape sequences, its memory and reverse bitmap, and TELCOM's previous screen (M100-21). |
| `TBLJMP` | The search of a table of codes and routines that the screen's control codes and escape sequences, INLIN and TEXT use (M100-21). |
| `LCDCEL`, `LCDRD`, `LCDWR`, `LCDXFR`, `LCDSTP`, `LCDALL`, `LCDSEL`, `LCDWT`, `CELTOP`, `CELBOT`, `DRVALL`, `PLTTOP`, `PLTBOT`, `INTOFF`, `INTON`, `INTRET`, `BELL`, `BUZZ`, `IOCTST` to `IOCIN`, `IOCBTC` | The LCD's drivers, the clock interrupt's mask and exit, the buzzer, and the optional I/O controller (M100-21). |
| `KEYSCN`, `KEYNEW`, `KEYTAK`, `BRKKEY`, `KEYDEC`, `KEYIDL`, `KEYCTL`, `KEYCAP`, `KEYNUM`, `SHFBRK`, `KEYMOD`, `KBNORM` to `KBCARW`, `CLKRD`, `CLKWR`, `CLKCMD`, `CSRBLK`, `CSRINV`, `HIDCSR`, `SHWCSR`, `DRWCHR`, `SETCEL`, `FONT` | The keyboard's scan, decoding and tables, the clock chip, the cursor and the character set (M100-21). |
| `PIOBLK`, `USGSTR`, `RCVDEL` | The routines at $7304: the Model 100's block read from ports $70 to $73, and the Tandy 102's PRINT USING and TELCOM helpers (M100-21). |
| `NAMSTR`, `NAMCHR`, `FILCUR` | Output.asm's: a file name in memory, and a file number made current (M100-21). |
| `SCRNUM`, `SCRLIN`, `SYSLIN`, `SCRLCK`, `CSRFLG`, `LCDCSR`, `ESCSTA`, `REVFLG`, `REVMAP`, `PRVBUF`, `LPTLST`, `LPTOK`, `PORTE8`, `KBTICK`, `KBIDLE`, `KBRAW`, `KBDEB`, `KBMOD`, `KBMDS`, `KBRPT`, `KBNEW`, `KBKEY`, `KBBIT`, `KBADR`, `KBCNT`, `KBSPC`, `CELBUF`, `CSRSTA`, `BLKCNT`, `CELROW`, `CELCOL`, `CELPTR`, `DRWSP`, `IOCCMD`, `IOCFLG` | The drivers' RAM (M100-21). |
| `KEYGET`, `PSTKEY`, `PSTCHR`, `KEYWT`, `LBLKEY`, `LBLSET`, `KEYCON`, `KEYCOF` | CHGET's parts: a function key's text, the paste buffer, the wait for a key and the special keys (M100-22). |
| `PWRREQ`, `PWRFAL`, `PWROFF`, `PWRHLT`, `PWRCON`, `PWRNUM`, `SETPWR`, `POPALL`, `POPBDH` | The power: the timer's request, the failure, POWER's forms, and the exits that resume (M100-22). |
| `CASRDL`, `CASWRL`, `CTOERR`, `IOERR`, `CASBYT`, `CASBIT`, `CASZER`, `CASHLF`, `CASCYC`, `CASSHF`, `CASMTR`, `CASBLK` | The cassette: leaders, bits, half cycles, the motor and blocks (M100-22). |
| `LCDOPN`, `OPNFIN`, `LCDOUT`, `DEVDON`, `CRTOPN`, `CRTOUT`, `RAMOPN`, `RAMCLS`, `RAMUNO`, `RAMOUT`, `RAMIN`, `RAMBAK`, `RAMWR`, `RAMPBK`, `CASOPN`, `CASCLS`, `CASPUT`, `CASGET`, `CASBAK`, `BUFCNT`, `BUFPUT`, `BUFIDX`, `BUFADR`, `LPTPUT`, `COMOPN`, `MDMOPN`, `COMCLS`, `MDMCLS`, `COMPUT`, `COMGET`, `COMBAK`, `SETBAK`, `WNDOPN`, `WNDCLS`, `WNDGET`, `WNDBAK`, `DEVGET`, `GETBAK` | The devices' drivers' routines and their buffers' and put-back characters' helpers (M100-22). |
| `STKINC`, `STKADJ`, `FN_TIME`, `FN_DATE`, `FN_DAY`, `DAYNAM`, `STRBUF`, `PUTDG2`, `PUTDG1`, `PUTDGA` | The FOR loops' addresses moved after the files move, and TIME$, DATE$ and DAY$ (M100-22). |
| `RCVINT`, `RCVIDX`, `SDCHR`, `XONCHK`, `BAUDRS`, `BAUDTB`, `EDGWT`, `XONON`, `XONOFF`, `SERCLR` | The serial port: the receive interrupt and queue, XON/XOFF, the baud rate and the modem's carrier (M100-22). |
| `IORSM`, `COLDIN`, `SIGNON`, `PRTFRE`, `HOOKIN`, `RAMSIZ`, `CLKINI`, `SETMAX`, `DBLARG`, `BUFCOM` | The cold start's parts, the sign-on, MAXFILES's room, and two helpers at the ROM's end (M100-22). |
| `FNKPTR`, `PSTPTR`, `PSTLST`, `CSRSAV`, `PWRSET`, `PWRCNT`, `PWRDUE`, `PWRSP`, `CASPBK`, `COMPBK`, `SERSET`, `RMTXOF`, `OWNXOF`, `XONENA`, `SEROPN`, `SNDOFF`, `RCVBUF`, `RCVCNT`, `RCVIN`, `RCVERR`, `AUTXOF`, `BAUDPT`, `RCVMSK`, `CASPOL` | The devices' RAM (M100-22). |
| `DEVNAM`, `DEVCAL`, `FILCAL`, `INPRET`, `CLSFIN`, `LODTXT`, `LODFIL`, `LODMAN`, `SAVLST`, `CLRBUF`, `CLRMEM`, `CURBUF`, `PSWRET` | The files' helpers: a device's name, the jumps to a driver's routine, a close's and an input's ends, loading and saving a program as text (M100-23). |
| `DIRSET`, `DIRNAM`, `SWPNAM`, `PSTCLR`, `CASSAV`, `CASWRB`, `SAVEM`, `CSAVEM`, `SAVCO`, `MEMARG`, `SYNQNT`, `CASLOD`, `CASRDB`, `CLDERR`, `CLDTXT`, `CLDVFY`, `VFYMSG`, `LOADM`, `CLOADM`, `LODCO`, `COCHK`, `HIMCHK`, `GETHDR`, `CPYHDR`, `CPYMEM`, `RUNCO`, `CLDVFM`, `CASCMP`, `PRTADR`, `TOPMSG`, `ENDMSG`, `EXEMSG`, `CASNAM`, `CASHBA`, `CASHDO`, `CASHCO`, `CASEND`, `CASWMK`, `CASFBA`, `CASFDO`, `CASFCO`, `CASHDR`, `CASRMK`, `PRTSKP`, `PRTFND`, `PRTFNM`, `FNDMSG`, `SKPMSG` | The directory's entries, the paste buffer, and the cassette's and RAM's BA, DO and CO files (M100-23). |
| `OPNHOL`, `ADJPTR`, `MOVMEM`, `MOVDWN`, `IOCSET`, `PRTSK2`, `LNKCLR`, `BASRET`, `LLSMSG`, `SETSTK`, `FNKSAV`, `FNKRST`, `CMDSRC` | Directory.asm's: the file area's holes and copies, the Tandy 102's patches, BASIC's entry, the function keys' copies and the commands' table search (M100-23). |
| `FILTAB`, `FILNUM`, `PBKTBL`, `COTOP`, `COLEN`, `COEXE`, `LODFLG`, `EXEJMP`, `FNKTXT`, `FNKBAS` | The files' RAM, the jump CALL and the CO files' exe go through, and the function keys' texts with BASIC's copy (M100-23). |
| `MNUSEL`, `MNUSPC`, `MNUARW`, `MNUMOV`, `MNUUP`, `MNULFT`, `MNURIT`, `MNUENT`, `MNUERR`, `MNUSLT`, `MNURUN`, `JMPHL`, `MNUFIL`, `FMTNAM`, `MNUPOS`, `MNUREV`, `MNUTOP`, `MNUCLK`, `PRTTXT`, `COPY2`, `COPYN`, `CMPSTR`, `DIRSRC`, `GETWRD`, `MONTHS`, `CPYMSG`, `NOFMSG`, `MNUTYP`, `SELMSG`, `BSMSG`, `UNDMSG`, `EMPTXT`, `NOFNK`, `BASKEY`, `PRGRST`, `DIRRST`, `STKRST`, `GETKUP`, `HOME1`, `MNUKEY`, `MNUCHR`, `TYPCNT`, `MNUBS` | The main menu: its slots, keys and selection, the date line, the texts it prints and the function keys it sets (M100-24). |
| `FNDADR`, `MNUMSG`, `ADRSTR`, `ADRNF`, `ADRRUN`, `ADRPRM`, `ADRERR`, `FIND`, `LFND`, `ADRFND`, `STRSRC`, `SKPLIN`, `NEXTCH`, `CALPMT`, `POPDRT`, `MORPMT`, `GETMQ`, `ADRNAM`, `NFMSG`, `ADRPMT`, `SCHPMT`, `SCHNAM`, `ADRFNK`, `MORFNK`, `CALFNK`, `SKPSPC`, `FNDSET`, `PAGSET`, `FMTSET`, `PAGCNT` | ADDRSS and SCHEDL: the prompt, FIND and LFND, the search, and the More/Quit prompts TELCOM shares (M100-24). |
| `MNUTBL`, `MNUPTR`, `MNUCNT`, `MNUCUR`, `MNULST`, `MNUSCR`, `CLKTXT`, `FMTBUF` | The menu's RAM, which ADDRSS reuses (M100-24). |
| `TELERR`, `TELPRM`, `TELMSG`, `TELFNK`, `TSTAT`, `STATPR`, `PPSMSG`, `STATST`, `STATPS`, `CALFND`, `TCALL`, `CALMSG`, `TFIND`, `PRTREC`, `PRTPHN`, `RECCHR` | TELCOM's prompt and its STAT, CALL and FIND commands (M100-25). |
| `OFFHK`, `ONHOOK`, `RLYON`, `RLYOFF`, `MDMDIS`, `OUTA8`, `MDMCON`, `MDMORG`, `CARWT`, `PAUSE`, `PAUSEN`, `DLY400`, `DLY1MS`, `DIALNO`, `DIALND`, `LOGIN`, `LOGNXT`, `PULSE` | The modem's line, relay and carrier, the waits, and dialing with its login sequence (M100-25). |
| `TRMKEY`, `TTERM`, `TRMRUN`, `TRMLP`, `TRMBRK`, `TRMERR`, `TRMFN`, `TRMF6`, `TRMF7`, `PRVKEY`, `DUPKEY`, `DUPLBL`, `ECOKEY`, `ECOLBL`, `WAILBL`, `SETLBL`, `DUPTXT`, `ECOTXT`, `WAIMSG`, `WAITXT`, `UPLOAD`, `UPLEND`, `RCVSHW`, `DOWNLD`, `DLEND`, `DLCHR`, `DLABRT`, `ULABRT`, `DLFILT`, `BYEKEY`, `TRMEND`, `UPLMSG`, `UPLWRD`, `DNLMSG`, `DNLWRD`, `ABTMSG`, `NOFILE`, `DSCMSG`, `NEWPRT` | TERM: its loop, function keys and labels, uploading and downloading, and their messages (M100-25). |
| `PPSFLG`, `DUPLEX`, `PRTECO`, `A8IMG`, `DLFLG`, `ULFLG`, `DLPTR`, `LSTCHR`, `LINPTR`, `LINBUF` | TELCOM's RAM, and TEXT's line buffer, which the upload borrows (M100-25). |
| `TXTPMT`, `TXTMSG`, `TXTPFK`, `TXTFNK`, `TXTSPR`, `TXTFIL`, `TXTEDT`, `TXTLP`, `TXTNOP`, `TXTESC`, `TXTLIT`, `TXTINS`, `INSRDR`, `MEMFUL`, `RSTPOS`, `FULMSG`, `TXTCR`, `TXTBS`, `TXTDEL`, `RDRCUR`, `TXTKEY`, `PRSSPC`, `ILLMSG`, `NULNAM`, `SPCMSG`, `TXTWRD` | TEXT's prompt, its editor's loop and its typing keys (M100-26). |
| `EDTTXT`, `EDTRUN`, `EDTLOD`, `EDTEND`, `EDTERR`, `EDTBAD` | BASIC's EDIT, through TEXT (M100-26). |
| `CSRRGT`, `CSRDN`, `CSRLFT`, `CSRUP`, `MOVRGT`, `MOVDN`, `MOVLFT`, `MOVUP`, `POSOK`, `WRDRGT`, `WRDLFT`, `NXTSTP`, `PRVSTP`, `SCRTOP`, `SCRBOT`, `LINEND`, `LINBEG`, `TXTTOP`, `TXTBOT` | TEXT's cursor keys (M100-26). |
| `TXTSEL`, `SELOFF`, `SELUPD`, `INSEL`, `SELRNG`, `SRTPTR`, `TXTCPY`, `TXTCUT`, `CUTMOV`, `SELPST`, `CPYPST`, `TXTPST`, `TXTFND`, `TXTPRT`, `TXTRES`, `PRTERR`, `FMTRST`, `TXTSAV`, `FILPMT`, `TXTLOD`, `LODERR`, `WIDPMT`, `SAVPMT`, `LODPMT`, `NOMTCH`, `STRPMT` | TEXT's selection, copy, cut, paste, FIND, printing, SAVE and LOAD (M100-26). |
| `PMTPRP`, `BOTFRE`, `ABTSHW`, `MSGSHW`, `BOTMSG`, `KEYFLS`, `CPYSTR`, `BOTCLR`, `MSGCLR`, `BOTRDR`, `PMTNUL`, `PROMPT`, `PMTBRK`, `PMTEND`, `PMTTAB`, `PMTCHR` | TEXT's bottom row: messages and prompts (M100-26). |
| `OPNGAP`, `FIXGAP`, `CLSGAP`, `INSBYT`, `DELBYT`, `FNDEND`, `EOFSRC` | The gap after the edited text (M100-26). |
| `SHWBOT`, `SHWROW`, `SHWTOP`, `SHWMID`, `SHWAT`, `SHWPOS`, `CSRPOS`, `ADJINS`, `ADJDEL`, `SCRUP`, `TBLUP`, `SCRUPR`, `SCRUPL`, `SCRDNR`, `SCRDNL`, `LSTROW`, `BOTPOS`, `RDRROW`, `RDRFRM`, `SHWLIN`, `LBFOUT`, `ROWSET`, `CURSET`, `ROWEND`, `CURROW`, `ROWADR`, `PRVLIN`, `LINBCK`, `PRVSET`, `ADRPOS`, `COLCNT`, `CSRADR`, `LINBAK`, `TOPCMP` | TEXT's screen: its rows' table, scrolling, redrawing and the cursor's address (M100-26). |
| `FMTLIN`, `PRTEOL`, `FMTCTL`, `FMTEOF`, `FMTCR`, `FMTPUT`, `LBFPUT`, `BUFBAK`, `FMTEND`, `PUTCRL`, `FMTREV`, `ISBRK`, `BRKCHR`, `BRKTAB` | Formatting a line into LINBUF, with word wrap (M100-26). |
| `EDTFLG`, `EDTSYS`, `EDTADR`, `PSTADR`, `TXTBEG`, `TXTEND`, `TXTRET`, `TXTPOS`, `SELBEG`, `SELEND`, `KEYLST`, `KEYPRV`, `MSGFLG`, `FNDSTR`, `TMPFLG`, `TXTTMP`, `LINSAV`, `LINCOL`, `ROWTBL`, `FMTPRT`, `FMTWRP`, `FMTWID`, `PRTWID`, `SPRTXT`, `LBLENA`, `FILBF0` | TEXT's and EDIT's RAM, and the shared flags it uses (M100-26). |
| `NXTDR2`, `TXTFN2`, `RSTENT`, `COLDLP` | The Tandy 102's own routines in Commands.asm (M100-27). |
| `RAMMRK`, `PWRMRK`, `INIHK`, `R55HK`, `R65HK`, `R75HK`, `TRAPHK`, `OPTCHK`, `OPTRUN`, `OPTROM`, `STPSHR`, `STPLNG` | The RAM image's marks, hooks, option ROM routines and LINE's steps (M100-27). |
| `CLKBUF`, `TICKCN`, `HLFCNT`, `CLKNOW`, `ALARM`, `ALMFLG`, `LSTMON` | The clock's buffer, TICK's counters, the alarm and the year's carry (M100-27). |
| `FNKMOD`, `KEYWAT`, `LSTPNT`, `UPLLF`, `UNUSED`, `FILKND`, `UNSADR`, `IPLTXT`, `LSTFST`, `LSTNXT`, `RAMBOT`, `NODRAW`, `MNUFLG`, `HOOKNO`, `LODOFS`, `DIRSTP`, `IOCSAV`, `IOCNBT`, `IOCBUF` | The rest of the RAM the ROM uses (M100-27). |
| `DDVEND`, `DDVSOR`, `DDVLEN`, `DEXP`, `MULTBL`, `DTEMP` | The math package's RAM: DDIV's places (DDVEND also FACINT's) and the divisor's length, the result's sign and exponent below the FAC, DMULT's multiples, and the double DMULT, DDIV, EXP and RND keep beside them. |
| `LOG10E`, `DZERO`, `SQRT10`, `TWOLOG`, `LN10`, `TAN15`, `SQRT3`, `PI6`, `EXPDEN` | The functions' constants and coefficient tables. |
| `DBLNXT`, `LSTEND`, `HIMEM` | NEXT's double-precision step, LIST's end, and the top of BASIC's memory ($F5F4). |
| `STKTOP` | Level II's name (Level2.asm) for the bottom of string space, which the stack sits below: MENU sets it from `MEMSIZ`, and CLEAR, the stack and string space are bounded by it. |

## Open questions

- Every label and RAM equate in the ROM is named (M100-27). `UNUSED` ($F787) is cleared at a cold start and read
  nowhere, and `DIRSTP` is tested and cleared but never set; what they were meant for is unknown.
- Microsoft's names taken from blocks of four or five instructions are the likeliest to be wrong. They are in the
  interpreter and the string package, where the code follows MBASIC's closely; the modules' naming checks each.
- The Technical Reference names only entry points. Covington's System ROM Map, which names much more of the ROM, was
  not found; the ROM's own names for most of its routines are unknown.
