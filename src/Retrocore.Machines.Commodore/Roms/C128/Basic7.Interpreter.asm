; COMMODORE 128 BASIC 7.0: THE INTERPRETER ($4000-$50E1)

; The entries, start-up, the token tables and CRUNCH, the statement and function dispatch tables, the error messages
; and errors, the main loop, the statement loop, the run-time stack, and the line search and line number reader.

;; The cold start entry: the kernal's start-up reaches BASIC here, through the system vector.
JHARD_RESET:
    JMP HARD_RESET

;; The warm start entry, which HARD_RESET puts in the kernal's restart vector for RUN/STOP-RESTORE.
JSOFT_RESET:
    JMP SOFT_RESET

;; The entry the kernal's interrupt handler calls for BASIC's part of the IRQ.
JBASIC_IRQ:
    JMP BASIC_IRQ

;; Warm start, reached through the JMP at $4003 (the address HARD_RESET leaves in the Kernal restart vector, so it
;; runs after RUN/STOP-RESTORE). It restores default I/O channels, reloads the MMU preconfiguration registers, halts
;; moving sprites, silences and resets the sound variables and resets the processor stack and the string temporaries
;; (STKINI), then enables interrupts and goes to READY. Program, variables and the BASIC vectors are left alone.
SOFT_RESET:
    JSR _CLRCH
    JSR INIT_MMU
    JSR STOP_SPRITES
    JSR INIT_VOICES
    JSR STKINI
    LDA #0
    STA CHANNL

;; Common tail of both resets: CLI, then READY.
GO_READY:
    CLI
    JMP READY
    .byte $00,$FF,$FF

;; Cold start, reached through the JMP at $4000. It programs the MMU preconfiguration registers, installs the page-3
;; vectors and all working storage (INIT_VECTORS, INIT_STORAGE), prints the sign-on banner, sets bit 0 of the Kernal's
;; _INIT_STATUS so the Kernal IRQ calls BASIC's IRQ code, points the low byte of the restart vector at $4003, sets S
;; to $FB and calls the Kernal PHOENIX routine (function ROMs, disk boot) before going to READY.
HARD_RESET:
    JSR INIT_MMU
    JSR INIT_VECTORS
    JSR INIT_STORAGE
    JSR SIGNON_MESSAGE
    LDA _INIT_STATUS
    ORA #1
    STA _INIT_STATUS
    LDX #<$4003
    STX _RESTART_VECTOR
    LDX #STKEND-256
    TXS
    JSR _PHENIX
    JMP GO_READY

;; Cold-start setup of BASIC's RAM: plants JMP opcodes in JMPER and USRPOK (USR defaults to ILLEGAL QUANTITY), sets
;; ADRAY1/ADRAY2, copies CHRGET and the bank-switching fetch routines to $0380, clears trace, AUTO, SCALE, collision
;; traps and assorted flags, sets BANK 15, the default bitmap colors, the text start (TXTTAB = $1C01), the variable
;; start ($0400 in bank 1), both memory tops ($FF00), the sprite pointers and the sprite and sound tables, then ends
;; in SCRTCH (NEW).
INIT_STORAGE:
    LDA #76
    STA JMPER
    STA USRPOK
    LDA #<FCERR
    LDY #>FCERR
    STA USRPOK+1
    STY USRPOK+2
    LDA #<FLPINT
    LDY #>FLPINT
    STA ADRAY1
    STY ADRAY1+1
    LDA #<GIVAYF
    LDY #>GIVAYF
    STA ADRAY2
    STY ADRAY2+1
    LDX #ENDMOV-CHRGET_PATTERN
INIT_STORAGE_COPY_CHRGET:
    LDA CHRGET_PATTERN-1,X
    STA CHRGET-1,X
    DEX
    BNE INIT_STORAGE_COPY_CHRGET
    STX BITS
    STX CHANNL
    STX LASTPT+1
    STX TRCFLG
    STX BASBGN
    STX MVDFLG
    STX AUTINC
    STX AUTINC+1
    STX WIDTH
    STX SCALEM
    STX FILFLG
    STX RNDX
    STX DOSFA
    STX INT_TRIP_FLAG
    STX INT_TRIP_FLAG+1
    STX INT_TRIP_FLAG+2
    STX INTVAL
    LDY #88

;; Loop meant to zero SPRITE_DATA+0..88, but A still holds the last byte copied by the CHRGET loop (the INC opcode
;; $E6), so it fills with $E6. Harmless: INIT_STORAGE_CLEAR_SPRITES zeroes SPRITE_DATA+0..$6C afterwards.
INIT_STORAGE_FILL_SPRITES:
    STA SPRITE_DATA,Y
    DEY
    BPL INIT_STORAGE_FILL_SPRITES
    INX
    STX BUF-3
    STX BUF-4
    LDX #15
    STX CURRENT_BANK
    LDX #13
    STX FOREGROUND
    LDX #1
    STX MULTICOLOR_1
    LDX #2
    STX MULTICOLOR_2
    JSR SET_PACKED_COLOR
    LDX #TEMPST
    STX TEMPPT
    LDX #<BASWRK
    LDY #>BASWRK
    STX TXTTAB
    STY TXTTAB+1
    LDA #<COMMON_TOP
    LDY #>COMMON_TOP
    STA VARTAB
    STY VARTAB+1
    LDA #<BANK_0_TOP
    LDY #>BANK_0_TOP
    STA MAX_MEM_0
    STY MAX_MEM_0+1
    LDA #<BANK_1_TOP
    LDY #>BANK_1_TOP
    STA MAX_MEM_1
    STY MAX_MEM_1+1
    LDX #SPRITE_BASE/64+7
    LDY #7
INIT_STORAGE_SPRITE_PTRS:
    TXA
    STA SCREEN_START+$3F8,Y
    DEX
    DEY
    BPL INIT_STORAGE_SPRITE_PTRS
    LDA #0
    LDX #INIT_AS_0
INIT_STORAGE_CLEAR_SPRITES:
    STA SPRITE_DATA,X
    DEX
    BPL INIT_STORAGE_CLEAR_SPRITES
    JSR INIT_VOICES
    LDA #$D0
    STA UPPER_GRAPHIC
    LDA #$D8
    STA UPPER_LOWER
    JMP SCRTCH

;; Resets the sound state: default note length (NTIME), octave 4, tempo 16, gate bits of the three SID voice control
;; registers cleared, two FILTERS bytes and the SID volume register set to $0F, the ten envelope presets and the pulse
;; width high bytes copied from ROM, all voices marked free, and envelope 0 assigned to voices 2, 1 and 0. Ends with
;; VOICE = 0. Only those SID registers are written, not all of them as M128 says.
INIT_VOICES:
    LDA #<(BEATS/4)
    LDY #>(BEATS/4)
    STA NTIME
    STY NTIME+1
    LDA #4
    STA OCTAVE
    LDA #16
    STA TEMPO_RATE
    LDA #0
    STA SID+4
    STA SID+11
    STA SID+18
    STA IRQ_WRAP_FLAG
    LDA #$0F
    STA FILTERS+3
    STA FILTERS+4
    STA SID+24
    LDY #29
INIT_VOICES_COPY_ENVELOPES:
    LDA ATKMUS,Y
    STA ATKTAB,Y
    DEY
    BPL INIT_VOICES_COPY_ENVELOPES
    LDX #9
INIT_VOICES_COPY_PULSE:
    LDA PWHMUS,X
    STA PULSHI,X
    DEX
    BPL INIT_VOICES_COPY_PULSE
    STX SOUND_TIME_HI
    STX SOUND_TIME_HI+1
    STX SOUND_TIME_HI+2
    STX VOICES+1
    STX VOICES+3
    STX VOICES+5
    LDY #2
    STY VOICE
INIT_VOICES_SET_ENVELOPE:
    LDX #0
    JSR SET_ENVELOPE_1
    DEC VOICE
    BPL INIT_VOICES_SET_ENVELOPE
    INC VOICE
    RTS

;; Maps I/O in and loads the four MMU preconfiguration registers ($D501-$D504) from INIT_MMU_PRECONFIG_TABLE, so that
;; the SW_RAM0, SW_RAM1, SW_ROM_RAM0 and SW_ROM_RAM1 load registers select the four configurations BASIC switches
;; between.
INIT_MMU:
    JSR PUT_IO_IN_MAP
    LDX #3
INIT_MMU_COPY:
    LDA INIT_MMU_PRECONFIG_TABLE,X
    STA MMU_PRECONFIG_A,X
    DEX
    BPL INIT_MMU_COPY
    RTS

;; Four MMU configuration values: all RAM bank 0, all RAM bank 1, ROMs over RAM bank 0, ROMs over RAM bank 1 (no I/O
;; in the last two).
INIT_MMU_PRECONFIG_TABLE:
    .byte %00111111
    .byte %01111111
    .byte %00000001
    .byte %01000001

;; Stops all MOVSPR motion by zeroing the speed byte of each of the eight sprites' entries in SPRITE_DATA (offsets
;; from SPROFF).
STOP_SPRITES:
    LDA #0
    LDY #7
STOP_SPRITES_NEXT:
    LDX SPROFF,Y
    STA SPRITE_DATA,X
    DEY
    BPL STOP_SPRITES_NEXT
    RTS

