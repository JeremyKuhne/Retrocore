# MBASIC: naming log

`src/Retrocore.Machines.Kaypro/Roms/Mbasic/`: Microsoft's BASIC-80 5.21 for CP/M, `MBASIC.COM`, in 19 modules and
`Equates.asm`, assembling byte for byte to the program (`KayproTests.MbasicSourceMatchesMbasicCom`). The modules' labels
are converted to the maintained style ([ConvertingSources.md](../ConvertingSources.md)), module by module:
[Equates converted](#equates-converted-2026-12-09),
[Tables and variables converted](#tables-and-variables-converted-2026-12-09),
[Interpreter and statements converted](#interpreter-and-statements-converted-2026-12-10),
[PRINT, LINE INPUT, INPUT and READ converted](#print-line-input-input-and-read-converted-2026-12-10),
[The evaluator converted](#the-evaluator-converted-2026-12-22),
[LIST to strings converted](#list-variables-small-statements-console-line-input-and-strings-converted-2026-12-22),
[The math package converted](#the-math-package-converted-2026-12-22) and
[CHAIN, the disk and the startup converted](#chain-the-disk-and-the-startup-converted-2026-12-22). This log records
where each name came from, which names are the SDK's, and which Microsoft names are in doubt.

## Sources and citations

- **GW**: [GW-BASIC's MIT-licensed source](https://github.com/microsoft/GW-BASIC), Microsoft's 8086 BASIC, translated
  from the same 8080 source as MBASIC, whose routines it holds in nearly the same order under the same names. MBASIC
  lacks GW-BASIC's graphics, sound and PC hardware code.
- **L2**: [Level2.asm](../../src/Retrocore.Machines.Trs80/Roms/Level2.asm), the SDK's TRS-80 Level II BASIC: Z80
  Microsoft BASIC of the same family, with its math package and much of its interpreter the same code. It supplied
  names where the GW files read (below) lost them: the math package's, EDIT's and the FAC's parts.
- **Memory**: names recalled from Microsoft's 8080 source, found in neither GW nor L2. They are listed under
  [Microsoft names in doubt](#microsoft-names-in-doubt) until a source confirms them.
- **SDK**: descriptive names made for this source, in Microsoft's style (uppercase, at most six or so letters), where
  no Microsoft name was found.

**Only part of GW was read.** The naming used 17 of GW's files: GWMAIN, GWEVAL, GWLIST and GWSTS (MBASIC's BINTRP),
BIMISC, BISTRS, BIPTRG, BIPRTU, MATH1, MATH2, NEXT86, DSKCOM, FIVEO, GWDATA, GWRAM, GWINIT and IBMRES. The repository
has more, among them these, which hold MBASIC's routines: GIO86 (PRINT and the file-number routines), GIODSK and GIOCOM (disk files),
CALL86 (CALL), SCNEDT (the line editor's entries), and GIOCON and GIOLPT (console and printer). The review of this log
searched all of GW for every name below, and the tables say where a name the naming took from L2 or memory, or made
itself, is in GW too; what that search cannot do is match the unread files' routines to MBASIC's. Names in those files that were never matched to MBASIC's code are the first
[open question](#open-questions).

## How it was done

The source was first disassembled with the SDK's hints and named only where the dialect and the debugger needed names
(the tables, the statement and function handlers, the error entries and the interpreter's core). It was then split
by GW-BASIC's modules into 19 files, and each group of one or two was named and documented by its own agent, in its own
copy, with one brief: Microsoft's names by matching the code against GW and L2, descriptive ones where neither has a
name, every routine documented, operands that are addresses made symbols, and the bytes unchanged after every step.
Integration merged the groups' rename maps, settled the names they clashed on (MN4), moved routines that fall into
the next module, and named the tokens, error codes and crunched constants in `Equates.asm`.

## Decisions

The IDs are MN.

- MN1. Microsoft's name wherever GW has the routine or variable at that place in the code; L2's where the GW files
  read have no counterpart (the math package, EDIT, the FAC's bytes).
- MN2. Statement and function handlers are named for their keyword, `ST_FOR` and `FN_LEFT`, as in Level2.asm, not by
  Microsoft's names for them (`FOR`, `LEFT$`, `CALLS`), which are not valid labels or clash with the tokens.
- MN3. A label inside a routine that Microsoft did not name is named after its routine, `FN_CINT_4`, the SDK's rule.
  These are not listed below.
- MN4. Where two modules both have a Microsoft local of the same name, it stays in the module it is most known for and
  the other takes a variant:
  - `STR1` stays in Strings.asm (BISTRS's `STR$1`, with the `$` dropped as in MN5); CRUNCH's in Interpreter.asm is `KRNSTR`, after CRUNCH's other K labels.
  - `FCERRG` stays in List.asm (DELETE's); CHAIN's check in Chain.asm is `CHNFCG`.
  - `NOTSPC` stays in Console.asm (PRINT USING's); LINE INPUT #'s in Disk1.asm is `NTSPCI`.
  - `FOUTFX` stays the routine in Math3.asm (L2's); the variable in Storage.asm that selects FOUT's fixed-notation pass
    is `FOUFIX`. GW's order suggests `FLGSCN` (GWDATA) at that address, unconfirmed.
- MN5. One label where GW has several at one address: `HOCFIN` (Evaluator.asm) stands for GW's `HEXFIN`, `OCTFIN` and
  `HOCFIN`, and `NXTDO` (Misc.asm) for `NXTDO` and `NXTDOA`. GW's `ISMID$` is `ISMID`, as `$` is not a label's
  character.
- MN6. `STPEND` is at `$4416`, where Microsoft (and L2) have it: Control-C's entry from INPUT, LINE INPUT and
  RANDOMIZE's prompt for a seed. The first naming had put it on `$440C`, which is Microsoft's `CONSTP`.
- MN7. The debugger looks up `NEWSTT`, `GONE`, `READY`, `ERROR`, `ST_RUN`, `ST_CONT`, `CONSTP`, `STPEND` and `ENDCON`
  ([KayproDebugTarget.Basic.cs](../../src/Retrocore.Hosting/KayproDebugTarget.Basic.cs)), including a name kept only in
  `Also:`. A conversion that drops one of those names loses the BASIC thread.
- MN8. Code nothing reaches keeps its label when Microsoft named it or when the label carries documentation: `DATAH`
  (Statements.asm), `CONSOL` (Evaluator.asm), and the unused constants `IN2PI` (GW's `$IN2PI`) and `FR4` (Math3.asm).
  Unlabelled dead code is commented as such: Level II's `MLDVEX` and the `LD HL,OVERR` FRCINT left in Math1.asm, the
  `DEC B` in LineInput.asm, and the "Owned by Microsoft" text in Init.asm that nothing prints.
- MN9. Tokens, function numbers and error codes are `TK_`, `TF_` and `ERR_` constants, as Level2.asm names its tokens
  and errors, with GW's suffixes for the errors (`ERRSN` is `ERR_SN`). The crunched constants' types keep GW's names,
  `OCTCON` to `DBLCON`. The BDOS functions take Digital Research's names (`F_OPEN`, `S_BDOSVER`). The file data
  block's offsets (`FD_`) are the SDK's; GW uses Microsoft's for several (`F_BREM`, with `NMLOFS=F_BREM` in DSKCOM,
  `FD_SIZ`, `FD_OPS`, `F_MODE`, `F_FCB`) without defining them in the published files, an open question below.

## Names that are not Microsoft's

SDK names, by module, with why no Microsoft name was found. Internal `_n` labels (MN3) are left out.

| Module | Names | Why |
| --- | --- | --- |
| Tables.asm | `USRCNV` | The two words at `$0103` that give a USR routine FRCINT's and MAKINT's addresses. |
| Storage.asm | `MAXSAV`, `RNDWRT`, `FILPT0`, `KBUFCOLON`, `MAXREC`, `FOUFIX`, `NULSTR` | Variables the GW files read do not have, or have under a name not found. `RNDWRT` is nonzero to write the random-record sector and zero to read it. |
| Storage.asm | `FILNAM_EXTENT`, `CONHI`, `ARYTA2_HI`, `TEMPA_HI`, `ARG_ROUND_BYTE` | Bytes inside a Microsoft variable, which GW uses as offsets (`CONLO+2`, `TEMPA+1`) where it uses them at all (it has no `FILNAM+12` or `ARYTA2+1`); a conversion may turn them back into offsets. |
| Equates.asm | `BIOSWB`, `FD_MODE` to `FD_FIELD` | CP/M's warm boot vector, which INIT reads to find the BIOS; the file data block's layout (MN9). |
| Interpreter.asm | `PUTGOS` | The `LD A` of GOSUB's token that GO TO with two or more spaces reaches. |
| Interpreter.asm | `KRNSTR`, `REPCAL` | Copying through a REM or a quoted string, and the address of the `CALL` that prints Ok. Neither GW-BASIC nor Level II names them. |
| Interpreter.asm | `DERDIO`, `DERIFN` | Disk I/O and bad file name. GW-BASIC's `DERMAK` builds `DERIOE` and `DERNMF` for those errors, not these spellings. |
| Evaluator.asm | `CLMCAL`, `INPORT`, `OUTPRT`, `WAITPT` | WIDTH's last-zone calculation, and the operands INP, OUT and WAIT patch into their own instructions. |
| Variables.asm | `NAMCMP` | MBASIC's name comparison; GW-BASIC compares with `REP CMPSB` inside `LOPTOP` and `LOPFD0`. |
| Math1.asm | `LOG2` | LOG's base-2 step. |
| Math2.asm | `MLDVOV`, `FACOVP`, `FACOVF`, `UNPOVP`, `UNPOVF`, `FDIV0S`, `DDIV0S` | MBASIC's soft overflow and division by zero, which Level II lacks and GW rewrote. |
| Math2.asm | `INFP`, `INFM` | The largest numbers, after GW's `$INFPD` and `$INFMD`. |
| Math2.asm | `DTENTH`, `DADDFB`, `DHALVE`, `ARGD16`, `PSHARG`, `POPARG`, `DADDAA`, `DADDA` | Double-precision helpers with no counterpart; `DADDAA` and `DADDA` follow L2's `DADD` family for MBASIC's one self-modifying add and subtract. |
| Math3.asm | `FOUFRF`, `FOUTDZ` | MBASIC's additions to FOUT: the free-format body `FOUFRV` calls, and the variant of `FOUTED` that writes `.000` before a small number. |
| Math3.asm | `RNDADI`, `RNDMLI`, `RNDMUL`, `RNDADD`, `RNDINI`, `RNDSED`, `RNDXM` | RND's state and tables; `RNDXM` could become `RNDX+1`. |
| Console.asm | `RUBED`, `LPCRLF`, `OUTCON`, `LPTOUT`, `CHARCG` | The CP/M console and printer layer, which the GW files read replace; `RUBED` is EDIT's rubout, which Level II lacks. `CHARCG`'s note does not say clearly whether it is Microsoft's. GIOCON and GIOLPT were not read. |
| Console.asm | `FRECHK` | Checks the memory left. GW has a `FRECHK` (BIMISC) for another job, freeing an event request. |
| Console.asm | `CSTSVC`, `CSTKVC`, `CONIVC`, `CONOVC`, `LISTVC` | The call operands INIT patches with the BIOS's CONST, CONIN, CONOUT and LIST addresses. |
| Misc.asm | `INIFIL` | Marks the files closed before NEW at start-up. |
| LineInput.asm | `INLINC`, `INLEDT`, `RUBOUT`, `ECHOBS`, `INLCAN`, `INLNEW`, `INLCHR`, `GOODCH`, `INLEND` | The CP/M line editor, which GW replaced with its screen editor. Its entries `QINLIN`, `INLIN`, `SINLIN` and `SCNSEM` are Microsoft's (SCNEDT, and L2 for `QINLIN` and `INLIN`), as is `FININL` (Console.asm), which it ends through. |
| Chain.asm | `CALLS_1` to `CALLS_4`, `GETPTR_1` | Points inside CALL and `GETPTR`. GW's CALL86 has CALL's own labels (`CALLS`, `CALLSL`, `CALLS1`, `CALLST`, `GETPAR`, `ENDPAR`), not matched yet. |
| Disk1.asm | `OUTSEC` | Writes a data block's sector buffer. |
| Disk2.asm | `SEQOUT`, `RNDREC`, `MOV128`, `INDSKB`, `REDPTR`, `REDREC`, `SETDMA`, `NAMDOT`, `NAMERR`, `STARQ`, `FILLQ`, `CPMRW`, `RECLEN`, `PHYGET`, `PHYPUT`, `BLKMOV`, `RNDOUT`, `RNDIN`, `RNDFOV`, `GETRLN`, `NXTFPS`, `FLDCHK`, `PROENC`, `FILOUT` | MBASIC's CP/M file layer, the `DCPM.MAC` GW's DSKCOM refers to. The GW files read have no counterparts; GIODSK and GIOCOM, which hold GW's own disk layer, were not read, and GIODSK's `GETFSZ` has `GETRLN`'s shape. `FILOUT` was taken for Microsoft's, but neither GW nor L2 has it. |
| Init.asm | `FILDB0`, `CMDDON`, `WASMF`, `FLDPTR`, `SECPTR`, `PUTFLG`, `BYTFRE` | Start-up. GWRAM's `PUTFLG` is another byte, graphics PUT's and GET's. GWDATA has four variables, `RECRD`, `LBUFF`, `PBUFF` and `PGTFLG`, in the order and sizes of `TEMPB`, `FLDPTR`, `SECPTR` and `PUTFLG` at `$5D6F`-`$5D75`; they are likely the same and were not used, an open question below. |

## Names from Level2.asm

Where the GW files read have no counterpart, these are L2's names (MN1); a few turned out to be GW's too, as noted. The math package's names are L2's throughout,
apart from those listed above and GW's where noted in the module headers.

| Module | Names |
| --- | --- |
| Storage.asm | `CHARC`, `FACHI` and `ARGHI`. `FAC_ROUND_BYTE`, `DFAC_MID` and `FAC_SIGN_TEMP` are descriptive spellings in Level2.asm; the sign is the unlabeled byte at `FAC`+1 |
| PrintInput.asm | `ISTTY`, `ISCTTY`, `TTYIST` (PRINT's other names, `PRINTC`, `NEWCHR`, `STRDON`, `TABER` and the rest, are GW's too, in GIO86) |
| Console.asm | EDIT's command handlers (GW has a screen editor instead) |
| Variables.asm | `LOPFDA` (GW's equivalent, `ISARY`, names the subscript code here) |
| Math1.asm | `FMLTT1` and `FMLTT2`, the multiply's patched operands (GWDATA has both too) |
| Math2.asm | `DADDFO`, `DADDS`, `DADDL`, `DADDOP`, the `DADD` family on MBASIC's merged add and subtract |
| Math3.asm | `FOUFRV`, FOUT's type dispatch |

## Microsoft names in doubt

Microsoft's names whose place in MBASIC is inferred, or which came from memory (Memory) rather than a source. A
conversion should confirm each before citing it.

| Name | Module | Doubt |
| --- | --- | --- |
| `MRGFLG`, `CHNFLG` | Storage.asm | GWDATA's names, matched by the order ERROR clears them (GW: `MRGFLG` then `CHNFLG`); the two may be swapped. |
| `RUNFLG` | Storage.asm | GWDATA's name for LOAD's run flag; GW DSKCOM's comments suggest the 8080 source called it `LSTFRE`, which may belong to `$079E` or `$079F` (`MAXSAV`). |
| `ISIT`, `LENMAT` | Variables.asm | GW's closest names; MBASIC compares a name's characters in another order. |
| `FDIVC`, `FDIVB`, `FDIVA`, `FDIVG` | Math1.asm | Memory: the divide's patched operands. L2's `FDIVC` is another thing, the RAM copy of the division routine. |
| `DIV0S`, `OVFLS` | Math2.asm | GW's `$DIV0S` and `$OVFLS`, for the same job, but MBASIC's code is not GW's. |
| `EXP100`, `EXP110`, `EXP115`, `EXP200` | Math3.asm | GW's labels inside EXP, matched by role to MBASIC's new EXP. |
| `RNDCNT` | Math3.asm | GWDATA's name in RND's state; the 8080 source may give it to another of the three counter bytes. |
| `FILINP`, `FILGET`, `FILSET`, `FILSCN`, `FILIDX`, `GDFILM`, `FILID2`, `GETPTR` | Chain.asm | GW's names (GIO86 defines each), but placed from memory before GIO86 was read; each needs checking against GIO86's routine. |
| `FILFRM` | Chain.asm | Memory: GW has it only in a DSKCOM title comment. |
| `NAMFIL`, `GETFPS` | Disk2.asm | GW's names (GIODSK), which MBASIC's routines match in shape, but not checked against GIODSK when named. |
| `INDSKC`, `PRGFIL`, `PROSAV`, `PROLOD`, `PRODIR`, `PROCHK`, `FILOU3`, `CPMEXT` | Disk2.asm | GW's names (GIO86, GIODSK, GWDATA), placed by what the code does; `FILOU3`, given to SAVE's byte writer, is the least certain. |
| `CLSFIL` | Disk1.asm | GW's name (GIO86), placed by what the code does. |
| `FILNA2` | Storage.asm | GWDATA's name, placed by what the code does. |

## Open questions

- The GW files not read (above): matching their routines to MBASIC's may give Microsoft's names for the SDK's in
  Console.asm, LineInput.asm, Chain.asm (CALL) and Disk2.asm, and confirm the names placed from memory.
- Init.asm's `FLDPTR`, `SECPTR` and `PUTFLG` against GWDATA's `LBUFF`, `PBUFF` and `PGTFLG` (and `TEMPB` against
  `RECRD`): taking GWDATA's names needs only a check of how GW uses them. (GWRAM's `PUTFLG` is graphics', not this.)
- `MRGFLG` and `CHNFLG`: which is which, from how CHAIN MERGE sets them.
- `RUNFLG` or `LSTFRE` for `$079E`.
- The file data block's offsets under Microsoft's names (`F_BREM`, `FD_SIZ`, `FD_OPS` and the rest).
- The conversion itself: current names, with the names here in `Also:` citing GW, L2 or Memory. All of it is
  converted (below).

## Open questions settled (2026-12-09)

Read from GW-BASIC's source (GWBAS; the check is in the bibliography). These revise the questions above; the questions
stay as they were put.

- **MRGFLG and CHNFLG are not swapped.** GWDATA defines `MRGFLG` ("NON-ZERO IF CHAIN W/ MERGE"), then `MDLFLG`,
  `CMEPTR`, `CMSPTR`, then `CHNFLG` ("NON-ZERO IF CHAIN"), the same order and comments as Storage.asm. Chain.asm sets
  `MRGFLG` for MERGE and `CHNFLG` for the chain, and the error path clears `MRGFLG` then `CHNFLG`.
- **`$079E` is `RUNFLG`.** GWDATA defines `RUNFLG`, and DSKCOM stores the run-or-not flag there. DSKCOM's comments
  still say `LSTFRE`, which the 8086 code does not define; that name is the leftover, not the variable.
- **`FOUFIX` is not `FLGSCN`.** Both sit after `OVCSTR` in the data image. GWMAIN and GWEVAL use `FLGSCN` to tell
  number scanning that the call came from INPUT. Math3.asm uses the byte as FOUT's second, fixed-notation pass. Same
  slot, different job, so the byte keeps the name the code gives it.
- **Init.asm's work bytes are GWDATA's.** `TEMPB` is GW's label on `RECRD` (the record number, and FIELD's running
  width). `FLDPTR` is `LBUFF`, `SECPTR` is `PBUFF`, and `PUTFLG` is `PGTFLG` ("Non zero=PUT"). Disk2.asm already uses
  both names for the same bytes. The conversion of those files cites `RECRD`, `LBUFF`, `PBUFF`, `PGTFLG` and `TEMPB`.
- **The file data block's Microsoft offsets are not these.** MSDOSU defines `F_MODE`, `F_FCB`, `F_BREM` (`NMLOFS`),
  `FD_SIZ`, `FD_OPS` and the rest for a different layout: bytes ahead of the mode, a 38-byte control block, and device
  fields between the bytes-left count and the buffer. The roles match (`F_BREM` the bytes left, `FD_SIZ` the record
  length, `FD_OPS` the position) and the values do not, so Equates.asm does not cite them. `MD_SQI` and `MD_SQO` are 1
  and 2 in both; `MD_RND` is 4 in GW-BASIC and 3 here.

## Open questions settled (2026-12-17)

The GW files the naming did not read (GIO86, GIODSK, GIOCOM, CALL86, SCNEDT, GIOCON and GIOLPT) were read against
MBASIC's routines. These revise the first open question and the table of names in doubt, which stay as they were put.
A **same** match is the same job at the same point of the same code; a **job** match is a GW routine rewritten for
MS-DOS or the screen editor that does the same job, which a conversion may cite with that caveat. The source is
unchanged: the conversion of each module cites these names in `Also:`. GW's `$` names, such as `$READS` and `$WRITS`,
keep their `$` here; a `$` name is not a legal `Also:` name, as MB1 finds for the tokens, so a conversion cites none
of them.

**The names in doubt.**

- **Confirmed.** `FILINP`, `FILGET`, `GDFILM`, `FILSET`, `FILSCN`, `FILIDX`, `FILID2` and `GETPTR` are GIO86's
  routines, in the same order and with the same mode check, though GW's `FILGET` also gives File not open
  where MBASIC's gives Bad file mode. `FILFRM` sits between `FILSCN` and `FILIDX`, where
  DSKCOM's title "FILSCN, FILFRM, AND FILIDX" puts it; GW's `FILSCN` calls `POFNUM` instead.
- **Confirmed.** `ISIT` and `LENMAT` (MATH1): `ISIT` checks a candidate entry further, and `LENMAT` compares the
  rest of the name once the lengths match; both sit after the search loop and go back into it. GW reaches `ISIT`
  after the first character matches and tests the type and the second character there; MBASIC tests all three
  first, so its `ISIT` checks only the length.
- **Confirmed.** `EXP100`, `EXP110`, `EXP115` and `EXP200` (MATH1): the same algorithm, limits (octal 210 and 150,
  `$88` and `$68`) and jumps to the same labels. The stack differs: GW jumps to `EXP100` with y still pushed, and
  MBASIC with y popped, which only a positive overflow (INT(y) of 127) reaches, and MBASIC's `EXP100` pops two words
  only for a negative FAC, which this path never has. The two fall through the other way: GW's `EXP100` drops y and
  falls into `EXP110`'s sign test, and MBASIC's `EXP110` pushes and falls into `EXP100`'s.
- **Confirmed.** `OVFLS` and `DIV0S` are GW's own labels, besides `$OVFLS` and `$DIV0S` (MATH1): both put in the
  infinity, trap the error, and print the message once under `$FLGOV`'s 0, 1 and 2, as MBASIC does under `FLGOVC`.
- **Confirmed.** `NAMFIL`, `GETFPS`, `INDSKC`, `PRGFIL`, `PROSAV`, `PROLOD`, `PRODIR`, `PROCHK`, `FILOU3` and
  `CLSFIL` are GIO86's and GIODSK's routines for the same jobs; GW's `NAMFIL` only takes the name's string, and its
  `FILFCB` parses it. `CPMEXT` is GWDATA's exit vector, which SYSTEM jumps through, as MBASIC's SYSTEM falls into
  its `JP` to the warm boot. `FILNA2` is GWDATA's 16 bytes "used by name code" before
  `FILNAM` (GW adds 17 more for FILES).
- **`FDIVC` is Level II's too.** L2 gives `FDIVC` to its RAM divide routine's first instruction, the `SUB` whose
  operand is the divisor's low byte. Here `FDIVC` is that operand, one byte on, and a conversion citing it should
  say so. `FDIVB`, `FDIVA` and `FDIVG` stay Memory: L2's patched operands come in the same order, with only
  descriptive names (`DIVIDE_SUB_MID` and the rest).
- **`RNDCNT` stays in doubt.** GWDATA puts `RNDCNT` on the middle of three counter bytes, which GW's RND does not
  use; here it is the first of the three.

**SDK names that GW names.**

| SDK name | Module | GW's name | Match |
| --- | --- | --- | --- |
| `SEQOUT` | Disk2.asm | `FILOU4` (GIODSK) | Same: DSKSOT's sequential leg; DSKCLS writes the Control-Z through it, as `CLSFIL` does here. |
| `INDSKB` | Disk2.asm | `DSKINP` (GIODSK) | Same. |
| `REDREC` | Disk2.asm | `$READS` (GIODSK) | Same. |
| `OUTSEC` | Disk1.asm | `$WRITS` (GIODSK) | Same, with the same error ladder. |
| `SETDMA` | Disk2.asm | `SETBUF` (GIODSK) | Same. |
| `CPMRW` | Disk2.asm | `ACCFIL` (GIODSK) | Same, down to mapping the random write's errors. |
| `PHYGET`, `PHYPUT` | Disk2.asm | `GETSUB`, `PUTSUB` (GIODSK) | Same. |
| `RNDIN` | Disk2.asm | `SINP50` (GIODSK) | Same. |
| `GETRLN` | Disk2.asm | `GETFSZ` (GIODSK) | Same; it shares `GETFP1` with `GETFPS`. |
| `FLDCHK` | Disk2.asm | `CMPFBC` (GIODSK) | Same, and WRITE #'s `WRTFIN` calls it in both. |
| `PROENC` | Disk2.asm | `PENCOD` (GIODSK) | Same, instruction for instruction (counters 11 and 13), keyed on GW's `$EXPCN` and `$LOGP` where MBASIC uses `ATNCON` and `SINCON`. |
| `RNDREC` | Disk2.asm | `NTREDS` (GIODSK, inside `PGSUB1`) | Job: GW has no CP/M 1.4 extent code. |
| `RECLEN` | Disk2.asm | `PORLEN` (GIO86) | Job: OPEN's old form, a record length after a comma; GW checks the comma, and `PRLENC` is its random-mode test. |
| `RNDFOV` | Disk2.asm | `ER_FOV` (GIODSK) | Job: `ER_` is GW's own stub naming. |
| `NAMERR` | Disk2.asm | `ER_NMF` (GIODSK) | Job: Bad file name's stub, `NAMFIL`'s in GW. |
| `CALLS_1` to `CALLS_4` | Chain.asm | `GETPAR`, `ENDPAR`, `CALLST`, `CALLRT` (CALL86) | Same points of CALL. |
| `INIFIL` | Misc.asm | `NODSKS` (BIMISC) | Same: INITSA calls it first and it falls into NEW. GW's body is only `XOR AL,AL`. |
| `INLEDT` | LineInput.asm | `INLHLP` (SCNEDT) | Job: Control-A edits the line. |
| `INLEND` | LineInput.asm | `INLRET` (SCNEDT) | Job: Return ends the line, and after SCNSEM's semicolon returns `BUF`-1 unechoed. |
| `INLINC` | LineInput.asm | `INLLOP` (SCNEDT) | Job, weak: the loop's head, where each key comes. |
| `LPTOUT` | Console.asm | `LPROUT` (GIOLPT) | Job: one byte to the printer, after the column is counted. |

Points inside routines (MN3) that GW names, all GIODSK's unless noted: `INDSKB_2` and `_3` are `FILLSQ` and `FILLS1`;
`REDREC_2` is `READ1`; `OUTSEC_2` is `WRITE1`; `CPMRW_1` is `ACCFL1`; `CLSFIL_2` is `NOFORC`; `GETFPS_1` is `GETFP1`;
`FLDCHK_1` is `CMPFPS`; `PROENC_1` and `_2` are `ENCDBL` and `CNTZER`; `PROLOD_1` and `_2` are `DECDBL` and `CNTZR2`;
`PHYGET_2` is `PGRET`; `BINSAV_1` is GIO86's `BINPSV`. GET and PUT's record loop, `ST_GET_8` to `_13`, is DSKRND's
`RAND4`, `NXTOPD`, `DATMOF`, `NOFVRD`, `NXFVBF` and `FIVDRD`; GW parses the statement apart, in GIO86's `DPUTG`.

**No counterpart.** GW has none for `MOV128`, `REDPTR`, `NAMDOT`, `STARQ`, `FILLQ`, `BLKMOV`, `RNDOUT`,
`NXTFPS`, `FILOUT`, `GETPTR_1`, `RNDWRT`, `RUBED`, `LPCRLF`, `OUTCON`, `CHARCG`, `FRECHK`, the five BIOS operands
(`CSTSVC` to `LISTVC`), and the line editor's `RUBOUT`, `ECHOBS`, `INLCAN`, `INLNEW`, `INLCHR` and `GOODCH`: GW
calls MS-DOS for the file names and devices, copies with `REP MOVSW`, and replaced the CP/M line editor with its
screen editor; only GWDATA's `RUBSW`, the "rubout switch" nothing in GW uses, is left of it. These keep the SDK's names.

## Equates converted (2026-12-09)

`Equates.asm` is in the maintained style, and every use in the modules names the new constant. The bytes are unchanged
(`KayproTests.MbasicSourceMatchesMbasicCom`). The modules' own labels are not converted yet.

- MB1. Tokens are `TOKEN_<KEYWORD>` and function numbers are `FUNCTION_<KEYWORD>`, as the 6502 BASIC conversion names
  tokens (Basic.md, X4). GW-BASIC's token symbols are `$END` and the like, not legal `Also:` names, and the values
  diverge after `ON`, so no token is cited. The old `TK_` and `TF_` spellings were this source's, in Level II's
  pattern, and are not historical names of these values.
- MB2. Error codes are `ERROR_<words of the message>`, citing GW-BASIC's `ERRNF`, `ERRSN` and the rest where the
  counted value matches. GW-BASIC calls the direct-statement error `ERRFDR` and the string-space error `ERRSO`; those
  spellings are the ones cited.
- MB3. The file data block is the `FileData` struct. Offsets inside the file control block are members of an anonymous
  struct overlaid on it. GW-BASIC's offsets are not cited (above).
- MB4. A constant cites GWBAS only where that source's value is the same: the error codes, the stored-constant markers
  (`OCTCON` through `DBLCON`), `DATPSC`, `MD_SQI` and `MD_SQO`. Page zero cites `CPMWRM` (offset 0), `CPMENT`
  (offset 5), `TBUFF` and `DIRTMP` (`CPMWRM+128`, the default buffer). `CPMMEM` is offset 2 there, not 6, so it is
  not cited. The BDOS functions cite GW-BASIC's `C_REST`, `C_SDRV`, `C_OPEN`, `C_CLOS`, `C_SEAR`, `C_DELE`,
  `C_READ`, `C_MAKE`, `C_RENA`, `C_GDRV`, `C_BUFF`, `C_RNDR` and `C_RNDW`, whose values match. GW-BASIC does not
  define functions 12, 18, 21, 35 or 36, and no checked document gives the old `F_` spellings, so those five have
  no `Also:`. Revised 2026-12-09 after review: the first wording said no checked document named the page-zero and
  BDOS values.

## Tables and variables converted (2026-12-09)

`Tables.asm` and `Storage.asm` are in the maintained style. The bytes are unchanged
(`KayproTests.MbasicSourceMatchesMbasicCom`). The other modules still use Microsoft's names, which resolve through
`Also:`. A name this source made up, with no document behind it, has no `Also:`, and its uses were renamed.

- MB5. The dispatch tables take the 6502 conversion's names where the job is the same: `StatementTable`,
  `FunctionTable`, `ReservedWords`, `ErrorMessages`. `OperatorPrecedence` is only the precedence bytes, so it is not
  the 6502 `OperatorTable`. Each letter's list is `WordsA` through `WordsZ`. `IntegerConversions` is the SDK's name
  for the two words at `$0103` (`USRCNV`); no document names them.
- MB6. A GW-BASIC name is cited where that source defines it for the same table or variable. `FILNM` and `FILEXT`
  are GW-BASIC's equates for the name and the extension inside `FILNAM`. `LINLEN` is GW-BASIC's line width.
  `LPTLST`, which this source had left unlabeled, is named: nothing here reads it, and GW-BASIC keeps that byte
  for an Okidata printer only. `DFACLO`, `FAC` and `ARGLO` start at the same addresses, and GW-BASIC reserves
  more than the label they are attached to: four low bytes, the exponent plus the sign, and seven argument
  bytes. `OPRTYP` is the same byte as `DORES`, `USFLG` the same byte as `FLGINP`, and `FILDEV` is `FILNAM`.
  `FILPTR` and `MAXFIL` are not in the GW-BASIC source or in Level II, so they cite UNKN.
- MB7. Level II's names that GW-BASIC does not define are cited from Level2.asm (L2BAS): `CHARC`, `FACHI` and
  `ARGHI`. `FAC_ROUND_BYTE`, `DFAC_MID` and `FAC_SIGN_TEMP` are descriptive spellings in that file, and
  `FAC_SIGN_TEMP` is the byte after the sign, so they are not cited. A name both sources define cites GW-BASIC.
- MB8. Bytes that were only the high half of a GW-BASIC word, or the file control block's extent, are offsets:
  `CONLO+2`, `ARYTA2+1`, `TEMPA+1` and `FILNAM+12`. `FOUFIX` stays a byte of its own (`FixedNotation`): it is not
  GW-BASIC's `FLGSCN`. The variables this source named (`MAXSAV`, `RNDWRT`, `FILPT0`, `KBUFCOLON`, `MAXREC`,
  `NULSTR`, `ARG_ROUND_BYTE`) have no `Also:`.

## Interpreter and statements converted (2026-12-10)

`Interpreter.asm` and `Statements.asm` are in the maintained style. The bytes are unchanged
(`KayproTests.MbasicSourceMatchesMbasicCom`). The modules that are not converted still call Microsoft's names, which
resolve through `Also:`. A name with no document behind it has no `Also:`, and a call from another module was renamed.

- MB9. A 6502 name is reused where the job is the same: `FindForFrame`, `NextStatement`, `ExecuteStatement`,
  `DispatchStatement`, `Tokenize`, `ReadyForCommand`, `CommandLoop`, `FindLine`, `ReadLineNumber`, `ReportError`,
  `ReportMessage`, `SyntaxError`, `GetNextCharacter` and `OverflowError`. The illegal-function-call entry is
  `IllegalFunctionCall`. The 6502 name for that job is `IllegalQuantityError`, which is Apple's message, so it is
  not used here.
- MB10. A routine is cited from GW-BASIC where GWMAIN.ASM defines that label, and a disk-error entry where
  `DERMAK` in BINTRP.H builds it (`DER` plus the suffix). `DERDIO` and `DERIFN` are not those labels. Level II's
  `ST_FOR` through `ST_IF`, and `NOTTRC`, are cited from Level2.asm where GW-BASIC does not define that spelling.
  A name both sources define cites GW-BASIC.
- MB11. `PUTGOS`, `KRNSTR`, `REPCAL`, `DERDIO` and `DERIFN` have no `Also:`. `AUTGOD_1` and `NEWSTT_1` are the
  SDK's numbered labels inside a routine (MN3), so they have none either. `REPCAL` is
  `ReadyForCommand::PrintOkCall` and `NEWSTT_1` is `NextStatement::StatusCall`: Init.asm patches those addresses.
  `KBFLEN` is `CrunchBufferLength` and cites GW-BASIC.

## PRINT, LINE INPUT, INPUT and READ converted (2026-12-10)

`PrintInput.asm` is in the maintained style. The bytes are unchanged
(`KayproTests.MbasicSourceMatchesMbasicCom`). The modules that are not converted still call Microsoft's names, which
resolve through `Also:`. `ST_LINE` has no document behind that spelling, so `Tables.asm`'s statement entry calls
`LineInputStatement`.

- MB12. `PrintNextItem` is the 6502 name for continuing PRINT at the current character (`NEWCHR`): both re-read
  the byte the pointer already names. The statement
  entries are `LprintStatement`, `PrintStatement`, `LineInputStatement`, `InputStatement` and `ReadStatement`, the
  same form as `ForStatement`. `PrintStringItem` is not used for `STRDON`: the 6502 routine only prints the string,
  and this one starts a new line first when the item would not fit. The 6502 local for `PRINTC` is `Item`; this
  source calls it `PrintItem`. `AssignInputList` is not used for `INPCON`: the 6502 routine points at the input
  buffer and sets the input mode, and this entry receives the data pointer and the variable list and only clears
  the mode (`AssignInput`).
- MB13. A routine is cited from GW-BASIC where GIO86.ASM or GWMAIN.ASM defines that label. Level II's
  `ST_LPRINT`, `ST_PRINT`, `ISTTY`, `ISCTTY`, `TTYIST`, `ST_INPUT` and `ST_READ` are cited from Level2.asm where
  GW-BASIC does not define that spelling. A name both sources define cites GW-BASIC.
- MB14. `ST_LINE` is not cited: GW-BASIC names that routine `LINE`. `TABER_1` through `TABER_4` are numbered
  labels inside `TABER` (MN3), so they have no `Also:`.

## The evaluator converted (2026-12-22)

`Evaluator.asm` is in the maintained style. The bytes are unchanged
(`KayproTests.MbasicSourceMatchesMbasicCom`). The modules that are not converted still use Microsoft's names in their
own labels, and call this module's routines by the new ones.

- MB15. The 6502 names are used where the job is the same: `EvaluateExpression` with its `NextOperand` (LPOPER),
  `EvaluateOperand`, `EvaluateTokenOperand`, `EvaluateParenthesized`, `ApplyMinus`, `CallFunction`,
  `RejectDirectMode`, `ReadFunctionName`, `ApplyRelation`, `SkipAndEvaluateByte`, `EvaluateByte` and `ConvertToByte`.
  6502 BASIC's `DOCMP` is a label inside `ApplyRelation`, whose earlier part compares the operands; here the compare
  is APPLOP's and STRCMP's, and `ApplyRelation` is only `DOCMP`. `FNDOER` is `CallUserFunction` and the USR routine's
  call is `CallUserRoutine`: the two are easily confused, and the 6502 BASIC's `Fn` sits in a scope of functions that
  MBASIC does not have.
- MB16. `GETINT`, `GETIN2` and `INTFR2`, and `GTBYTC`, `GETBYT` and `CONINT`, were each one routine with two entries.
  They are three routines each that fall into the next, as in the 6502 BASIC, because the other modules call all of
  them but `INTFR2`, which `CONINT` alone calls.
- MB17. A function or statement handler cites GW-BASIC's name for it (`FNINP`, `FNOUT`, `FNWAIT`, `DEF`, `POS`, `LPOS`,
  and GIO86's `WIDTHS`, which sets more devices' widths than this one), and Level II's spelling where Level2.asm
  defines it (`FN_INP`, `ST_OUT`, `FN_POS`). `ST_DEF`, `ST_WAIT`, `ST_WIDTH` and `FN_LPOS` are in no document, so they
  have no `Also:`. GW-BASIC's `ISMID$` is not a legal `Also:` name, and `ISMID` cites Level II. `CLMCAL`, `INPORT`,
  `OUTPRT` and `WAITPT` were this source's names, so they are dropped: `FindLastZone`, and a `Port` in each routine
  whose instruction is patched.
- MB18. Comments that were false for the code were corrected. FRMEVL's and FRMCHK's text pointers were the wrong way
  round: `EvaluateExpression` takes HL at the expression, and its `AfterCharacter` at the character before it. NOT binds
  just below the relations, not above them, and a parameter block of exactly 100 bytes is already an error.
- MB19. The comments of every converted module, and of `Mbasic.asm`, now name definitions by their current names. They
  had kept Microsoft's (`NEWSTT`, `KBUF`), which a reader of the converted code no longer meets, and the tables still
  listed the statements' handlers by the old names. `ConvertedSourcesUseCurrentNames` now checks the code of MBASIC's
  converted modules. A quoted title of a part of GW-BASIC's source, and the names the debugger looks up, stay as they
  are.

## LIST, variables, small statements, console, line input and strings converted (2026-12-22)

`List.asm`, `Variables.asm`, `Misc.asm`, `Console.asm`, `LineInput.asm` and `Strings.asm` are in the maintained style.
The bytes are unchanged (`KayproTests.MbasicSourceMatchesMbasicCom`).

- MB20. The names settled on 2026-12-17 are cited: `InitializeFiles` is `NODSKS`, `SendToPrinter` is
  `LPROUT`, and the line editor's `ReadNextCharacter`, `EndTypedLine` and `EditPrevious` are `INLLOP`, `INLRET` and
  `INLHLP`. The names with no counterpart (`FRECHK`, `CHARCG`, `GOODCH` and the like) have no `Also:`; GW-BASIC's own
  `FRECHK` is a routine of its event traps. `STRNG` in GWMAIN is a part of the tokenizer, not `STRING$`, so
  `StringFunction` does not cite it.
- MB21. `NEW` and `SCRTCH` are two routines, `NewStatement` falling into `EraseProgram`, because CHAIN, RUN and LOAD
  call the second. `CheckArrayName`, part of the array search, has its own routine and comment, because
  `SubscriptOutOfRangeError` lies between it and the search.
- MB22. A local label that has the name of a global hides it inside its routine, and the assembler does not say so:
  `NextTemporary` as a label in the string package made a load of the variable `NextTemporary` load the label. Only
  the byte comparison showed it. Names were chosen so that no local label has a global's name.
- MB23. Comments that were false for the code were corrected. ERASE finds the array's dimension count in BC and its
  size in DE, not the name's end and the length. SWAP's Illegal function call is for a second variable that does not
  exist yet, since making it moves the arrays. CLEAR wants a stack of more than 78 bytes. The code NEW's comment said
  falls into it is `InitializeFiles`. The printer's Return sets the column to 0, the control characters
  below it leave it, backspace moves it back and tab prints spaces. A `PRINT USING` format that is empty is not caught:
  the Illegal function call is for a pass over the format that printed no value.

## The math package converted (2026-12-22)

`Math1.asm`, `Math2.asm` and `Math3.asm` are in the maintained style. The bytes are unchanged
(`KayproTests.MbasicSourceMatchesMbasicCom`).

- MB24. As in MB7 and MB10, a name GW-BASIC defines as it stands is cited from GW-BASIC, and one it has only with a `$`
  in front from Level II, where Level II has it. `FDIVC` is cited on the divide's patched operand, one byte into the
  instruction Level II labels. `FDIVB`, `FDIVA` and `FDIVG`, which neither source defines, have no `Also:`. `LOGP`,
  `LOGQ` and `IN2PI` are GW-BASIC's `$LOGP`, `$LOGQ` and `$IN2PI`, with the same values but for the low bytes of
  `IN2PI`, which are zero here. This is an exception to leaving `$` names out: MBASIC's labels had already dropped the
  `$`.
- MB25. `POSEXP` cites Level II's, not GW-BASIC's, which is a different routine. Level II's `RND1` and `RND2` are its
  seed multiply's loop, which MBASIC's RND does not have, so they are not cited. `FOUFRV` is on `FormatFree`, the free
  format of a single or double; `FormatShortest`, which chooses between fixed and exponential notation, is MBASIC's own.
- MB26. `FACOVF` and `UNPOVF` are routines of their own, `ReportOverflow` and `ReportUnpackedOverflow`. `RNDCNT` keeps
  its place, still in doubt: GW-BASIC's source has it in RND's state, but the 8080 source may give it to another of the
  three counter bytes.
- MB27. A new global can take a name that a local label in another module already has: `CompareSingle` was a label in
  NEXT, whose call of the routine then went to the label. The label is now `StoreAndCompare` (compare MB22).
- MB28. The math package has bugs of Microsoft's, kept and noted at the code; each was run on the Kaypro. When x times
  log2(e) is from 127 up to 128 (x from about 88.03 to 88.72), EXP overflows with y's two words already off the stack,
  and drops two of the caller's instead (the 2026-12-17 entry above missed that the overflow drops them too).
  `PRINT EXP(88.5)` prints Overflow and 1.70141E+38, then stops with a Syntax error; `PRINT EXP(89)` does not.
  GW-BASIC's EXP makes the same test before its pops. A double divide whose combined exponent comes to $FF wraps without
  an overflow: `PRINT 1D38/.25#` gives 3.454467422037778D-39. A positive double that overflows in rounding becomes the
  largest negative number: `PRINT 1.7014118346046923D38+2D21` gives -1.701411834604693D+38.

## CHAIN, the disk and the startup converted (2026-12-22)

`Chain.asm`, `Disk1.asm`, `Disk2.asm` and `Init.asm` are in the maintained style, the last of the modules. The bytes are
unchanged (`KayproTests.MbasicSourceMatchesMbasicCom`).

- MB29. The names settled on 2026-12-17 are cited, inner points included. A statement's or function's handler cites
  GW-BASIC's label for it (`WHILE`, `CHAIN`, `OPEN`, `GET`), which here is a plain name. The `MKI$` functions cite
  nothing, since GW-BASIC's labels have the `$`. `CALL` is GW-BASIC's `CALLS`. `REDREC` and `OUTSEC` have only the `$`
  names `$READS` and `$WRITS`, so `ReadFileRecord` and `WriteFileBuffer` cite nothing.
- MB30. `INPDOR`, the middle of LINE INPUT # in Microsoft's source, is a routine of its own, `ReadFileItem`, into which
  `LineInputFromFile` falls and to which `InputFileItem` jumps. The code after `NAMDOT` that pads the rest of a file
  name is also a routine, `PadFileName`, and goes back into `ParseFileName`.
- MB31. `FieldTotalOrRecord` holds FIELD's running total in one use and the CP/M record of a GET or PUT in the other,
  and cites both of GW-BASIC's names, `TEMPB` and `RECRD`.
- MB32. Comments that were false for the code were corrected. EOF of a random file is not always 0: it is -1 while the
  file's buffer is empty, which `PRINT EOF(1)` showed on the Kaypro after OPEN and after PUT. A random write's results
  other than 3 and 5 all become 2, a full disk, rather than going up by 1. CHAIN's DELETE checks that the range's last
  line exists, not its first. CALL has room for 32 parameters but does not refuse more.
- MB33. Two more bugs of Microsoft's are kept and noted at the code; each was run on the Kaypro. LSET and RSET into a
  variable that still points at a literal in the program, from a temporary such as `X$+""`, lose the program when the
  free space is less than the variable's length: `KeepSourceString` calls `MakeTemporary`, which is only ever jumped to
  elsewhere, and the return goes to a pair of string lengths. The program `10 A$="..."` with 50 characters, 39 bytes
  free and `LSET A$=X$+""` ends in CP/M's `Bdos Err On C: Select`; `LSET A$=X$` does not. WRITE # to a random file whose
  record has only the 2 bytes for the line end left goes on to fill 65,536 spaces: with a record length of 10,
  `WRITE #1,"ABCDEF"` gives FIELD overflow. GW-BASIC's source has both.