;; Prints SIGNON_MSG. Each '@' in the text becomes 20 spaces on the 80-column screen (to centre the lines) and is
;; dropped on the 40-column screen.
SIGNON_MESSAGE:
    LDY #0
SIGNON_MESSAGE_NEXT_CHAR:
    LDA SIGNON_MSG,Y
    CMP #'@'
    BNE SIGNON_MESSAGE_PRINT
    BIT _MODE
    BPL SIGNON_MESSAGE_ADVANCE
    LDX #19
SIGNON_MESSAGE_INDENT:
    LDA #' '
    JSR K_BSOUT
    DEX
    BNE SIGNON_MESSAGE_INDENT
SIGNON_MESSAGE_PRINT:
    JSR K_BSOUT
SIGNON_MESSAGE_ADVANCE:
    INY
    CPY #SIGNON_END-SIGNON_MSG
    BNE SIGNON_MESSAGE_NEXT_CHAR
    RTS

;; Power-on banner text: clear screen, "COMMODORE BASIC V7.0 122365 BYTES FREE" (a fixed figure, not computed) and the
;; copyright lines, ending in a 0 byte. The -02 ROM reads (C)1985; -04 changed it to (C)1986 so updated machines can
;; be recognized on sight (release note 9).
SIGNON_MSG:
    .byte 147,CR,"@ COMMODORE BASIC V7.0 122365 BYTES FREE",CR
.if REVISION = 2
    .byte "@   (C)1985 COMMODORE ELECTRONICS, LTD.",CR
.else
    .byte "@   (C)1986 COMMODORE ELECTRONICS, LTD.",CR
.endif
    .byte "@         (C)1977 MICROSOFT CORP.",CR
    .byte "@           ALL RIGHTS RESERVED",CR
    .byte 0

;; End marker of SIGNON_MSG, used for its length.
SIGNON_END:

;; Copies INIT_VECTORS_TABLE into the page-3 vectors IERROR through IESCEX ($0300-$0311) and points ESC_FN_VEC ($02FC)
;; at N_ESC_FN_VEC.
INIT_VECTORS:
    LDX #INIT_VECTORS_TABLE_END-INIT_VECTORS_TABLE-1
INIT_VECTORS_COPY:
    LDA INIT_VECTORS_TABLE,X
    STA IERROR,X
    DEX
    BPL INIT_VECTORS_COPY
    LDA #<N_ESC_FN_VEC
    STA ESC_FN_VEC
    LDA #>N_ESC_FN_VEC
    STA ESC_FN_VEC+1
    RTS

;; Default values of the nine page-3 BASIC vectors, in the order IERROR, IMAIN, ICRNCH, IQPLOP, IGONE, IEVAL, IESCLK,
;; IESCPR, IESCEX.
INIT_VECTORS_TABLE:
    .word NERROR, NMAIN, NCRNCH, NQPLOP, NGONE, NEVAL
    .word NESCLK, NESCPR, NESCEX
INIT_VECTORS_TABLE_END:

;; ROM image of the routines INIT_STORAGE copies to $0380-$03D4: CHRGET ($0380), CHRGOT ($0386), QNUM ($0390),
;; INDSUB_RAM0 ($039F), INDSUB_RAM1 ($03AB), INDIN1_RAM1 ($03B7), INDIN2 ($03C0), INDTXT ($03C9) and three zero bytes
;; at ZERO ($03D2). Each fetch switches the MMU to an all-RAM bank, reads the byte and switches back to ROM over RAM;
;; CHRGET reads program text from bank 0, skips spaces, returns carry clear for a digit and zero set for ':' or end of
;; line, and always leaves Y = 0. The INDSUB copies write their A argument (a zero-page pointer address) into their
;; own LDA (zp),Y operand.
CHRGET_PATTERN:
    INC TXTPTR
    BNE CHRGET_PATTERN_CHRGOT
    INC TXTPTR+1

;; Start of the CHRGOT copy: re-read the current text byte without advancing.
CHRGET_PATTERN_CHRGOT:
    STA SW_RAM0
    LDY #0
    LDA (TXTPTR),Y
    STA SW_ROM_RAM0
    CMP #':'
    BCS CHRGET_PATTERN_DONE
    CMP #' '
    BEQ CHRGET_PATTERN
    SEC
    SBC #'0'
    SEC
    SBC #$D0
CHRGET_PATTERN_DONE:
    RTS
    STA INDSUB_RAM0+CHRGET_PATTERN_RAM0_LOAD-*+1
    STA SW_RAM0

;; The self-modified LDA (zp),Y of the INDSUB_RAM0 copy.
CHRGET_PATTERN_RAM0_LOAD:
    LDA ($00),Y
    STA SW_ROM_RAM0
    RTS
    STA INDSUB_RAM1+CHRGET_PATTERN_RAM1_LOAD-*+1
    STA SW_RAM1

;; The self-modified LDA (zp),Y of the INDSUB_RAM1 copy.
CHRGET_PATTERN_RAM1_LOAD:
    LDA ($00),Y
    STA SW_ROM_RAM1
    RTS
    STA SW_RAM1
    LDA (INDEX1),Y
    STA SW_ROM_RAM1
    RTS
    STA SW_RAM0
    LDA (INDEX2),Y
    STA SW_ROM_RAM0
    RTS
    STA SW_RAM0
    LDA (TXTPTR),Y
    STA SW_ROM_RAM0
    RTS
    .byte 0,0,0

;; End of CHRGET_PATTERN, used for the copy length.
ENDMOV:

;; Reads the byte at (DEFPNT)+Y from RAM bank 1 through INDSUB_RAM1. This and the following IND... entries all load A
;; with the address of a zero-page pointer and jump to the RAM fetch routine, which returns the byte in A with zero
;; and negative set from it.
;; In: Y = offset
;; Out: A = byte
INDDEF:
    LDA #DEFPNT
    JMP INDSUB_RAM1

;; Reads (FORM)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDFRM:
    LDA #FORM
    JMP INDSUB_RAM1

;; Reads (DSCPNT)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDDPT:
    LDA #DSCPNT
    JMP INDSUB_RAM1

;; Reads (HIGHTR)+Y from RAM bank 0.
;; In: Y = offset
;; Out: A = byte
INDHTR:
    LDA #HIGHTR
    JMP INDSUB_RAM0

;; Reads (HIGHTR)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDHTR_RAM1:
    LDA #HIGHTR
    JMP INDSUB_RAM1

;; Reads (FACMO)+Y from RAM bank 1, typically a byte of the string or descriptor FAC1 points to.
;; In: Y = offset
;; Out: A = byte
INDFMO:
    LDA #FACMO
    JMP INDSUB_RAM1

;; Reads (LOWTR)+Y from RAM bank 0, typically a byte of a program line.
;; In: Y = offset
;; Out: A = byte
INDLOW:
    LDA #LOWTR
    JMP INDSUB_RAM0

;; Reads (STRNG1)+Y from RAM bank 0.
;; In: Y = offset
;; Out: A = byte
INDST1:
    LDA #STRNG1
    JMP INDSUB_RAM0

;; Reads (STRNG1)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDST1_RAM1:
    LDA #STRNG1
    JMP INDSUB_RAM1

;; Reads (GRBPNT)+Y from RAM bank 1, used by garbage collection.
;; In: Y = offset
;; Out: A = byte
INDGRB:
    LDA #GRBPNT
    JMP INDSUB_RAM1

;; Reads (LOWTR)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDLOW_RAM1:
    LDA #LOWTR
    JMP INDSUB_RAM1

;; Reads (INDEX1)+Y from RAM bank 0.
;; In: Y = offset
;; Out: A = byte
INDIN1:
    LDA #INDEX1
    JMP INDSUB_RAM0

;; Tokenizes the line at TXTPTR in place, through the ICRNCH vector (default NCRNCH). Called by MAIN for every line
;; typed and through the JCRUNCH jump table entry.
;; In: TXTPTR = first character of the line (zero-terminated)
;; Out: TXTPTR unchanged, Y = length of the tokenized line including its terminating 0
CRUNCH:
    JMP (ICRNCH)

;; Default CRUNCH. Numbers and quoted strings are copied unchanged, '?' becomes the PRINT token, characters with bit 7
;; set other than pi are deleted, the rest of a line after REM and the rest of a DATA statement are left alone, and
;; each keyword is replaced by its token: first the extended statement list (two-byte $FE tokens), then the extended
;; function list ($CE tokens), then the one-byte list. Every scanned position, except digits and the text inside
;; quotes, is first offered to the IESCLK vector with carry set.
NCRNCH:
    LDA TXTPTR
    PHA
    LDA TXTPTR+1
    PHA

;; Rescan from the current character (CHRGOT) after the text has been shortened.
CRUN05:
    JSR CHRGOT
    JMP CRUN20

;; Advance to the next character and scan it.
CRUN10:
    JSR CHRGET
CRUN20:
    BCC CRUN10
    JMP (IESCLK)

;; Default IESCLK handler, end of the tokenizer chain. With carry clear a wedge has recognized a keyword: Y = keyword
;; length minus one, A = second token byte, X = 0 for a statement or $FF for a function, and it goes to CRUN95 to
;; store the two-byte token. (The listing's comment asks a wedge for the length itself, which would make CRUN95
;; overwrite one character too many; uncertain which was intended.) With carry set it does the built-in checks.
;; In: carry = clear if a wedge claimed the keyword, A = character or second token, X, Y as above
NESCLK:
    BCS NESCLK_NOT_CLAIMED
    JMP CRUN95
NESCLK_NOT_CLAIMED:
    CMP #0
    BEQ CRUN90
    CMP #':'
    BEQ CRUN10
    CMP #'?'
    BNE CRUN30
    LDA #PRINTK
    BNE CRUN75
CRUN30:
    CMP #$80
    BCC CRUN40
    CMP #PI
    BEQ CRUN10
    LDY #1
    JSR KLOOP
    BEQ CRUN05
CRUN40:
    CMP #'"'
    BNE CRUN_ESC
CRUN50:
    JSR CHRGET
    CMP #0
    BEQ CRUN90
    CMP #'"'
    BEQ CRUN10
    BNE CRUN50

;; Looks the text up in the three keyword lists in turn and stores the token found.
CRUN_ESC:
    LDA #>ESC_CMD_LST
    LDY #<ESC_CMD_LST
    JSR RESER
    BCC CRUN_ESC_TRY_FN
    LDA #LOWEST_ESC_CMD_TK+$80-1
    LDX #0
    BEQ CRUN94
CRUN_ESC_TRY_FN:
    LDA #>ESC_FN_LST
    LDY #<ESC_FN_LST
    JSR RESER
    BCC CRUN_ESC_TRY_RESLST
    LDA #LOWEST_ESC_FN_TK+$80-1
    LDX #$FF
    BNE CRUN94
CRUN_ESC_TRY_RESLST:
    LDA #>RESLST
    LDY #<RESLST
    JSR RESER
    BCC CRUN10
    CPY #0
    BEQ CRUN_ESC_PUT_TOKEN
    JSR KLOOP
CRUN_ESC_PUT_TOKEN:
    LDA COUNT

;; Stores the one-byte token in A at TXTPTR; after REM it skips the rest of the line and after DATA the rest of the
;; statement.
CRUN75:
    LDY #0
    STA (TXTPTR),Y
    CMP #REMTK
    BEQ CRUN80
    CMP #DATATK
    BNE CRUN10
    JSR CHRGET
    JSR DATA
    JMP CRUN05
CRUN80:
    JSR CHRGET
    JSR REM

;; End of line: restores TXTPTR and returns the line length in Y.
CRUN90:
    LDX TXTPTR
    PLA
    STA TXTPTR+1
    PLA
    STA TXTPTR
    SEC
    TXA
    SBC TXTPTR
    TAY
    INY
    RTS

;; Turns the list index from RESER into the second byte of an extended token.
CRUN94:
    ADC COUNT

;; Stores an extended token: removes all but two characters of the keyword, writes $FE (statement, X = 0) or $CE
;; (function, X = $FF) and the second byte, and continues scanning after them.
;; In: A = second token byte, X = 0 or $FF, Y = keyword length minus one
CRUN95:
    PHA
    DEY
    JSR KLOOP
    LDA #ESC_CMD_TK
    INX
    BNE CRUN95_STORE_PAIR
    LDA #ESC_FN_TK
CRUN95_STORE_PAIR:
    LDY #0
    STA (TXTPTR),Y
    INY
    PLA
    STA (TXTPTR),Y
    JSR CHRGET
    JMP CRUN10

;; Deletes Y characters at TXTPTR by moving the rest of the zero-terminated line down (the terminator included). M128
;; describes it as deleting one character, which is only the Y = 1 case.
;; In: Y = number of characters to remove
;; Out: A = 0, zero set
;; Keeps: X
KLOOP:
    CLC
    TYA
    ADC TXTPTR
    STA INDEX1
    LDA TXTPTR+1
    ADC #0
    STA INDEX1+1
    LDY #$FF
KLOOP_SHIFT:
    INY
    LDA (INDEX1),Y
    STA (TXTPTR),Y
    BNE KLOOP_SHIFT
    RTS

;; Searches a keyword list for the word at TXTPTR. Characters that are equal keep the comparison going; a match ends
;; where the text character minus the list character is $80: at the keyword's last character, which has bit 7 set in
;; the list, or at a shifted letter in the text (the abbreviation form such as "dO" for DLOAD).
;; In: A = list address high, Y = list address low, TXTPTR = text
;; Out: carry = set if found, COUNT = $80 + index of the keyword in the list, Y = offset of the keyword's last
;; character in the text; carry clear if not found
;; Keeps: X
RESER:
    STA INDEX1+1
    STY INDEX1
    LDY #0
    STY COUNT
    DEY
RESE10:
    INY
RESE20:
    LDA (TXTPTR),Y
    SEC
    SBC (INDEX1),Y
    BEQ RESE10
    CMP #$80
    BEQ RESE60
RESE30:
    LDA (INDEX1),Y
    BMI RESE40
    INY
    BNE RESE30
RESE40:
    INY
    INC COUNT
    CLC
    TYA
    ADC INDEX1
    STA INDEX1
    BCC RESE50
    INC INDEX1+1
RESE50:
    CLC
    LDY #0
    LDA (INDEX1),Y
    BNE RESE20
RESE60:
    ORA COUNT
    STA COUNT
    RTS

;; One-byte token keywords in token order from END ($80) to WHILE ($FD), the last character of each with bit 7 set,
;; ending in a 0 byte. Includes the operators and function names; the slot of $CE is a lone $80 byte and $FE has no
;; entry.
RESLST:
    .byte "EN",'D'+$80
    .byte "FO",'R'+$80
    .byte "NEX",'T'+$80
    .byte "DAT",'A'+$80
    .byte "INPUT",'#'+$80
    .byte "INPU",'T'+$80
    .byte "DI",$CD
    .byte "REA",$C4
    .byte "LE",'T'+$80
    .byte "GOT",$CF
    .byte "RU",$CE
    .byte "I",'F'+$80
    .byte "RESTOR",'E'+$80
    .byte "GOSU",$C2
    .byte "RETUR",$CE
    .byte "RE",$CD
    .byte "STO",$D0
    .byte "O",$CE
    .byte "WAI",'T'+$80
    .byte "LOA",$C4
    .byte "SAV",'E'+$80
    .byte "VERIF",$D9
    .byte "DE",'F'+$80
    .byte "POK",'E'+$80
    .byte "PRINT",$A3
    .byte "PRIN",'T'+$80
    .byte "CON",'T'+$80
    .byte "LIS",'T'+$80
    .byte "CL",'R'+$80
    .byte "CM",$C4
    .byte "SY",$D3
    .byte "OPE",$CE
    .byte "CLOS",'E'+$80
    .byte "GE",'T'+$80
    .byte "NE",$D7
    .byte "TAB",$A8
    .byte "T",$CF
    .byte "F",$CE
    .byte "SPC",$A8
    .byte "THE",$CE
    .byte "NO",'T'+$80
    .byte "STE",$D0
    .byte $AB
    .byte $AD
    .byte $AA
    .byte $AF
    .byte $DE
    .byte "AN",$C4
    .byte "O",'R'+$80
    .byte 190
    .byte $BD
    .byte 188
    .byte "SG",$CE
    .byte "IN",'T'+$80
    .byte "AB",$D3
    .byte "US",'R'+$80
    .byte "FR",'E'+$80
    .byte "PO",$D3
    .byte "SQ",'R'+$80
    .byte "RN",$C4
    .byte "LO",$C7
    .byte "EX",$D0
    .byte "CO",$D3
    .byte "SI",$CE
    .byte "TA",$CE
    .byte "AT",$CE
    .byte "PEE",$CB
    .byte "LE",$CE
    .byte "STR",'$'+$80
    .byte "VA",$CC
    .byte "AS",$C3
    .byte "CHR",'$'+$80
    .byte "LEFT",'$'+$80
    .byte "RIGHT",'$'+$80
    .byte "MID",'$'+$80
    .byte "G",$CF
    .byte "RG",'R'+$80
    .byte "RCL",'R'+$80
    .byte $80
    .byte "JO",$D9
    .byte "RDO",'T'+$80
    .byte "DE",$C3
    .byte "HEX",'$'+$80
    .byte "ERR",'$'+$80
    .byte "INST",'R'+$80
    .byte "ELS",'E'+$80
    .byte "RESUM",'E'+$80
    .byte "TRA",$D0
    .byte "TRO",$CE
    .byte "TROF",'F'+$80
    .byte "SOUN",'D'+$80
    .byte "VO",'L'+$80
    .byte "AUT",$CF
    .byte "PUDE",'F'+$80
    .byte "GRAPHI",$C3
    .byte "PAIN",'T'+$80
    .byte "CHA",'R'+$80
    .byte "BO",$D8
    .byte "CIRCL",'E'+$80
    .byte "GSHAP",'E'+$80
    .byte "SSHAP",'E'+$80
    .byte "DRA",$D7
    .byte "LOCAT",'E'+$80
    .byte "COLO",'R'+$80
    .byte "SCNCL",'R'+$80
    .byte "SCAL",'E'+$80
    .byte "HEL",$D0
    .byte "D",$CF
    .byte "LOO",$D0
    .byte "EXI",'T'+$80
    .byte "DIRECTOR",$D9
    .byte "DSAV",'E'+$80
    .byte "DLOA",$C4
    .byte "HEADE",'R'+$80
    .byte "SCRATC",$C8
    .byte "COLLEC",'T'+$80
    .byte "COP",$D9
    .byte "RENAM",'E'+$80
    .byte "BACKU",$D0
    .byte "DELET",'E'+$80
    .byte "RENUMBE",'R'+$80
    .byte "KE",$D9
    .byte "MONITO",'R'+$80
    .byte "USIN",$C7
    .byte "UNTI",$CC
    .byte "WHIL",'E'+$80
    .byte 0

;; Keywords of the $FE extended statement tokens, from BANK ($02) to SLOW ($26). The entries for $20 and $22 are a
;; lone shifted space, which can never match a typed line, since CHRGET skips spaces; they reserve the token values
;; $20 (a space) and $22 (a quote).
ESC_CMD_LST:
    .byte "BAN",'K'+$80
    .byte "FILTE",'R'+$80
    .byte "PLA",'Y'+$80
    .byte "TEMP",'O'+$80
    .byte "MOVSP",'R'+$80
    .byte "SPRIT",'E'+$80
    .byte "SPRCOLO",'R'+$80
    .byte "RRE",'G'+$80
    .byte "ENVELOP",'E'+$80
    .byte "SLEE",'P'+$80
    .byte "CATALO",'G'+$80
    .byte "DOPE",'N'+$80
    .byte "APPEN",'D'+$80
    .byte "DCLOS",'E'+$80
    .byte "BSAV",'E'+$80
    .byte "BLOA",'D'+$80
    .byte "RECOR",'D'+$80
    .byte "CONCA",'T'+$80
    .byte "DVERIF",'Y'+$80
    .byte "DCLEA",'R'+$80
    .byte "SPRSA",'V'+$80
    .byte "COLLISIO",'N'+$80
    .byte "BEGI",'N'+$80
    .byte "BEN",'D'+$80
    .byte "WINDO",'W'+$80
    .byte "BOO",'T'+$80
    .byte "WIDT",'H'+$80
    .byte "SPRDE",'F'+$80
    .byte "QUI",'T'+$80
    .byte "STAS",'H'+$80
    .byte ' '+$80
    .byte "FETC",'H'+$80
    .byte ' '+$80
    .byte "SWA",'P'+$80
    .byte "OF",'F'+$80
    .byte "FAS",'T'+$80
    .byte "SLO",'W'+$80
    .byte 0

;; Keywords of the $CE extended function tokens: POT ($02) to POINTER ($0A). The list is followed by two spare 0
;; bytes.
ESC_FN_LST:
    .byte "PO",'T'+$80
    .byte "BUM",'P'+$80
    .byte "PE",'N'+$80
    .byte "RSPPO",'S'+$80
    .byte "RSPRIT",'E'+$80
    .byte "RSPCOLO",'R'+$80
    .byte "XO",'R'+$80
    .byte "RWINDO",'W'+$80
    .byte "POINTE",'R'+$80
    .byte 0
    .byte 0,0

;; Statement dispatch table, each entry the routine address minus one for the RTS trick in XEQCM5: tokens $80-$A2 (END
;; to NEW), then $D5-$FA (ELSE to MONITOR) packed right after them, then the $FE extended statements $02-$26. BEGIN
;; dispatches to SNERR and BEND to DATA (both only make sense inside IF), QUIT and OFF to BAD_COMMAND, and the unused
;; extended tokens $20 and $22 hold 0, so a hand-poked $FE $20 or $FE $22 would jump to $0001.
STMDSP:
    .word END-1
    .word FOR-1
    .word NEXT-1
    .word DATA-1
    .word INPUTN-1
    .word INPUT-1
    .word DIM-1
    .word READ-1
    .word LET-1
    .word GOTO-1
    .word RUN-1
    .word IF-1
    .word RESTOR-1
    .word GOSUB-1
    .word RETURN-1
    .word REM-1
    .word STOP-1
    .word ONGOTO-1
    .word WAIT-1
    .word LOAD-1
    .word SAVE-1
    .word VERIFY-1
    .word DEF-1
    .word POKE-1
    .word PRINTN-1
    .word PRINT-1
    .word CONT-1
    .word LIST-1
    .word CLEAR-1
    .word CMD-1
    .word SYS-1
    .word OPEN-1
    .word CLOSE-1
    .word GET-1
    .word NEW-1
    .word ELSE-1
    .word RESUME-1
    .word TRAP-1
    .word TRON-1
    .word TROFF-1
    .word SOUND-1
    .word VOLUME-1
    .word AUTO-1
    .word PUCTRL-1
    .word GRAPHIC-1
    .word PAINT-1
    .word CHAR-1
    .word BOX-1
    .word CIRCLE-1
    .word GSHAPE-1
    .word SSHAPE-1
    .word DRAW-1
    .word LOCATE-1
    .word COLOR-1
    .word SCNCLR-1
    .word SCALE-1
    .word HELP-1
    .word DO-1
    .word LOOP-1
    .word EXIT-1
    .word CATALOG-1
    .word DSAVE-1
    .word DLOAD-1
    .word HEADER-1
    .word SCRATC-1
    .word COLLECT-1
    .word DCOPY-1
    .word RENAME-1
    .word BACKUP-1
    .word DELETE-1
    .word RENUM-1
    .word KEY-1
    .word _MONITOR-1
    .word BANK-1
    .word FILTER-1
    .word PLAY-1
    .word TEMPO-1
    .word MOVSPR-1
    .word SPRITE-1
    .word SPRCOLOR-1
    .word RREG-1
    .word ENVELOPE-1
    .word SLEEP-1
    .word CATALOG-1
    .word DOPEN-1
    .word APPEND-1
    .word DCLOSE-1
    .word BSAVE-1
    .word BLOAD-1
    .word RECORD-1
    .word CONCAT-1
    .word DVERIFY-1
    .word DCLEAR-1
    .word SPRSAV-1
    .word COLLISION-1
    .word SNERR-1
    .word DATA-1
    .word WINDOW-1
    .word BOOT-1
    .word SET_WIDTH-1
    .word SPRDEF-1
    .word BAD_COMMAND-1
    .word STASH-1
    .word 0
    .word FETCH-1
    .word 0
    .word SWAP-1
    .word BAD_COMMAND-1
    .word FAST-1
    .word SLOW-1

;; Function dispatch table (exact addresses, called through JMPER): tokens $B4-$CA (SGN to MID$), then $CC-$D3 (RGR to
;; ERR$) shifted down one to close the gap left by GO, then the $CE extended functions $02-$0A. The 0 entry stands in
;; the slot of the $CE escape token itself. M128 gives this table's address as $478D (digits transposed); it starts at
;; $47D8. M128's $4816 for the extended part is right.
FUNDSP:
    .word SGN
    .word INT
    .word ABS
    .word USRPOK
    .word FRE
    .word POS
    .word SQR
    .word RND
    .word LOG
    .word EXP
    .word COS
    .word SIN
    .word TAN
    .word ATN
    .word PEEK
    .word LEN
    .word STRD
    .word VAL
    .word ASC
    .word CHRD
    .word LEFTD
    .word RIGHTD
    .word MIDD
    .word RGR
    .word RCLR
    .word 0
    .word JOY
    .word RDOT
    .word DCML
    .word HEXD
    .word ERRD
    .word POT
    .word BUMP
    .word PEN
    .word RSPPOS
    .word RSPRITE
    .word RSPCOLOR
    .word XOR
    .word RWINDOW
    .word POINTER

;; Binary operator table used by FRMEVL: for +, -, *, /, ^, AND and OR in token order, a priority byte followed by the
;; routine address minus one. The JOPTAB entry of the BASIC jump table JMPs here, into data, as in the listing.
OPTAB:
    .byte 121
    .word FADDT-1
    .byte 121
    .word FSUBT-1
    .byte 123
    .word FMULTT-1
    .byte 123
    .word FDIVT-1
    .byte 127
    .word FPWRT-1
    .byte 80
    .word ANDOP-1
    .byte 70
    .word OROP-1

;; Operator entries for unary minus (priority 125, NEGOP) and NOT (priority 90, NOTOP), same format as OPTAB.
NEGTAB:
    .byte 125
    .word NEGOP-1
    .byte 90
    .word NOTOP-1

;; Operator entry for the relational operators (priority 100, DOREL).
PTDORL:
    .byte 100
    .word DOREL-1

;; Executes QUIT and OFF, which are reserved but unimplemented: UNIMPLEMENTED COMMAND error.
BAD_COMMAND:
    LDX #ERR_BAD_COMMAND
    JMP ERROR

;; Error message texts in error number order (1 TOO MANY FILES to 41 FILE READ), the last character of each with bit 7
;; set. BREAK (30) carries a stray 0 byte and a trailing space; both print as nothing visible and ERR$ skips the 0.
ERR01:
    .byte "TOO MANY FILE",'S'+$80
    .byte "FILE OPE",'N'+$80
    .byte "FILE NOT OPE",'N'+$80
    .byte "FILE NOT FOUN",'D'+$80
    .byte "DEVICE NOT PRESEN",'T'+$80
    .byte "NOT INPUT FIL",'E'+$80
    .byte "NOT OUTPUT FIL",'E'+$80
    .byte "MISSING FILE NAM",'E'+$80
    .byte "ILLEGAL DEVICE NUMBE",'R'+$80
    .byte "NEXT WITHOUT FO",'R'+$80
    .byte "SYNTA",'X'+$80
    .byte "RETURN WITHOUT GOSU",'B'+$80
    .byte "OUT OF DAT",'A'+$80
    .byte "ILLEGAL QUANTIT",'Y'+$80
    .byte "OVERFLO",'W'+$80
    .byte "OUT OF MEMOR",'Y'+$80
    .byte "UNDEF",$27,"D STATEMEN",'T'+$80
    .byte "BAD SUBSCRIP",'T'+$80
    .byte "REDIM",$27,"D ARRA",'Y'+$80
    .byte "DIVISION BY ZER",'O'+$80
    .byte "ILLEGAL DIREC",'T'+$80
    .byte "TYPE MISMATC",'H'+$80
    .byte "STRING TOO LON",'G'+$80
    .byte "FILE DAT",'A'+$80
    .byte "FORMULA TOO COMPLE",'X'+$80
    .byte "CAN",$27,"T CONTINU",'E'+$80
    .byte "UNDEF'D FUNCTIO",'N'+$80
    .byte "VERIF",'Y'+$80
    .byte "LOA",'D'+$80
    .byte "BREAK",0,' '+$80
    .byte "CAN'T RESUM",'E'+$80
    .byte "LOOP NOT FOUN",'D'+$80
    .byte "LOOP WITHOUT D",'O'+$80
    .byte "DIRECT MODE ONL",'Y'+$80
    .byte "NO GRAPHICS ARE",'A'+$80
    .byte "BAD DIS",'K'+$80
    .byte "BEND NOT FOUN",'D'+$80
    .byte "LINE NUMBER TOO LARG",'E'+$80
    .byte "UNRESOLVED REFERENC",'E'+$80
    .byte "UNIMPLEMENTED COMMAN",'D'+$80
    .byte "FILE REA",'D'+$80

;; Points INDEX2 at the text of an error message by counting past the earlier ones. Used by the error handler and
;; ERR$.
;; In: A = error number minus one
;; Out: INDEX2 = message address, Y = 0
ERSTUP:
    TAX
    LDY #0
    LDA #<ERR01
    STA INDEX2
    LDA #>ERR01
    STA INDEX2+1
ERSTUP_NEXT_MSG:
    DEX
    BMI ERSTUP_DONE
ERSTUP_SKIP_CHAR:
    LDA (INDEX2),Y
    PHA
    INC INDEX2
    BNE ERSTUP_TEST_END
    INC INDEX2+1
ERSTUP_TEST_END:
    PLA
    BPL ERSTUP_SKIP_CHAR
    BMI ERSTUP_NEXT_MSG
ERSTUP_DONE:
    RTS

;; Executes the statement after TXTPTR, through the IGONE vector (default NGONE).
;; Also: GONE (M128)
XEQCM:
    JMP (IGONE)

;; Default IGONE handler. In a running program, unless a COLLISION trap is already being serviced (INTVAL bit 7), it
;; checks the three trap flags (sprite-sprite, sprite-background, light pen) set by the IRQ code; for each pending one
;; it clears the flag, pushes a GOSUB frame and runs the trap's line with a nested NEWSTT until the handler's RETURN
;; comes back here, then restores TXTPTR. Then it reads the next character and executes it.
NGONE:
    BIT RUNMOD
    BPL NGONE_NEXT_STATEMENT
    LDA INTVAL
    BMI NGONE_NEXT_STATEMENT
    LDX #2
NGONE_CHECK_TRIP:
    LDA INT_TRIP_FLAG,X
    BEQ NGONE_NEXT_TRIP
    LDA #0
    STA INT_TRIP_FLAG,X
    LDA INT_ADR_LO,X
    STA LINNUM
    LDA INT_ADR_HI,X
    STA LINNUM+1
    TXA
    PHA
    LDA TXTPTR
    PHA
    LDA TXTPTR+1
    PHA
    LDA INTVAL
    ORA #$80
    STA INTVAL
    JSR CHRGET
    JSR GOSUB_SUB
    JSR GOTO_1
    JSR NEWSTT
    LDA INTVAL
    AND #$7F
    STA INTVAL
    PLA
    STA TXTPTR+1
    PLA
    STA TXTPTR
    PLA
    TAX
NGONE_NEXT_TRIP:
    DEX
    BPL NGONE_CHECK_TRIP
NGONE_NEXT_STATEMENT:
    JSR CHRGET

;; Executes the statement whose first character is in A (from CHRGOT), then continues with NEWSTT. MAIN enters here
;; for a direct-mode line.
XEQDIR:
    JSR XEQCM3

;; Interpreter loop: checks RUN/STOP, in a program saves TXTPTR in OLDTXT for CONT and S in OLDSTK for TRAP, and then
;; either continues after a ':' or, at the end of a line, goes to READY (direct mode or end of program) or loads
;; CURLIN with the next line's number and executes its first statement. Statements return here because XEQCM3 is
;; called just before it.
NEWSTT:
    JSR IS_STOP_KEY_DOWN
    BIT RUNMOD
    BPL NEWSTT_CHECK_END
    JSR TTO
    TSX
    STX OLDSTK
NEWSTT_CHECK_END:
    LDY #0
    JSR INDTXT
    BEQ NEWSTT_END_OF_LINE
    JMP MORSTS
NEWSTT_END_OF_LINE:
    BIT RUNMOD
    BPL NSTT5
    LDY #2
    JSR INDTXT
    BEQ NSTT5
    INY
    JSR INDTXT
    STA CURLIN
    INY
    JSR INDTXT
    STA CURLIN+1
    TYA
    CLC
    ADC TXTPTR
    STA TXTPTR
    BCC NEWSTT_GO_LINE
    INC TXTPTR+1
NEWSTT_GO_LINE:
    JMP XEQCM

;; End of a direct line or of the program: READY.
NSTT5:
    JMP READY

;; Saves the text pointer in OLDTXT (where CONT resumes).
;; Out: A, Y = TXTPTR
;; Keeps: X
TTO:
    LDA TXTPTR
    LDY TXTPTR+1
    STA OLDTXT
    STY OLDTXT+1
XEQRTS:
    RTS

;; Executes one statement. Returns at once if A is 0 or ':' (zero set, an empty statement); in a running program with
;; TRON in effect it first prints the line number in brackets. Also called by IF to run the statement after THEN or
;; ELSE.
;; In: A = first character, zero = set for end of statement
XEQCM3:
    BEQ XEQRTS
    BIT TRCFLG
    BPL XEQCM2
    BIT RUNMOD
    BPL XEQCM2
    PHA
    LDA #'['
    JSR OUTDO
    JSR CURPRT
    LDA #']'
    JSR OUTDO
    PLA

;; Dispatches the statement whose first byte is in A: $FE goes to XEQESC, GO to GO_WITHOUT_TO, MID$ to the MID$=
;; statement, statement tokens to their STMDSP entry, any byte below $80 to LET, and any other token to SYNTAX ERROR.
;; ON...GOTO/GOSUB also enters here.
;; In: A = first character
XEQCM2:
    CMP #ESC_CMD_TK
    BEQ XEQESC
    CMP #GOTK
    BNE XEQCM2_NOT_GO
    JMP GO_WITHOUT_TO
XEQCM2_NOT_GO:
    CMP #MIDDTK
    BEQ XEQMID
    CMP #MONTK+1
    BCS SNERR1
    CMP #SCRATK+1
    BCC XEQCM4
    CMP #ELSETK
    BCC SNERR1
    SBC #ELSETK-SCRATK-1
XEQCM4:
    SEC
    SBC #ENDTK
    BCS XEQCM5
    JMP LET

;; Pushes the STMDSP entry for the index in A and leaves through CHRGET, whose RTS starts the statement with the next
;; character already read.
;; In: A = token minus $80, after the gap is closed
XEQCM5:
    ASL
    TAY
    LDA STMDSP+1,Y
    PHA
    LDA STMDSP,Y
    PHA
    JMP CHRGET

;; Statement starting with MID$: the MID$( )= assignment at MIDWRK+1, entered through CHRGET.
XEQMID:
    LDA #>MIDWRK
    PHA
    LDA #<MIDWRK
    PHA
XEQCHR:
    JMP CHRGET

;; Executes a $FE extended statement. Second bytes $02-$26 go through STMDSP; others are passed to the IESCEX vector
;; with carry set for a wedge. A missing second byte is a SYNTAX ERROR.
XEQESC:
    JSR CHRGET
    BEQ SNERR1
    CMP #LOWEST_ESC_CMD_TK
    BCC XEQESC_FOREIGN
    CMP #HIGHEST_ESC_CMD_TK+1
    BCS XEQESC_FOREIGN
    ADC #MONTK-ELSETK+SCRATK-ENDTK-LOWEST_ESC_CMD_TK+2
    BNE XEQCM5
XEQESC_FOREIGN:
    SEC
    JMP (IESCEX)

;; Default IESCEX handler: SYNTAX ERROR if no wedge cleared carry, otherwise reads the next character and returns.
;; In: carry = set if the token was not handled
NESCEX:
    BCC XEQCHR

;; SYNTAX ERROR, shared by the dispatcher.
SNERR1:
    JMP SNERR

;; A statement ended on something other than ':' or end of line: SYNTAX ERROR; after ':' the next statement runs.
MORSTS:
    CMP #':'
    BNE SNERR1
    JMP XEQCM

;; Tests the RUN/STOP key. If it is up it returns. If down and no TRAP is set it breaks like STOP (BREAK message, CONT
;; possible). With TRAP set it waits for the key to be released and raises error 30 (BREAK), which the trap catches.
;; Called by NEWSTT and by slow statements.
IS_STOP_KEY_DOWN:
    JSR K_STOP
    BEQ IS_STOP_KEY_PRESSED
    RTS
IS_STOP_KEY_PRESSED:
    LDY TRAPNO+1
    INY
    BEQ STOP_1
IS_STOP_KEY_WAIT_RELEASE:
    JSR K_STOP
    BEQ IS_STOP_KEY_WAIT_RELEASE
    LDX #ERBRK
    JMP ERROR

;; STOP statement: a BREAK stop that CONT can resume. If more text follows the keyword it returns and NEWSTT reports a
;; SYNTAX ERROR.
;; In: carry = set and zero = set at end of statement (from CHRGET)
STOP:
    BCS STOPC

;; END statement: stops the program quietly and goes to READY; CONT can resume.
END:
    CLC
STOPC:
    BNE DO_RTS

;; Common stop: in a running program saves TXTPTR and CURLIN (OLDTXT, OLDLIN) for CONT, then goes to DIRIS. Entered
;; with carry set for STOP and RUN/STOP, clear for END.
STOP_1:
    BIT RUNMOD
    BPL DIRIS
    JSR TTO
    LDA CURLIN
    LDY CURLIN+1
    STA OLDLIN
    STY OLDLIN+1

;; Drops the return address, then with carry set prints "BREAK" and the line (ERRFIN), with carry clear just READY.
DIRIS:
    PLA
    PLA
    BCC DIRIS_END
    JSR K_PRIMM
    .byte CR,$A,"BREAK",0
    JMP ERRFIN
DIRIS_END:
    JMP READY

;; Returns when STOP or END is followed by more text.
DO_RTS:
    RTS

;; Evaluates a function call from EVAL. Tokens above INSTR are a SYNTAX ERROR; $CE goes to DO_ESC_FN. LEFT$, RIGHT$
;; and MID$ take ( string , byte and leave the descriptor and byte on the stack for the function; INSTR is handed the
;; string; the others evaluate their parenthesized argument with PARCHK. The token GO ($CB) is not excluded and is
;; folded onto MID$ by the gap closing, so GO( ) in an expression appears to act as MID$ (untested).
;; In: A = token, TXTPTR at the token
;; Out: FAC1 = result
ISFUN:
    CMP #ESC_FN_TK
    BEQ DO_ESC_FN
    CMP #INSTTK+1
    BCS SNERR1
    CMP #MIDDTK+1
    BCC ISFUN_HAVE_INDEX
    SBC #RGRTK-MIDDTK-1
ISFUN_HAVE_INDEX:
    PHA
    TAX
    JSR CHRGET
    CPX #INSTTK-1
    BEQ ISFUN_STRING_ARGS
    CPX #MIDDTK+1
    BCS OKNORM
    CPX #LEFTTK
    BCC OKNORM
ISFUN_STRING_ARGS:
    JSR CHKOPN
    JSR FRMEVL
    JSR CHKCOM
    JSR CHKSTR
    PLA
    CMP #INSTTK-1
    BEQ INSTGO
    TAX
    LDA FACMO+1
    PHA
    LDA FACMO
    PHA
    TXA
    PHA
    JSR GETBYT
    PLA
    TAY
    TXA
    PHA
    TYA
    JMP FINGO

;; Evaluates a single parenthesized argument for a numeric-style function.
OKNORM:
    JSR PARCHK
    PLA

;; Calls the FUNDSP routine for the index in A through JMPER, then checks the result is numeric. String functions
;; discard this return address and so skip the check.
;; In: A = token, gap-adjusted
;; Out: FAC1 = result
FINGO:
    SEC
    SBC #ONEFUN
    ASL
    TAY
    LDA FUNDSP+1,Y
    STA JMPER+2
    LDA FUNDSP,Y
    STA JMPER+1
    JSR JMPER
    JMP CHKNUM

;; Evaluates a $CE extended function. Except for POINTER (whose argument is a variable name), it checks '(' and
;; evaluates the first argument before dispatching. Unknown second bytes go to ESC_FN_VEC.
DO_ESC_FN:
    JSR CHRGET
    BEQ SNERR6
    CMP #POINTER_TK
    BEQ DO_ESC_FN_CHECK_RANGE
    PHA
    JSR CHRGET
    JSR CHKOPN
    JSR FRMEVL
    PLA
DO_ESC_FN_CHECK_RANGE:
    CMP #LOWEST_ESC_FN_TK
    BCC FOREIGN_ESC_FN
    CMP #HIGHEST_ESC_FN_TK+1
    BCS FOREIGN_ESC_FN
    ADC #HIGHEST_OLD_FN_TK-LOWEST_ESC_FN_TK-1
    BNE FINGO

;; Offers an unknown $CE function to a wedge through ESC_FN_VEC with carry set.
FOREIGN_ESC_FN:
    SEC
    JSR GO_FOREIGN_ESC_FN

;; Default ESC_FN_VEC target, also where a wedge returns: SYNTAX ERROR if carry is still set, otherwise checks the
;; result is numeric.
;; In: carry = set if no wedge handled the function
N_ESC_FN_VEC:
    BCS SNERR6
    JMP CHKNUM

;; JMP (ESC_FN_VEC).
GO_FOREIGN_ESC_FN:
    JMP (ESC_FN_VEC)

;; Goes on to INSTR.
INSTGO:
    JMP INSTR

;; SYNTAX ERROR for the function dispatcher.
SNERR6:
    JMP SNERR

;; OR operator: converts both operands to 16-bit integers and ORs them (computed as AND with both operands and the
;; result complemented). On entry: FAC1, ARG = operands.
;; Out: FAC1 = result
;; Also: OR (M128)
OROP:
    LDY #255
    .byte $2C

;; AND operator: 16-bit bitwise AND of the integer values of ARG and FAC1. On entry: FAC1, ARG = operands.
;; Out: FAC1 = result
;; Also: AND (M128)
ANDOP:
    LDY #0
    STY COUNT
    JSR AYINT
    LDA FACMO
    EOR COUNT
    STA INTEGR
    LDA FACLO
    EOR COUNT
    STA INTEGR+1
    JSR MOVFA
    JSR AYINT
    LDA FACLO
    EOR COUNT
    AND INTEGR+1
    EOR COUNT
    TAY
    LDA FACMO
    EOR COUNT
    AND INTEGR
    EOR COUNT
    JMP GIVAYF

;; Relational operators (less than, equal, greater than, and their combinations). Compares ARG with FAC1, numerically
;; or as strings, and tests the outcome against the relation bits in DOMASK. On entry: Carry = set if the left operand
;; is a string, FAC1 = right operand, ARG = left operand, DOMASK = relation bits.
;; Out: FAC1 = -1 if the relation holds, else 0
DOREL:
    JSR CHKVAL
    BCS STRCMP
    LDA ARGSGN
    ORA #$7F
    AND ARGHO
    STA ARGHO
    LDA #<ARGEXP
    LDY #>ARGEXP
    JSR FCOMP
    TAX
    JMP QCOMP

;; String comparison: frees both temporaries and compares the strings in bank 1 byte by byte; when one is a prefix of
;; the other the shorter is less.
STRCMP:
    LDA #0
    STA VALTYP
    DEC OPMASK
    JSR FREFAC
    STA DSCTMP
    STX DSCTMP+1
    STY DSCTMP+2
    LDA ARGMO
    LDY ARGMO+1
    JSR FRETMP
    STX ARGMO
    STY ARGMO+1
    TAX
    SEC
    SBC DSCTMP
    BEQ STASGN
    LDA #1
    BCC STASGN
    LDX DSCTMP
    LDA #$FF
STASGN:
    STA FACSGN
    LDY #255
    INX
NXTCMP:
    INY
    DEX
    BNE GETCMP
    LDX FACSGN

;; Turns the -1/0/1 comparison result in X into true or false.
QCOMP:
    BMI DOCMP
    CLC
    BCC DOCMP
GETCMP:
    LDA #ARGMO
    JSR INDSUB_RAM1
    PHA
    LDA #DSCTMP+1
    JSR INDSUB_RAM1
    STA SYNTMP
    PLA
    CMP SYNTMP
    BEQ NXTCMP
    LDX #$FF
    BCS DOCMP
    LDX #1

;; Builds the outcome bit and masks it with DOMASK.
DOCMP:
    INX
    TXA
    ROL
    AND DOMASK
    BEQ GOFLOT
    LDA #$FF
GOFLOT:
    JMP FLOAT

;; Prints CR, "READY.", CR.
REDDY:
    JSR K_PRIMM
    .byte CR,"READY.",CR,0
    RTS

;; Returns to direct mode with READY: enters the error handler with X = $80, so the IERROR vector also sees it.
READY:
    LDX #$80
    .byte $2C

;; OUT OF MEMORY error.
OMERR:
    LDX #ERROM

;; Raises a BASIC error through the IERROR vector (default NERROR).
;; In: X = error number, or $80 for plain READY
ERROR:
    JMP (IERROR)

;; Default error handler. Selects ROM over RAM bank 0; X = $80 just prints READY. Otherwise it records the error
;; number in ERRNUM and, in a program, the line and text position in ERRLIN and ERRTXT. If a TRAP is set it disables
;; the trap, keeps the line high byte in TMPTRP for RESUME, restores S from OLDSTK and continues at the trap line.
;; Otherwise it prints the message (ERRISD). In the -02 ROM string temporaries piled up when errors were trapped; -04
;; calls ERROR_PATCH, which also resets TEMPPT (release note 8).
;; In: X = error number or $80
NERROR:
    STA SW_ROM_RAM0
    TXA
    BMI READYX
    STX ERRNUM
    BIT RUNMOD
    BPL ERRISD
    LDY #1
NERROR_SAVE_LINE:
    LDA a:CURLIN,Y
    STA ERRLIN,Y
    LDA OLDTXT,Y
    STA ERRTXT,Y
    DEY
    BPL NERROR_SAVE_LINE
    LDY TRAPNO+1
    INY
    BEQ ERRISD
    DEY
    STY LINNUM+1
    STY TMPTRP
    LDY TRAPNO
    STY LINNUM
    LDX #$FF
.if REVISION = 2
    STX TRAPNO+1
.else
    JSR ERROR_PATCH
.endif
    LDX OLDSTK
    TXS
    JSR LUK4IT
    JMP NEWSTT

;; Prints an untrapped error: restores the default input and output channels, returns the 40-column screen to text
;; mode, prints "?", the message and " ERROR", resets the processor stack (STKINI) and goes on to ERRFIN.
;; In: X = error number
ERRISD:
    DEX
    TXA
    JSR ERSTUP
    JSR K_CLRCH
    LDA #0
    STA CHANNL
    BIT _MODE
    BMI ERRISD_PRINT
    STA _GRAPHM
ERRISD_PRINT:
    JSR CRDO
    JSR OUTQST
    LDY #0

;; Prints the message at INDEX2 up to its last character.
GETERR:
    LDA (INDEX2),Y
    PHA
    AND #127
    JSR OUTDO
    INY
    PLA
    BPL GETERR
    JSR STKINI
    JSR K_PRIMM
    .byte " ERROR",0

;; Prints " IN line" when a program was running, then READYX.
ERRFIN:
    LDY CURLIN+1
    INY
    BEQ READYX
    JSR INPRT

;; Prints READY., turns Kernal control messages on, sets direct mode and falls into MAIN. M128 calls this address
;; MAIN.
READYX:
    JSR REDDY
    LDA #$80
    JSR _SETMSG
    LDA #0
    STA RUNMOD

;; Direct-mode input loop, through the IMAIN vector (default NMAIN).
MAIN:
    JMP (IMAIN)

;; Default IMAIN: marks direct mode (CURLIN+1 = $FF), reads a line with INLIN and handles it.
NMAIN:
    LDX #$FF
    STX CURLIN+1
    JSR INLIN

;; Handles the line before X/Y: an empty line is ignored, a line starting with a number is stored in the program
;; (MAIN1), anything else is tokenized and executed directly. Reached from NMAIN and through the JEXECUTE_A_LINE
;; jump-table entry.
;; In: X, Y = address of the byte before the line (low, high)
EXECUTE_A_LINE:
    STX TXTPTR
    STY TXTPTR+1
    JSR CHRGET
    TAX

;; Dispatches on the first character of the input line (zero for empty, carry clear for a digit).
MAIN00:
    BEQ MAIN
    BCC MAIN1
    JSR CRUNCH
    JSR CHRGOT
    JMP XEQDIR

;; Stores a numbered line: reads the number, tokenizes the text and looks for the line. An existing line is first
;; checked so that its replacement will fit (to avoid losing the old line on OUT OF MEMORY, assuming lines under 256
;; bytes), then removed by moving the following text down; NODEL inserts the new text.
MAIN1:
    JSR LINGET
    JSR CRUNCH
    STY COUNT
    JSR FNDLIN
    BCC NODEL
    LDY #0
    JSR INDLOW
    SEC
    SBC LOWTR
    SEC
    SBC #4
    SBC COUNT
    BCS MAIN1_DELETE_LINE
    EOR #$FF
    ADC #1
    LDY TEXT_TOP+1
    ADC TEXT_TOP
    BCC MAIN1_CHECK_ROOM
    INY
MAIN1_CHECK_ROOM:
    CPY MAX_MEM_0+1
    BCC MAIN1_DELETE_LINE
    BNE MAIN1_NO_ROOM
    CMP MAX_MEM_0
    BCC MAIN1_DELETE_LINE
MAIN1_NO_ROOM:
    JMP OMERR
MAIN1_DELETE_LINE:
    LDY #1
    JSR INDLOW
    STA INDEX1+1
    LDA TEXT_TOP
    STA INDEX1
    LDA LOWTR+1
    STA INDEX2+1
    DEY
    JSR INDLOW
    CLC
    SBC LOWTR
    EOR #$FF
    CLC
    ADC TEXT_TOP
    STA TEXT_TOP
    STA INDEX2
    LDA TEXT_TOP+1
    ADC #255
    STA TEXT_TOP+1
    SBC LOWTR+1
    TAX
    SEC
    LDA LOWTR
    SBC TEXT_TOP
    TAY
    BCS QDECT1
    INX
    DEC INDEX2+1

;; Block move of the program text down over the deleted line.
QDECT1:
    CLC
    ADC INDEX1
    BCC QDECT1_MOVE_DOWN
    DEC INDEX1+1
    CLC
QDECT1_MOVE_DOWN:
    JSR INDIN1
    STA (INDEX2),Y
    INY
    BNE QDECT1_MOVE_DOWN
    INC INDEX1+1
    INC INDEX2+1
    DEX
    BNE QDECT1_MOVE_DOWN

;; Inserts the new line (unless only a number was typed, which just deletes): resets the processor stack (STKINI) but
;; leaves variables alone, checks room below MAX_MEM_0, moves the following text up, writes a dummy link, the line
;; number and the tokenized text, relinks, resets TXTPTR and, with AUTO on, types the next line number (below 64000)
;; into the keyboard buffer followed by a cursor-right.
NODEL:
    JSR STKINI
    JSR LNKPRG
    LDY #0
    LDA (TXTPTR),Y
    BNE NODEL_INSERT
    JMP MAIN00
NODEL_INSERT:
    CLC
    LDA TEXT_TOP
    LDY TEXT_TOP+1
    STA HIGHTR
    STY HIGHTR+1
    ADC COUNT
    BCC NODEL_ADD_HEADER
    INY
NODEL_ADD_HEADER:
    CLC
    ADC #4
    BCC NODEL_CHECK_ROOM
    INY
NODEL_CHECK_ROOM:
    STA HIGHDS
    STY HIGHDS+1
    CPY MAX_MEM_0+1
    BCC NODEL_OPEN_GAP
    BNE NODEL_NO_ROOM
    CMP MAX_MEM_0
    BCC NODEL_OPEN_GAP
NODEL_NO_ROOM:
    JMP OMERR
NODEL_OPEN_GAP:
    STA TEXT_TOP
    STY TEXT_TOP+1
    SEC
    LDA HIGHTR
    SBC LOWTR
    STA INDEX
    TAY
    LDA HIGHTR+1
    SBC LOWTR+1
    TAX
    INX
    TYA
    BEQ NODEL_MOVE_PAGE
    LDA HIGHTR
    SEC
    SBC INDEX
    STA HIGHTR
    BCS NODEL_ADJUST_DEST
    DEC HIGHTR+1
    SEC
NODEL_ADJUST_DEST:
    LDA HIGHDS
    SBC INDEX
    STA HIGHDS
    BCS NODEL_MOVE_NEXT
    DEC HIGHDS+1
    BCC NODEL_MOVE_NEXT
NODEL_MOVE_BYTE:
    JSR INDHTR
    STA (HIGHDS),Y
NODEL_MOVE_NEXT:
    DEY
    BNE NODEL_MOVE_BYTE
    JSR INDHTR
    STA (HIGHDS),Y
NODEL_MOVE_PAGE:
    DEC HIGHTR+1
    DEC HIGHDS+1
    DEX
    BNE NODEL_MOVE_NEXT
    LDY #0
    LDA #1
    STA (LOWTR),Y
    INY
    STA (LOWTR),Y
    INY
    LDA LINNUM
    STA (LOWTR),Y
    LDA LINNUM+1
    INY
    STA (LOWTR),Y
    CLC
    LDA LOWTR
    ADC #4
    STA LOWTR
    BCC NODEL_COPY_TEXT
    INC LOWTR+1
NODEL_COPY_TEXT:
    LDY COUNT
    DEY
NODEL_COPY_LOOP:
    LDA (TXTPTR),Y
    STA (LOWTR),Y
    DEY
    CPY #$FF
    BNE NODEL_COPY_LOOP
    JSR LNKPRG
    JSR STXTPT
    LDA AUTINC
    ORA AUTINC+1
    BEQ GOMAIN
    LDA LINNUM
    CLC
    ADC AUTINC
    STA FACHO+1
    LDA LINNUM+1
    ADC AUTINC+1
    BCS GOMAIN
    CMP #$FA
    BCS GOMAIN
    STA FACHO
    LDX #$90
    SEC
    JSR FLOATC
    JSR FOUT
    LDX #0

;; Copies the AUTO line number digits into the keyboard buffer.
ALINE1:
    LDA $101,X
    BEQ ALINE2
    STA _KEYD,X
    INX
    BNE ALINE1
ALINE2:
    LDA #29
    STA _KEYD,X
    INX
    STX _NDX

;; Back to MAIN.
GOMAIN:
    JMP MAIN

;; Rebuilds the link field of every program line in bank 0 by scanning each line for its terminating 0, and stops at
;; the closing double-zero link; it does not set TEXT_TOP (callers use FIXLNK for that).
LNKPRG:
    LDA TXTTAB
    LDY TXTTAB+1
    STA INDEX
    STY INDEX+1
    CLC

;; Relinks lines from the one at INDEX onward.
CHEAD:
    LDY #0
    JSR INDIN1
    BNE CHEAD_FIND_END
    INY
    JSR INDIN1
    BEQ LNKRTS
CHEAD_FIND_END:
    LDY #4
CHEAD_SCAN:
    INY
    JSR INDIN1
    BNE CHEAD_SCAN
    INY
    TYA
    ADC INDEX
    TAX
    LDY #0
    STA (INDEX),Y
    TYA
    ADC INDEX+1
    INY
    STA (INDEX),Y
    STX INDEX
    STA INDEX+1
    BCC CHEAD

;; Sets TEXT_TOP to INDEX + 2 (just past the end link). Also used when GRAPHIC moves the program.
;; In: INDEX = address of the end link
FIXLNK:
    CLC
    LDA INDEX
    LDY INDEX+1
    ADC #2
    BCC *+3
    INY
    STA TEXT_TOP
    STY TEXT_TOP+1

;; Returns from LNKPRG.
LNKRTS:
    RTS

;; Reads a line from the input channel into BUF until RETURN and terminates it with 0. More than 160 characters gives
;; STRING TOO LONG.
;; Out: X, Y = BUF-1 ($01FF, low and high)
INLIN:
    LDX #0
INLIN_NEXT_CHAR:
    JSR INCHR
    CMP #CR
    BNE INLIN_STORE
    JMP FININL
INLIN_STORE:
    STA BUF,X
    INX
    CPX #BUFLEN
    BCC INLIN_NEXT_CHAR
    JMP ERRLEN

;; Searches the run-time stack, from the top towards STKBOT, for an entry of the given type (FOR, GOSUB or DO). For
;; FOR it only looks at consecutive FOR entries, matching the variable in FORPNT or any FOR when FORPNT high is $FF
;; (NEXT without a variable).
;; In: A = token, FORPNT = FOR variable
;; Out: zero = set if found, FNDPNT = entry address
SEARCH:
    STA SRCHTK
    JSR MOVTOS
SRCH05:
    LDA FNDPNT
    CMP #<STKBOT
    BNE SRCH10
    LDA FNDPNT+1
    CMP #>STKBOT
    BEQ SRCH98
SRCH10:
    STA SW_ROM_RAM0
    LDY #0
    LDA SRCHTK
    CMP #FORTK
    BNE SRCH20
    CMP (FNDPNT),Y
    BNE SRCH99
    LDY #2
    LDA FORPNT+1
    CMP #$FF
    BEQ SRCH99
    CMP (FNDPNT),Y
    BNE SRCH15
    DEY
    LDA FORPNT
    CMP (FNDPNT),Y
    BEQ SRCH99
SRCH15:
    LDX #LENFOR
    BNE SRCH30
SRCH20:
    LDA (FNDPNT),Y
    CMP SRCHTK
    BEQ SRCH99
    LDX #LENFOR
    CMP #FORTK
    BEQ SRCH30
    LDX #5
SRCH30:
    TXA
    CLC
    ADC FNDPNT
    STA FNDPNT
    BCC SRCH05
    INC FNDPNT+1
    BNE SRCH05

;; Bottom of the stack reached: not found.
SRCH98:
    LDY #1
SRCH99:
    RTS

;; Reserves A bytes on the run-time stack by lowering TOS; OUT OF MEMORY if it would go below $0800.
;; In: A = byte count
;; Out: TOS = new top
;; Keeps: X
GETSTK:
    EOR #$FF
    SEC
    ADC TOS
    STA TOS
    LDY TOS+1
    BCS GETSTK_CHECK
    DEY
GETSTK_CHECK:
    STY TOS+1
    CPY #>STKTOP
    BCC GOMERR
    BNE GETSTK_DONE
    CMP TOS
    BCC GOMERR
GETSTK_DONE:
    RTS

;; Checks that the address A/Y is below FRETOP; if not it runs a garbage collection (saving HIGHDS through HIGHDS+8)
;; and tries once more, then gives OUT OF MEMORY. A and Y come back unchanged.
;; In: A = address low, Y = address high
REASON:
    CPY FRETOP+1
    BCC REASON_DONE
    BNE REASON_COLLECT
    CMP FRETOP
    BCC REASON_DONE
REASON_COLLECT:
    PHA
    LDX #9
    TYA
REASON_SAVE_HIGHDS:
    PHA
    LDA HIGHDS-1,X
    DEX
    BPL REASON_SAVE_HIGHDS
    JSR GARBA2
    LDX #$F7
REASON_RESTORE_HIGHDS:
    PLA
    STA HIGHDS+9,X
    INX
    BMI REASON_RESTORE_HIGHDS
    PLA
    TAY
    PLA
    CPY FRETOP+1
    BCC REASON_DONE
    BNE GOMERR
    CMP FRETOP
    BCS GOMERR
REASON_DONE:
    RTS

;; OUT OF MEMORY, shared by GETSTK and REASON.
GOMERR:
    JMP OMERR

;; Copies TOS to FNDPNT.
;; Keeps: X, Y
MOVTOS:
    LDA TOS
    STA FNDPNT
    LDA TOS+1
    STA FNDPNT+1
    RTS

;; Copies FNDPNT to TOS, popping everything above a found entry.
;; Keeps: X, Y
MOVFND:
    LDA FNDPNT
    STA TOS
    LDA FNDPNT+1
    STA TOS+1
    RTS

;; Releases Y bytes from the run-time stack by raising TOS.
;; In: Y = byte count
;; Keeps: X, Y
RLSSTK:
    TYA
    CLC
    ADC TOS
    STA TOS
    BCC RLSSTK_DONE
    INC TOS+1
RLSSTK_DONE:
    RTS

;; Searches the program for line LINNUM from the start.
;; In: LINNUM = line number
;; Out: carry = set if found, LOWTR = address of that line, or of the first higher line or the end link when not found
FNDLIN:
    LDA TXTTAB
    LDX TXTTAB+1

;; FNDLIN starting from the line at A/X.
;; In: A = address low, X = address high, LINNUM = line number
;; On exit: As FNDLIN.
FNDLNC:
    LDY #1
    STA LOWTR
    STX LOWTR+1
    JSR INDLOW
    BEQ FLINRT
    INY
    INY
    JSR INDLOW
    STA SYNTMP
    LDA LINNUM+1
    CMP SYNTMP
    BCC FLNRTS
    BEQ FNDLNC_CHECK_LOW
    DEY
    BNE AFFRTS
FNDLNC_CHECK_LOW:
    DEY
    JSR INDLOW
    STA SYNTMP
    LDA LINNUM
    CMP SYNTMP
    BCC FLNRTS
    BEQ FLNRTS
AFFRTS:
    DEY
    JSR INDLOW
    TAX
    DEY
    JSR INDLOW
    BCS FNDLNC

;; Not found: clear carry.
FLINRT:
    CLC
FLNRTS:
    RTS

;; Reads a decimal line number from the text into LINNUM, stopping at the first non-digit. A number of 64000 or more
;; gives SYNTAX ERROR.
;; In: A = current character, carry = clear if it is a digit (as CHRGET leaves it)
;; Out: LINNUM = number (0 if none), ENDCHR = nonzero if any digit was read, A = character after the number
LINGET:
    LDX #0
    STX ENDCHR
    STX LINNUM
    STX LINNUM+1
LINGET_NEXT_DIGIT:
    BCS LINGET_DONE
    INC ENDCHR
    SBC #$2F
    STA CHARAC
    LDA LINNUM+1
    STA INDEX
    CMP #25
    BCC LINGET_TIMES_TEN
    JMP SNERR
LINGET_TIMES_TEN:
    LDA LINNUM
    ASL
    ROL INDEX
    ASL
    ROL INDEX
    ADC LINNUM
    STA LINNUM
    LDA INDEX
    ADC LINNUM+1
    STA LINNUM+1
    ASL LINNUM
    ROL LINNUM+1
    LDA LINNUM
    ADC CHARAC
    STA LINNUM
    BCC LINGET_GET_CHAR
    INC LINNUM+1
LINGET_GET_CHAR:
    JSR CHRGET
    JMP LINGET_NEXT_DIGIT
LINGET_DONE:
    RTS
