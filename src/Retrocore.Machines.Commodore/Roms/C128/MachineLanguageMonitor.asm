;; COMMODORE 128 MONITOR ($B000-$BFFF)
;;
;; The machine language monitor, the last 4K of 318019 (BASIC 7.0's upper chip, at $8000-$BFFF), entered by the
;; MONITOR command, by RUN/STOP held at reset, or by a BRK. It shows and changes memory and the registers, assembles
;; and disassembles, compares, copies, fills and searches memory, converts numbers between bases, loads and saves,
;; and sends disk commands. An address has five hex digits, the first the bank, so a range can cross banks; a number
;; can also be given in decimal (+), octal (&) or binary (%). It reads and writes the banks' memory through the
;; kernal's INDFET, INDSTA and INDCMP, and works in T0 to T2 ($60-$68).
;;
;; REVISION picks the chip: 2 (318019-02) or 4 (318019-04). The monitor is the same in both; -04 adds a copyright
;; notice and different last bytes in the unused space at the end.
;;
;; Names follow Mapping the Commodore 128's (M128), which gives Commodore's names for the monitor's routines and
;; variables, and the Programmer's Reference Guide's (C128PRG) for the kernal's. The rest are our own, named after
;; what the code does.
;;
;; Maintained by hand. C128RomSourceTests check that each revision assembles byte-identically to its chip.

.cpu Mos6502

.ifndef REVISION
REVISION = 4
.endif
.assert REVISION = 2 || REVISION = 4, "REVISION is 2 or 4."

; The monitor's variables: the registers JMPFAR and JSRFAR load and save, in page 0.
;; The bank for G and J, and the one a BRK left.
BANK = $02
;; The PC for G and J, high byte first.
PC = $03
S_REG = $05
A_REG = $06
X_REG = $07
Y_REG = $08
;; The stack pointer when the monitor was entered, which G restores.
STKPTR = $09

; The monitor's work space in page 0.
;; A number read (CVTPARAM): 3 bytes, low first, the third the bank. So also each command's value: a count (M's
;; lines, D's bytes), a destination (C's and T's), a byte (F's fill, H's pattern) or @'s device.
T0 = $60
;; A count: a range's bytes less one. Also scratch: ASSMBLE's pattern length (the packed mnemonic and the
;; operand; the format in T1+1), PRNTMN's packed mnemonic, and the @ command's word count.
T1 = $63
;; The working pointer: address and bank.
T2 = $66
;; The index of the next character in BUF.
MTXTPTR = $7A
;; Where ASSMBLE's pattern match has reached in XPORM.
PTR2 = $9F

; The kernal's variables the monitor uses.
STATUS = $90
;; The kernal's load or verify flag, which the monitor also uses for its own: the L, S or V letter, the copy flag,
;; and the search pattern's length.
VERCK = $93
FNLEN = $B7
SA = $B9
FA = $BA
FNADR = $BB
BA = $C6
FNBANK = $C7
;; The keyboard buffer's count.
NDX = $D0
;; Bit 7 set while the 80-column screen is in use.
MODE = $D7
;; The input buffer, which BASIC shares.
BUF = $0200
;; INDSTA's and INDCMP's pointer: the page 0 address of the address.
STAVEC = $02B9
CMPVEC = $02C8
;; The monitor's command vector: points at JIMONRTN, or at a program's own commands. M128's table calls it
;; IEXMON.
;; Also: IMON (M128)
IEXMON = $032E
;; The keyboard buffer.
KEYBUF = $034A
;; BASIC's restart vector, which X jumps through.
SYSTEM_VECTOR = $0A00

; The monitor's work space at $0A80.
;; The file name for L, S and V.
FNBUFF = $0A80
;; The search pattern for H.
HBUFF = $0A80
;; The number conversions' work: a BCD value, 4 bytes high first, then a power of 2 (HEXDEC). Also ASSMBLE's
;; pattern: the packed mnemonic, then the operand's characters.
;; Also: ASMBUF (M128)
XPORM = $0AA0
;; The decoded instruction's format (INDCTBL).
FORMAT = $0AAA
;; The decoded instruction's operand length, 0 to 2.
LENGTH = $0AAB
;; The mnemonic ASSMBLE reads, 3 characters.
MSAL = $0AAC
;; A saved X. Also SUBT0's amount.
SXREG = $0AAF
;; The opcode ASSMBLE is trying.
OPCODE = $0AB1
;; MINDFET's, MINDSTA's and MINDCMP's saved X.
XSAVE = $0AB2
;; $80 while a copy runs from the end.
DIRECTION = $0AB3
;; CVTPARAM's digits; PNTDIGITS's printed digits.
COUNT = $0AB4
NUMBER = $0AB5                      ; the digit CVTPARAM is adding
SHIFT = $0AB6                       ; bits per digit, then the base; PNTDIGITS's bits per digit less 1
;; A range's end; CVTPARAM's copy of the value for a decimal digit.
TEMPS = $0AB7

; The hardware and the kernal's jump table.
MMU_CR = $FF00
SETBNK = $FF68
JSRFAR = $FF6E
JMPFAR = $FF71
INDFET = $FF74
INDSTA = $FF77
INDCMP = $FF7A
;; Prints the text after the call, to a zero.
PRIMM = $FF7D
SETMSG = $FF90
SETLFS = $FFBA
SETNAM = $FFBD
OPEN = $FFC0
CLOSE = $FFC3
CHKIN = $FFC6
CKOUT = $FFC9
CLRCH = $FFCC
BASIN = $FFCF
BSOUT = $FFD2
LOAD = $FFD5
SAVE = $FFD8
STOP = $FFE1

.org $B000

;; The monitor's jump table. JMOMNIT: the cold start (the BASIC MONITOR command, or RUN/STOP held at reset).
JMOMNIT:
    JMP MOMNIT
;; The break entry: the kernal's RESTOR points CBINV here, so a BRK enters the monitor.
JMONBRK:
    JMP MONBRK
;; Where IEXMON points: returns into MONMAIN to look up the command.
JIMONRTN:
    JMP FIND_COMMAND
;; Enters at a BRK: prints BREAK and a bell, then takes the bank, Y, X, A, SR and PC the kernal's IRQ entry
;; left on the stack into BANK to Y_REG.
MONBRK:
    JSR PRIMM
    .byte $0D, "BREAK", $07, 0
    PLA
    STA BANK
    LDX #$05
PULL_REGISTERS:
    PLA
    STA PC,X
    DEX
    BPL PULL_REGISTERS
    BMI MONITOR_ENTERED
;; The cold start: the system map, the registers zeroed, PC = $B000 in bank 15, and MONITOR printed.
MOMNIT:
    LDA #$00
    STA MMU_CR
    STA A_REG
    STA X_REG
    STA Y_REG
    STA S_REG
    LDA #$00
    LDY #$B0
    STA PC+1
    STY PC
    LDA #$0F
    STA BANK
    JSR PRIMM
    .byte $0D, "MONITOR", 0
;; Both entries: keeps the stack pointer in STKPTR, turns on the kernal's messages, enables interrupts,
;; and shows the registers.
MONITOR_ENTERED:
    CLD
    TSX
    STX STKPTR
    LDA #$C0
    JSR SETMSG
    CLI
;; The R command: prints the register heading, then "; " and the bank and PC, SR, A, X, Y and SP, so the line
;; can be edited and entered as a ; command.
SHOWREG:
    JSR PRIMM
    .byte $0D, "    PC  SR AC XR YR SP", $0D, "; ", $1B, "Q", 0
    LDA BANK
    JSR CVTBYT
    TXA
    JSR BSOUT
    LDA PC
    JSR PRNTBYT
    LDY #$02
SHOW_NEXT_REGISTER:
    LDA BANK,Y
    JSR PRINT_BYTE
    INY
    CPY #$08
    BCC SHOW_NEXT_REGISTER
;; The main loop: reads a line into BUF, skips spaces, and jumps through IEXMON with the command's character
;; in A.
MONMAIN:
    JSR NEW_LINE
    LDX #$00
    STX MTXTPTR
READ_LINE:
    JSR BASIN
    STA BUF,X
    INX
    CPX #$A1
    BCS MONERR
    CMP #$0D
    BNE READ_LINE
    LDA #$00
    STA BUF-1,X
SKIP_SPACES:
    JSR GETCHR
    BEQ MONMAIN
    CMP #$20
    BEQ SKIP_SPACES
    JMP (IEXMON)
;; Looks command character A up in COMTBL. The first 15 run through EXECTBL with their parameter read
;; (EVALPARM's RTS goes to the command), $ + & % convert a number (NUMCVRT), and L, S and V go to MONLSV.
FIND_COMMAND:
    LDX #$15
NEXT_COMMAND:
    CMP COMTBL,X
    BEQ COMMAND_FOUND
    DEX
    BPL NEXT_COMMAND
;; Prints a question mark after the line (cursor right, ?) and starts again.
MONERR:
    JSR PRIMM
    .byte $1D, "?", 0
    JMP MONMAIN
COMMAND_FOUND:
    CPX #$13
    BCS LOAD_SAVE_VERIFY
    CPX #$0F
    BCS CONVERT_NUMBER
    TXA
    ASL A
    TAX
    LDA EXECTBL+1,X
    PHA
    LDA EXECTBL,X
    PHA
    JMP EVALPARM
LOAD_SAVE_VERIFY:
    STA VERCK
    JMP MONLSV
CONVERT_NUMBER:
    JMP NUMCVRT
;; The X command: returns to BASIC through SYSTEM_VECTOR.
EXITMON:
    JMP (SYSTEM_VECTOR)
;; The commands MONMAIN knows: the first 15 run through EXECTBL, then $ + & % (number conversion, and the
;; bases CVTPARAM reads) and L S V.
COMTBL:
    .byte "ACDFGHJMRTX@.>;"
    .byte "$+&%"
    .byte "LSV"
;; The addresses, less 1 for the RTS that reaches them, of COMTBL's first 15 commands.
EXECTBL:
    .word ASSMBLE-1
    .word CMPXFR-1
    .word DISASSM-1
    .word FILLMEM-1
    .word GOTOLOC-1
    .word SEARCH-1
    .word JMPSUB-1
    .word SHOWMEM-1
    .word SHOWREG-1
    .word XFER-1
    .word EXITMON-1
    .word DISKCMD-1
    .word ASSMBLE-1
    .word CHNGMEM-1
    .word CHNGREG-1
;; Reads the byte at T2 + Y in bank T2+2 (INDFET).
;; Out: A = the byte
;; Keeps: X
MINDFET:
    STX XSAVE
    LDX T2+2
    LDA #T2
    SEI
    JSR INDFET
    CLI
    LDX XSAVE
    RTS
;; Writes A to T2 + Y in bank T2+2 (INDSTA).
;; Keeps: X
MINDSTA:
    STX XSAVE
    LDX #T2
    STX STAVEC
    LDX T2+2
    SEI
    JSR INDSTA
    CLI
    LDX XSAVE
    RTS
;; Compares A with the byte at T2 + Y in bank T2+2 (INDCMP).
;; Out: zero = set when equal
;; Keeps: X
MINDCMP:
    STX XSAVE
    LDX #T2
    STX CMPVEC
    LDX T2+2
    SEI
    JSR INDCMP
    CLI
    PHP
    LDX XSAVE
    PLP
    RTS
;; The M command: shows lines of 8 bytes (40 columns) or 16 (80) from the first address to the second, or
;; 12 lines from the first or from where the last command left T2.
SHOWMEM:
    BCS TWELVE_LINES
    JSR MOVEVAL
    JSR EVALPARM
    BCC SHOW_RANGE
TWELVE_LINES:
    LDA #$0B
    STA T0
    BNE SHOW_NEXT_LINE
SHOW_RANGE:
    JSR CALCCNT
    BCC SHOWMEM_ERROR
    LDX #$03
    BIT MODE
    BPL BYTES_TO_LINES
    INX
BYTES_TO_LINES:
    LSR T0+2
    ROR T0+1
    ROR T0
    DEX
    BNE BYTES_TO_LINES
SHOW_NEXT_LINE:
    JSR STOP
    BEQ SHOWMEM_DONE
    JSR SHOWLIN
    LDA #$08
    BIT MODE
    BPL NEXT_LINE_ADDRESS
    ASL A
NEXT_LINE_ADDRESS:
    JSR ADDPTR
    JSR DECT0
    BCS SHOW_NEXT_LINE
SHOWMEM_DONE:
    JMP MONMAIN
SHOWMEM_ERROR:
    JMP MONERR
;; The ; command: sets the bank and PC (CHNGADD), then SR, A, X, Y and SP in order from the values given.
CHNGREG:
    JSR CHNGADD
    LDY #$00
NEXT_REGISTER_VALUE:
    JSR EVALPARM
    BCS CHNGREG_DONE
    LDA T0
    STA S_REG,Y
    INY
    CPY #$05
    BCC NEXT_REGISTER_VALUE
CHNGREG_DONE:
    JMP MONMAIN
;; The > command: writes the values given, up to a line's 8 or 16, from the address given, then shows the
;; line again over the one entered.
CHNGMEM:
    BCS SHOW_CHANGED_LINE
    JSR MOVEVAL
    LDY #$00
NEXT_MEMORY_VALUE:
    JSR EVALPARM
    BCS SHOW_CHANGED_LINE
    LDA T0
    JSR MINDSTA
    INY
    BIT MODE
    BPL CHECK_8_VALUES
    CPY #$10
    BCC NEXT_MEMORY_VALUE
CHECK_8_VALUES:
    CPY #$08
    BCC NEXT_MEMORY_VALUE
SHOW_CHANGED_LINE:
    JSR PRIMM
    .byte $1B, "O", $91, 0
    JSR SHOWLIN
    JMP MONMAIN
;; The G command: sets the bank and PC if given, restores the stack pointer to STKPTR, and jumps there
;; with the registers (JMPFAR).
GOTOLOC:
    JSR CHNGADD
    LDX STKPTR
    TXS
    JMP JMPFAR
;; The J command: sets the bank and PC if given and calls there with the registers (JSRFAR), returning to
;; MONMAIN.
JMPSUB:
    JSR CHNGADD
    JSR JSRFAR
    JMP MONMAIN
;; Shows a line of memory from T2: >, the bank and address, 8 or 16 bytes in hex, then a colon and the same
;; bytes reversed as characters, with a period for a code below $20 or from $80 to $9F.
SHOWLIN:
    JSR NEW_LINE
    LDA #$3E
    JSR BSOUT
    JSR PRNTHEX
    LDY #$00
    BEQ SHOW_HEX_BYTE
NEXT_HEX_BYTE:
    JSR PRINT_SPACE
SHOW_HEX_BYTE:
    JSR MINDFET
    JSR PRNTBYT
    INY
    CPY #$08
    BIT MODE
    BPL CHECK_8_BYTES
    CPY #$10
CHECK_8_BYTES:
    BCC NEXT_HEX_BYTE
    JSR PRIMM
    .byte ":", $12, 0
    LDY #$00
NEXT_CHARACTER:
    JSR MINDFET
    PHA
    AND #$7F
    CMP #$20
    PLA
    BCS SHOW_CHARACTER
    LDA #$2E
SHOW_CHARACTER:
    JSR BSOUT
    INY
    BIT MODE
    BPL CHECK_8_CHARACTERS
    CPY #$10
    BCC NEXT_CHARACTER
CHECK_8_CHARACTERS:
    CPY #$08
    BCC NEXT_CHARACTER
    RTS
;; The C command (and T at XFER): compares, or copies and compares, the range from the first address to the
;; second with the memory at the third, showing each source address that differs. VERCK is $80 for a copy, which runs
;; from the end (DIRECTION $80) when the target is above the source.
CMPXFR:
    LDA #$00
    .byte $2C                       ; BIT abs: skips the LDA
XFER:
    LDA #$80
    STA VERCK
    LDA #$00
    STA DIRECTION
    JSR PREPPTR
    BCS CMPXFR_ERROR
    JSR EVALPARM
    BCC CHECK_DIRECTION
CMPXFR_ERROR:
    JMP MONERR
CHECK_DIRECTION:
    BIT VERCK
    BPL START_COMPARE
    SEC
    LDA T2
    SBC T0
    LDA T2+1
    SBC T0+1
    BCS START_COMPARE
    LDA T1
    ADC T0
    STA T0
    LDA T1+1
    ADC T0+1
    STA T0+1
    LDA T1+2
    ADC T0+2
    STA T0+2
    LDX #$02
COPY_END_POINTER:
    LDA TEMPS,X
    STA T2,X
    DEX
    BPL COPY_END_POINTER
    LDA #$80
    STA DIRECTION
START_COMPARE:
    JSR NEW_LINE
    LDY #$00
COMPARE_NEXT:
    JSR STOP
    BEQ CMPXFR_DONE
    JSR MINDFET
    LDX #T0
    STX STAVEC
    STX CMPVEC
    LDX T0+2
    SEI
    BIT VERCK
    BPL COMPARE_BYTE
    JSR INDSTA
COMPARE_BYTE:
    LDX T0+2
    JSR INDCMP
    CLI
    BEQ NEXT_TARGET
    JSR PRNTHEX
    JSR PRINT_SPACE
    JSR PRINT_SPACE
NEXT_TARGET:
    BIT DIRECTION
    BMI MOVE_BACKWARD
    INC T0
    BNE MOVE_FORWARD
    INC T0+1
    BNE MOVE_FORWARD
    JMP MONERR
MOVE_BACKWARD:
    JSR DECT0
    JSR DECPTR
    JMP COUNT_BYTE
MOVE_FORWARD:
    JSR INCPTR
COUNT_BYTE:
    JSR DECCNT
    BCS COMPARE_NEXT
CMPXFR_DONE:
    JMP MONMAIN
;; The H command: finds a pattern of up to 32 bytes, given as values or, after an apostrophe, as text, in
;; the range, and shows each address where it starts.
SEARCH:
    JSR PREPPTR
    BCS SEARCH_ERROR
    LDY #$00
    JSR GETCHR
    CMP #$27
    BNE READ_VALUE_PATTERN
    JSR GETCHR
    CMP #$00
    BEQ SEARCH_ERROR
COPY_TEXT_PATTERN:
    STA HBUFF,Y
    INY
    JSR GETCHR
    BEQ START_SEARCH
    CPY #$20
    BNE COPY_TEXT_PATTERN
    BEQ START_SEARCH
READ_VALUE_PATTERN:
    STY $0100                       ; clears $0100 (read nowhere in the monitor)
    JSR GETPARM
STORE_PATTERN_VALUE:
    LDA T0
    STA HBUFF,Y
    INY
    JSR EVALPARM
    BCS START_SEARCH
    CPY #$20
    BNE STORE_PATTERN_VALUE
START_SEARCH:
    STY VERCK
    JSR NEW_LINE
SEARCH_NEXT:
    LDY #$00
COMPARE_PATTERN:
    JSR MINDFET
    CMP HBUFF,Y
    BNE SEARCH_ADVANCE
    INY
    CPY VERCK
    BNE COMPARE_PATTERN
    JSR PRNTHEX
    JSR PRINT_SPACE
    JSR PRINT_SPACE
SEARCH_ADVANCE:
    JSR STOP
    BEQ SEARCH_DONE
    JSR INCPTR
    JSR DECCNT
    BCS SEARCH_NEXT
SEARCH_DONE:
    JMP MONMAIN
SEARCH_ERROR:
    JMP MONERR
;; The L, S and V commands (VERCK holds the letter): sets device 1, secondary address 1 and bank 0, copies
;; a quoted name to FNBUFF, then takes the device, the start and, for S, the end. A load or verify without a
;; start is not relocated; with one it loads there (secondary address 0).
MONLSV:
    LDY #$01
    STY FA
    STY SA
    DEY
    STY BA
    STY FNLEN
    STY FNBANK
    STY STATUS
    LDA #$0A
    STA FNADR+1
    LDA #<FNBUFF
    STA FNADR
FIND_NAME:
    JSR GETCHR
    BEQ MONLOAD
    CMP #$20
    BEQ FIND_NAME
    CMP #$22
    BNE MONLSV_ERROR
    LDX MTXTPTR
COPY_NAME:
    LDA BUF,X
    BEQ MONLOAD
    INX
    CMP #$22
    BEQ NAME_COPIED
    STA (FNADR),Y
    INC FNLEN
    INY
    CPY #$11
    BCC COPY_NAME
MONLSV_ERROR:
    JMP MONERR
NAME_COPIED:
    STX MTXTPTR
    JSR GETCHR
    BEQ MONLOAD
    JSR EVALPARM
    BCS MONLOAD
    LDA T0
    STA FA
    JSR EVALPARM
    BCS MONLOAD
    JSR MOVEVAL
    STA BA
    JSR EVALPARM
    BCS LOAD_AT_ADDRESS
    JSR NEW_LINE
    LDX T0
    LDY T0+1
    LDA VERCK
    CMP #$53
    BNE MONLSV_ERROR
;; Saves from T2 to the end address in X (low) and Y (high) (SAVE), with secondary address 0.
MONSAVE:
    LDA #$00
    STA SA
    LDA #T2
    JSR SAVE
MONLSV_DONE:
    JMP MONMAIN
;; Loads (L) or verifies (V) with LOAD, printing ERROR when a verify fails (a failed load goes to MONERR).
MONLOAD:
    LDA VERCK
    CMP #$56
    BEQ DO_LOAD
    CMP #$4C
    BNE MONLSV_ERROR
    LDA #$00
DO_LOAD:
    JSR LOAD
    LDA STATUS
    AND #$10
    BEQ MONLSV_DONE
    LDA VERCK
    BEQ MONLSV_ERROR
    JSR PRIMM
    .byte " ERROR", 0
    JMP MONMAIN
LOAD_AT_ADDRESS:
    LDX T2
    LDY T2+1
    LDA #$00
    STA SA
    BEQ MONLOAD
;; The F command: fills the range, in one bank, with the value given.
FILLMEM:
    JSR PREPPTR
    BCS FILLMEM_ERROR
    LDA T2+2
    CMP TEMPS+2
    BNE FILLMEM_ERROR
    JSR EVALPARM
    BCS FILLMEM_ERROR
    LDY #$00
FILL_NEXT:
    LDA T0
    JSR MINDSTA
    JSR STOP
    BEQ FILLMEM_DONE
    JSR INCPTR
    JSR DECCNT
    BCS FILL_NEXT
FILLMEM_DONE:
    JMP MONMAIN
FILLMEM_ERROR:
    JMP MONERR
;; The A command, and the period: assembles the instruction after the address. It packs the mnemonic into
;; XPORM (5 bits a letter, less $3F), builds the operand's pattern in XPORM+2 on (a number becomes $ and two or
;; four zeros), then tries every opcode until one disassembles to the same pattern. It stores the instruction,
;; shows it disassembled, and puts "A " and the next address in the keyboard buffer.
ASSMBLE:
    BCS ASSMBLE_ERROR
    JSR MOVEVAL
START_MNEMONIC:
    LDX #$00
    STX XPORM+1
    STX COUNT
READ_MNEMONIC:
    JSR GETCHR
    BNE STORE_MNEMONIC_CHAR
    CPX #$00
    BNE STORE_MNEMONIC_CHAR
    JMP MONMAIN
STORE_MNEMONIC_CHAR:
    CMP #$20
    BEQ START_MNEMONIC
    STA MSAL,X
    INX
    CPX #$03
    BNE READ_MNEMONIC
PACK_MNEMONIC:
    DEX
    BMI READ_OPERAND
    LDA MSAL,X
    SEC
    SBC #$3F
    LDY #$05
PACK_BITS:
    LSR A
    ROR XPORM+1
    ROR XPORM
    DEY
    BNE PACK_BITS
    BEQ PACK_MNEMONIC
ASSMBLE_ERROR:
    JMP MONERR
READ_OPERAND:
    LDX #$02
NEXT_OPERAND_PART:
    LDA COUNT
    BNE COPY_OPERAND_CHAR
    JSR CVTPARAM
    BEQ OPERAND_READ
    BCS ASSMBLE_ERROR
    LDA #$24
    STA XPORM,X
    INX
    LDA T0+2
    BNE ASSMBLE_ERROR
    LDY #$04
    LDA SHIFT
    CMP #$08
    BCC CHECK_WIDTH
    CPY COUNT
    BEQ DUMMY_ZEROS
CHECK_WIDTH:
    LDA T0+1
    BNE DUMMY_ZEROS
    LDY #$02
DUMMY_ZEROS:
    LDA #$30
STORE_ZERO:
    STA XPORM,X
    INX
    DEY
    BNE STORE_ZERO
OPERAND_READ:
    DEC MTXTPTR
COPY_OPERAND_CHAR:
    JSR GETCHR
    BEQ FIND_OPCODE
    CMP #$20
    BEQ NEXT_OPERAND_PART
    STA XPORM,X
    INX
    CPX #$0A
    BCC NEXT_OPERAND_PART
    BCS ASSMBLE_ERROR
FIND_OPCODE:
    STX T1
    LDX #$00
    STX OPCODE
TRY_OPCODE:
    LDX #$00
    STX PTR2
    LDA OPCODE
    JSR CALCMN
    LDX FORMAT
    STX T1+1
    TAX
    LDA MNEMTBR,X
    JSR MATCH_CHAR
    LDA MNEMTBL,X
    JSR MATCH_CHAR
    LDX #$06
MATCH_MODE:
    CPX #$03
    BNE MATCH_MODE_CHARS
    LDY LENGTH
    BEQ MATCH_MODE_CHARS
MATCH_ZEROS:
    LDA FORMAT
    CMP #$E8
    LDA #$30
    BCS MATCH_BRANCH
    JSR MATCH_TWO
    DEY
    BNE MATCH_ZEROS
MATCH_MODE_CHARS:
    ASL FORMAT
    BCC NEXT_MODE_POSITION
    LDA MODETBL-1,X
    JSR MATCH_CHAR
    LDA MODETBL2-1,X
    BEQ NEXT_MODE_POSITION
    JSR MATCH_CHAR
NEXT_MODE_POSITION:
    DEX
    BNE MATCH_MODE
    BEQ CHECK_PATTERN_LENGTH
MATCH_BRANCH:
    JSR MATCH_TWO
    JSR MATCH_TWO
CHECK_PATTERN_LENGTH:
    LDA T1
    CMP PTR2
    BEQ STORE_INSTRUCTION
    JMP NEXT_OPCODE
STORE_INSTRUCTION:
    LDY LENGTH
    BEQ STORE_OPCODE
    LDA T1+1
    CMP #$9D
    BNE STORE_OPERAND
    LDA T0
    SBC T2
    TAX
    LDA T0+1
    SBC T2+1
    BCC BRANCH_BACKWARD
    BNE ASSMBLE_FAILED
    CPX #$82
    BCS ASSMBLE_FAILED
    BCC STORE_OFFSET
BRANCH_BACKWARD:
    TAY
    INY
    BNE ASSMBLE_FAILED
    CPX #$82
    BCC ASSMBLE_FAILED
STORE_OFFSET:
    DEX
    DEX
    TXA
    LDY LENGTH
    BNE STORE_BYTE
STORE_OPERAND:
    LDA T0-1,Y
STORE_BYTE:
    JSR MINDSTA
    DEY
    BNE STORE_OPERAND
STORE_OPCODE:
    LDA OPCODE
    JSR MINDSTA
    JSR LINE_START
    JSR PRIMM
    .byte "A ", $1B, "Q", 0
    JSR SHOW_INSTRUCTION
    INC LENGTH
    LDA LENGTH
    JSR ADDPTR
    LDA #$41
    STA KEYBUF
    LDA #$20
    STA KEYBUF+1
    STA KEYBUF+7
    LDA T2+2
    JSR CVTBYT
    STX KEYBUF+2
    LDA T2+1
    JSR CVTBYT
    STA KEYBUF+3
    STX KEYBUF+4
    LDA T2
    JSR CVTBYT
    STA KEYBUF+5
    STX KEYBUF+6
    LDA #$08
    STA NDX
    JMP MONMAIN
ASSMBLE_FAILED:
    JMP MONERR
;; Matches A twice against the pattern (MATCH_CHAR).
MATCH_TWO:
    JSR MATCH_CHAR
;; Matches A against the pattern's next character at PTR2; on a mismatch, drops the caller and tries the
;; next opcode (NEXT_OPCODE).
MATCH_CHAR:
    STX SXREG
    LDX PTR2
    CMP XPORM,X
    BEQ CHAR_MATCHED
    PLA
    PLA
NEXT_OPCODE:
    INC OPCODE
    BEQ ASSMBLE_FAILED
    JMP TRY_OPCODE
CHAR_MATCHED:
    INC PTR2
    LDX SXREG
    RTS
;; The D command: disassembles from the first address to the second, or else the instructions that start in the
;; 21 bytes from the first address or from T2.
DISASSM:
    BCS DEFAULT_COUNT
    JSR MOVEVAL
    JSR EVALPARM
    BCC DISASSEMBLE_RANGE
DEFAULT_COUNT:
    LDA #$14
    STA T0
    BNE DISASSEMBLE_NEXT
DISASSEMBLE_RANGE:
    JSR CALCCNT
    BCC DISASSM_ERROR
DISASSEMBLE_NEXT:
    JSR PRIMM
    .byte $0D, $1B, "Q", 0
    JSR STOP
    BEQ DISASSM_DONE
    JSR DISASM1
    INC LENGTH
    LDA LENGTH
    JSR ADDPTR
    LDA LENGTH
    JSR SUBT0
    BCS DISASSEMBLE_NEXT
DISASSM_DONE:
    JMP MONMAIN
DISASSM_ERROR:
    JMP MONERR
;; Shows the instruction at T2: a period, the address, the bytes, the mnemonic and the operand, a branch's as
;; its target.
;; Out: LENGTH = the operand's length
DISASM1:
    LDA #$2E
    JSR BSOUT
    JSR PRINT_SPACE
;; As DISASM1, without the period.
SHOW_INSTRUCTION:
    JSR PRNTHEX
    JSR PRINT_SPACE
    LDY #$00
    JSR MINDFET
    JSR CALCMN
    PHA
    LDX LENGTH
    INX
NEXT_INSTRUCTION_BYTE:
    DEX
    BPL SHOW_INSTRUCTION_BYTE
    JSR PRIMM
    .byte "   ", 0
    JMP COUNT_INSTRUCTION_BYTE
SHOW_INSTRUCTION_BYTE:
    JSR MINDFET
    JSR PRINT_BYTE
COUNT_INSTRUCTION_BYTE:
    INY
    CPY #$03
    BCC NEXT_INSTRUCTION_BYTE
    PLA
    LDX #$03
    JSR PRNTMN
    LDX #$06
SHOW_MODE:
    CPX #$03
    BNE SHOW_MODE_CHARS
    LDY LENGTH
    BEQ SHOW_MODE_CHARS
SHOW_OPERAND:
    LDA FORMAT
    CMP #$E8
    PHP
    JSR MINDFET
    PLP
    BCS SHOW_BRANCH_TARGET
    JSR PRNTBYT
    DEY
    BNE SHOW_OPERAND
SHOW_MODE_CHARS:
    ASL FORMAT
    BCC NEXT_MODE_CHAR
    LDA MODETBL-1,X
    JSR BSOUT
    LDA MODETBL2-1,X
    BEQ NEXT_MODE_CHAR
    JSR BSOUT
NEXT_MODE_CHAR:
    DEX
    BNE SHOW_MODE
    RTS
SHOW_BRANCH_TARGET:
    JSR BRANCH_TARGET
    CLC
    ADC #$01
    BNE PRINT_TARGET
    INX
PRINT_TARGET:
    JMP PRINT_WORD
;; Adds branch offset A, sign-extended, and the carry to T2's address.
;; Out: A = the low byte; X = the high byte
BRANCH_TARGET:
    LDX T2+1
    TAY
    BPL ADD_OFFSET
    DEX
ADD_OFFSET:
    ADC T2
    BCC BRANCH_TARGET_DONE
    INX
BRANCH_TARGET_DONE:
    RTS
;; Decodes opcode A: its mode from OPCDTBL and INDCTBL, and its mnemonic's place in MNEMTBL. An opcode
;; with no instruction gets mode 0, one byte (NO_INSTRUCTION).
;; Out: A = the mnemonic's index; FORMAT = the mode's flags; LENGTH = the operand's length, 0 to 2
CALCMN:
    TAY
    LSR A
    BCC LOOK_UP_MODE
    LSR A
    BCS NO_INSTRUCTION
    CMP #$22
    BEQ NO_INSTRUCTION
    AND #$07
    ORA #$80
LOOK_UP_MODE:
    LSR A
    TAX
    LDA OPCDTBL,X
    BCS MODE_FOUND
    LSR A
    LSR A
    LSR A
    LSR A
MODE_FOUND:
    AND #$0F
    BNE SET_FORMAT
NO_INSTRUCTION:
    LDY #$80
    LDA #$00
SET_FORMAT:
    TAX
    LDA INDCTBL,X
    STA FORMAT
    AND #$03
    STA LENGTH
    TYA
    AND #$8F
    TAX
    TYA
    LDY #$03
    CPX #$8A
    BEQ COUNT_INDEX_BIT
NEXT_INDEX_BIT:
    LSR A
    BCC COUNT_INDEX_BIT
    LSR A
SHIFT_INDEX:
    LSR A
    ORA #$20
    DEY
    BNE SHIFT_INDEX
    INY
COUNT_INDEX_BIT:
    DEY
    BNE NEXT_INDEX_BIT
    RTS
;; Unpacks mnemonic A from MNEMTBL and prints its X letters (3) and a space.
PRNTMN:
    TAY
    LDA MNEMTBL,Y
    STA T1
    LDA MNEMTBR,Y
    STA T1+1
NEXT_LETTER:
    LDA #$00
    LDY #$05
UNPACK_LETTER:
    ASL T1+1
    ROL T1
    ROL A
    DEY
    BNE UNPACK_LETTER
    ADC #$3F
    JSR BSOUT
    DEX
    BNE NEXT_LETTER
    JMP PRINT_SPACE
;; Each opcode's mode, as a nibble that indexes INDCTBL (CALCMN). An even opcode's is in byte opcode / 4, in the
;; high nibble when the opcode's bit 1 is clear and the low when set; the modes of opcodes ending in binary 01 are
;; in bytes 64 to 67, by bits 2 to 4.
OPCDTBL:
    .byte $40, $02, $45, $03, $D0, $08, $40, $09, $30, $22, $45, $33, $D0, $08, $40, $09
    .byte $40, $02, $45, $33, $D0, $08, $40, $09, $40, $02, $45, $B3, $D0, $08, $40, $09
    .byte $00, $22, $44, $33, $D0, $8C, $44, $00, $11, $22, $44, $33, $D0, $8C, $44, $9A
    .byte $10, $22, $44, $33, $D0, $08, $40, $09, $10, $22, $44, $33, $D0, $08, $40, $09
    .byte $62, $13, $78, $A9
;; Each mode's format: bits 0-1 the operand's length, the others which characters of MODETBL and MODETBL2 the
;; operand shows (read from bit 7). $9D is a branch's.
INDCTBL:
    .byte $00, $21, $81, $82, $00, $00, $59, $4D, $91, $92, $86, $4A, $85, $9D
;; The characters before (from the end) and after the operand, by position: MODETBL's first, then MODETBL2's.
MODETBL:
    .byte ",),#($"
MODETBL2:
    .byte "Y", 0, "X$$", 0
;; The mnemonics, each packed into two bytes (5 bits a letter, less $3F, from bit 15, bit 0 unused): their high
;; bytes, by CALCMN's index.
MNEMTBL:
    .byte $1C, $8A, $1C, $23, $5D, $8B, $1B, $A1  ; BRK PHP BPL CLC JSR PLP BMI SEC
    .byte $9D, $8A, $1D, $23, $9D, $8B, $1D, $A1  ; RTI PHA BVC CLI RTS PLA BVS SEI
    .byte $00, $29, $19, $AE, $69, $A8, $19, $23  ; ??? DEY BCC TYA LDY TAY BCS CLV
    .byte $24, $53, $1B, $23, $24, $53, $19, $A1  ; CPY INY BNE CLD CPX INX BEQ SED
    .byte $00, $1A, $5B, $5B, $A5, $69, $24, $24  ; ??? BIT JMP JMP STY LDY CPY CPX
    .byte $AE, $AE, $A8, $AD, $29, $00, $7C, $00  ; TXA TXS TAX TSX DEX ??? NOP ???
    .byte $15, $9C, $6D, $9C, $A5, $69, $29, $53  ; ASL ROL LSR ROR STX LDX DEC INC
    .byte $84, $13, $34, $11, $A5, $69, $23, $A0  ; ORA AND EOR ADC STA LDA CMP SBC
;; Their low bytes.
MNEMTBR:
    .byte $D8, $62, $5A, $48, $26, $62, $94, $88  ; BRK PHP BPL CLC JSR PLP BMI SEC
    .byte $54, $44, $C8, $54, $68, $44, $E8, $94  ; RTI PHA BVC CLI RTS PLA BVS SEI
    .byte $00, $B4, $08, $84, $74, $B4, $28, $6E  ; ??? DEY BCC TYA LDY TAY BCS CLV
    .byte $74, $F4, $CC, $4A, $72, $F2, $A4, $8A  ; CPY INY BNE CLD CPX INX BEQ SED
    .byte $00, $AA, $A2, $A2, $74, $74, $74, $72  ; ??? BIT JMP JMP STY LDY CPY CPX
    .byte $44, $68, $B2, $32, $B2, $00, $22, $00  ; TXA TXS TAX TSX DEX ??? NOP ???
    .byte $1A, $1A, $26, $26, $72, $72, $88, $C8  ; ASL ROL LSR ROR STX LDX DEC INC
    .byte $C4, $CA, $26, $48, $44, $44, $A2, $C8  ; ORA AND EOR ADC STA LDA CMP SBC
;; Not used.
NOT_USED:
    .byte $0D, "   "
;; Reads a parameter (EVALPARM) from the character before the text pointer.
GETPARM:
    DEC MTXTPTR
;; Reads a number from BUF into T0 (CVTPARAM). A bad number, or one followed by anything but a space, a comma or
;; the line's end (GETCHR's: also a colon or a question mark), drops the caller and goes to MONERR.
;; Out: carry = set when the line ends with no number; clear otherwise, even for a space or comma with no digits;
;; A = COUNT, the digits read
EVALPARM:
    JSR CVTPARAM
    BCS PARAMETER_ERROR
    JSR TESTCHR
    BNE CHECK_SEPARATOR
    DEC MTXTPTR
    LDA COUNT
    BNE PARAMETER_FOUND
    BEQ NO_PARAMETER
CHECK_SEPARATOR:
    CMP #$20
    BEQ PARAMETER_FOUND
    CMP #$2C
    BEQ PARAMETER_FOUND
PARAMETER_ERROR:
    PLA
    PLA
    JMP MONERR
NO_PARAMETER:
    SEC
    .byte $24                       ; BIT zp: skips the CLC
PARAMETER_FOUND:
    CLC
    LDA COUNT
    RTS
;; Converts the number at the text pointer into T0 (3 bytes): hexadecimal, or after $, + (decimal), & (octal)
;; or % (binary).
;; Out: carry = set when the number is bad or above $FFFFF; A = COUNT, its digits; SHIFT = the base, or
;; the caller's Y when the line ends first
;; Keeps: X, Y
CVTPARAM:
    LDA #$00
    STA T0
    STA T0+1
    STA T0+2
    STA COUNT
    TXA
    PHA
    TYA
    PHA
SKIP_LEADING_SPACES:
    JSR GETCHR
    BNE CHECK_PREFIX
    JMP NUMBER_DONE
CHECK_PREFIX:
    CMP #$20
    BEQ SKIP_LEADING_SPACES
    LDX #$03
FIND_BASE:
    CMP COMTBL+15,X
    BEQ BASE_FOUND
    DEX
    BPL FIND_BASE
    INX
    DEC MTXTPTR
BASE_FOUND:
    LDY BASETBL,X
    LDA BASETBL+4,X
    STA SHIFT
NEXT_DIGIT:
    JSR GETCHR
    BEQ NUMBER_DONE
    SEC
    SBC #$30
    BCC NUMBER_DONE
    CMP #$0A
    BCC CHECK_DIGIT
    SBC #$07
    CMP #$10
    BCS NUMBER_DONE
CHECK_DIGIT:
    STA NUMBER
    CPY NUMBER
    BCC BAD_NUMBER
    BEQ BAD_NUMBER
    INC COUNT
    CPY #$0A
    BNE SHIFT_VALUE
    LDX #$02
SAVE_VALUE:
    LDA T0,X
    STA TEMPS,X
    DEX
    BPL SAVE_VALUE
SHIFT_VALUE:
    LDX SHIFT
SHIFT_BIT:
    ASL T0
    ROL T0+1
    ROL T0+2
    BCS BAD_NUMBER
    DEX
    BNE SHIFT_BIT
    CPY #$0A
    BNE ADD_DIGIT
    ASL TEMPS
    ROL TEMPS+1
    ROL TEMPS+2
    BCS BAD_NUMBER
    LDA TEMPS
    ADC T0
    STA T0
    LDA TEMPS+1
    ADC T0+1
    STA T0+1
    LDA TEMPS+2
    ADC T0+2
    STA T0+2
    BCS BAD_NUMBER
ADD_DIGIT:
    CLC
    LDA NUMBER
    ADC T0
    STA T0
    TXA
    ADC T0+1
    STA T0+1
    TXA
    ADC T0+2
    STA T0+2
    BCS BAD_NUMBER
    AND #$F0
    BNE BAD_NUMBER
    BEQ NEXT_DIGIT
BAD_NUMBER:
    SEC
    .byte $24                       ; BIT zp: skips the CLC
NUMBER_DONE:
    CLC
    STY SHIFT
    PLA
    TAY
    PLA
    TAX
    LDA COUNT
    RTS
;; The bases CVTPARAM reads, by prefix in COMTBL+15's order ($ + & %): 16, 10, 8 and 2. Then, at BASETBL+4, the
;; bits each digit shifts the value by; a decimal digit's 3 add twice the old value, making 10.
BASETBL:
    .byte 16, 10, 8, 2
    .byte 4, 3, 3, 1
;; Prints T2's bank and address, five hex digits, and a space.
PRNTHEX:
    LDA T2+2
    JSR CVTBYT
    TXA
    JSR BSOUT
    LDA T2
    LDX T2+1
;; Prints A (low) and X (high) as four hex digits and a space.
PRINT_WORD:
    PHA
    TXA
    JSR PRNTBYT
    PLA
;; Prints A as two hex digits and a space.
PRINT_BYTE:
    JSR PRNTBYT
;; Prints a space.
PRINT_SPACE:
    LDA #$20
    JMP BSOUT
;; Moves the cursor to the start of the line it was on (return, cursor up).
LINE_START:
    JSR PRIMM
    .byte $0D, $91, 0
    RTS
;; Prints a return.
NEW_LINE:
    LDA #$0D
    JMP BSOUT
;; Starts a new, cleared line (return, ESC Q, space).
CLRLIN:
    JSR PRIMM
    .byte $0D, $1B, "Q ", 0
    RTS
;; Prints A as two hex digits.
;; Keeps: X
PRNTBYT:
    STX SXREG
    JSR CVTBYT
    JSR BSOUT
    TXA
    LDX SXREG
    JMP BSOUT
;; Converts A to two hex digits.
;; Out: A = the high digit, X = the low
CVTBYT:
    PHA
    JSR TO_HEX_DIGIT
    TAX
    PLA
    LSR A
    LSR A
    LSR A
    LSR A
TO_HEX_DIGIT:
    AND #$0F
    CMP #$0A
    BCC HEX_DIGIT_DONE
    ADC #$06
HEX_DIGIT_DONE:
    ADC #$30
    RTS
;; As GETCHR, from the character before the text pointer.
TESTCHR:
    DEC MTXTPTR
;; Reads the next character of BUF at MTXTPTR and moves past it.
;; Out: A = the character; zero = set at the line's end (0), a colon or a question mark
;; Keeps: X
GETCHR:
    STX SXREG
    LDX MTXTPTR
    LDA BUF,X
    BEQ GETCHR_DONE
    CMP #$3A
    BEQ GETCHR_DONE
    CMP #$3F
GETCHR_DONE:
    PHP
    INC MTXTPTR
    LDX SXREG
    PLP
    RTS
;; Copies T0, the number read, to T2, the working pointer.
MOVEVAL:
    LDA T0
    STA T2
    LDA T0+1
    STA T2+1
    LDA T0+2
    STA T2+2
    RTS
;; Subtracts T2 from T0.
;; Out: T0 = the difference; carry = clear when T0 was below T2
CALCCNT:
    SEC
    LDA T0
    SBC T2
    STA T0
    LDA T0+1
    SBC T2+1
    STA T0+1
    LDA T0+2
    SBC T2+2
    STA T0+2
    RTS
;; Subtracts 1 from T0 (SUBT0 with 1).
DECT0:
    LDA #$01
;; Subtracts A from T0.
;; Out: carry = clear when T0 goes below 0
SUBT0:
    STA SXREG
    SEC
    LDA T0
    SBC SXREG
    STA T0
    LDA T0+1
    SBC #$00
    STA T0+1
    LDA T0+2
    SBC #$00
    STA T0+2
    RTS
;; Subtracts 1 from T1, the count.
;; Out: carry = clear when it goes below 0
DECCNT:
    SEC
    LDA T1
    SBC #$01
    STA T1
    LDA T1+1
    SBC #$00
    STA T1+1
    LDA T1+2
    SBC #$00
    STA T1+2
    RTS
;; Adds 1 to T2, carrying into the bank.
INCPTR:
    LDA #$01
;; Adds A to T2, carrying into the bank.
ADDPTR:
    CLC
    ADC T2
    STA T2
    BCC ADDPTR_DONE
    INC T2+1
    BNE ADDPTR_DONE
    INC T2+2
ADDPTR_DONE:
    RTS
;; Subtracts 1 from T2, borrowing from the bank.
DECPTR:
    SEC
    LDA T2
    SBC #$01
    STA T2
    LDA T2+1
    SBC #$00
    STA T2+1
    LDA T2+2
    SBC #$00
    STA T2+2
    RTS
;; With carry clear (an address read), sets BANK and PC from T0.
CHNGADD:
    BCS CHNGADD_DONE
    LDA T0
    LDY T0+1
    LDX T0+2
    STA PC+1
    STY PC
    STX BANK
CHNGADD_DONE:
    RTS
;; Reads a range: copies the start, which the caller has read into T0, to T2, reads the end into TEMPS, and puts
;; the count, end - start, into T1.
;; In: carry = from reading the start: set when the line ended before it
;; Out: carry = set when an address is missing or the end is below the start
PREPPTR:
    BCS RANGE_ERROR
    JSR MOVEVAL
    JSR EVALPARM
    BCS RANGE_ERROR
    LDA T0
    STA TEMPS
    LDA T0+1
    STA TEMPS+1
    LDA T0+2
    STA TEMPS+2
    JSR CALCCNT
    LDA T0
    STA T1
    LDA T0+1
    STA T1+1
    LDA T0+2
    STA T1+2
    BCC RANGE_ERROR
    CLC
    .byte $24                       ; BIT zp: skips the SEC
RANGE_ERROR:
    SEC
    RTS
;; The $, +, & and % commands: shows the number given in hexadecimal, decimal, octal and binary.
NUMCVRT:
    JSR GETPARM
    JSR CLRLIN
    LDA #$24
    JSR BSOUT
    LDA T0+2
    BEQ SHOW_HEX_WORD
    JSR CVTBYT
    TXA
    JSR BSOUT
SHOW_HEX_WORD:
    LDA T0
    LDX T0+1
    JSR PRINT_WORD
    JSR CLRLIN
    LDA #$2B
    JSR BSOUT
    JSR HEXDEC
    LDA #$00
    LDX #$08
    LDY #$03
    JSR PNTDIGITS
    JSR CLRLIN
    LDA #$26
    JSR BSOUT
    LDA #$00
    LDX #$08
    LDY #$02
    JSR PNTOBD
    JSR CLRLIN
    LDA #$25
    JSR BSOUT
    LDA #$00
    LDX #$18
    LDY #$00
    JSR PNTOBD
    JMP MONMAIN
;; Converts T0 to BCD in XPORM, 4 bytes high first, adding the powers of 2 (XPORM+4 on) in decimal mode
;; with interrupts off. It shifts the value out of T2, a copy (MOVEVAL).
HEXDEC:
    JSR MOVEVAL
    LDA #$00
    LDX #$07
CLEAR_XPORM:
    STA XPORM,X
    DEX
    BPL CLEAR_XPORM
    INC XPORM+7
    LDY #$17
    PHP
    SEI
    SED
NEXT_BIT:
    LSR T2+2
    ROR T2+1
    ROR T2
    BCC DOUBLE_POWER
    CLC
    LDX #$03
ADD_POWER:
    LDA XPORM+4,X
    ADC XPORM,X
    STA XPORM,X
    DEX
    BPL ADD_POWER
DOUBLE_POWER:
    CLC
    LDX #$03
DOUBLE_DIGITS:
    LDA XPORM+4,X
    ADC XPORM+4,X
    STA XPORM+4,X
    DEX
    BPL DOUBLE_DIGITS
    DEY
    BPL NEXT_BIT
    PLP
    RTS
;; Prints T0 in octal or binary, through XPORM (PNTDIGITS).
;; In: A = 0; X = the digits; Y = the bits per digit - 1
PNTOBD:
    PHA
    LDA T0
    STA XPORM+2
    LDA T0+1
    STA XPORM+1
    LDA T0+2
    STA XPORM
    LDA #$00
    STA XPORM+3
    PLA
;; Prints the value in XPORM, 4 bytes high first, as X digits of Y + 1 bits each, without leading zeros
;; (the last digit always shows); BCD with Y = 3 prints in decimal.
;; In: A = 0; X = the digits; Y = the bits per digit - 1
PNTDIGITS:
    STA COUNT
    STY SHIFT
NEXT_OUT_DIGIT:
    LDY SHIFT
    LDA #$00
SHIFT_OUT_BIT:
    ASL XPORM+3
    ROL XPORM+2
    ROL XPORM+1
    ROL XPORM
    ROL A
    DEY
    BPL SHIFT_OUT_BIT
    TAY
    BNE PRINT_DIGIT
    CPX #$01
    BEQ PRINT_DIGIT
    LDY COUNT
    BEQ DIGIT_DONE
PRINT_DIGIT:
    INC COUNT
    ORA #$30
    JSR BSOUT
DIGIT_DONE:
    DEX
    BNE NEXT_OUT_DIGIT
    RTS
;; The @ command: sends the rest of the line to the device given (default 8, 4 to 30) on channel 15 and
;; shows its reply, or shows the directory (SHOWDIR) when the rest starts with $.
DISKCMD:
    BNE DEVICE_GIVEN
    LDX #$08
    .byte $2C                       ; BIT abs: skips the LDX
DEVICE_GIVEN:
    LDX T0
    CPX #$04
    BCC DISKCMD_ERROR
    CPX #$1F
    BCS DISKCMD_ERROR
    STX T0
    LDA #$00
    STA T0+2
    STA FNLEN
    TAX
    JSR SETBNK
    JSR GETCHR
    DEC MTXTPTR
    CMP #$24
    BEQ SHOWDIR
    LDA #$00
    LDX T0
    LDY #$0F
    JSR SETLFS
    JSR OPEN
    BCS DISKCMD_DONE
    LDX #$00
    JSR CKOUT
    BCS DISKCMD_DONE
SEND_COMMAND_CHAR:
    LDX MTXTPTR
    INC MTXTPTR
    LDA BUF,X
    BEQ COMMAND_SENT
    JSR BSOUT
    BCC SEND_COMMAND_CHAR
COMMAND_SENT:
    JSR CLRCH
    JSR NEW_LINE
    LDX #$00
    JSR CHKIN
    BCS DISKCMD_DONE
SHOW_STATUS_CHAR:
    JSR BASIN
    JSR BSOUT
    CMP #$0D
    BEQ DISKCMD_DONE
    LDA STATUS
    AND #$BF
    BEQ SHOW_STATUS_CHAR
DISKCMD_DONE:
    JSR CLRCH
    LDA #$00
    SEC
    JSR CLOSE
    JMP MONMAIN
DISKCMD_ERROR:
    JMP MONERR
;; Shows the directory: opens the rest of the line, from the $, as the file name with secondary address $60
;; (channel 0), and prints each line's block count and text.
SHOWDIR:
    LDY #$FF
    LDX MTXTPTR
    DEX
FIND_NAME_END:
    INY
    INX
    LDA BUF,X
    BNE FIND_NAME_END
    TYA
    LDX MTXTPTR
    LDY #$02
    JSR SETNAM
    LDA #$00
    LDX T0
    LDY #$60
    JSR SETLFS
    JSR OPEN
    BCS DISKCMD_DONE
    LDX #$00
    JSR CHKIN
    JSR NEW_LINE
    LDY #$03
SKIP_WORDS:
    STY T1
READ_WORD:
    JSR BASIN
    STA T0
    LDA STATUS
    BNE DISKCMD_DONE
    JSR BASIN
    STA T0+1
    LDA STATUS
    BNE DISKCMD_DONE
    DEC T1
    BNE READ_WORD
    JSR HEXDEC
    LDA #$00
    LDX #$08
    LDY #$03
    JSR PNTDIGITS
    LDA #$20
    JSR BSOUT
SHOW_DIRECTORY_CHAR:
    JSR BASIN
    BEQ DIRECTORY_LINE_DONE
    LDX STATUS
    BNE DISKCMD_DONE
    JSR BSOUT
    BCC SHOW_DIRECTORY_CHAR
DIRECTORY_LINE_DONE:
    JSR NEW_LINE
    JSR STOP
    BEQ DISKCMD_DONE
    LDY #$02
    BNE SKIP_WORDS

; The rest of the chip is not used.
.if REVISION = 2
    .res $BFFE - *, $FF
    .byte $00, $3A
.else
    .res $BFC0 - *, $FF
    .byte "(C)1986 COMMODORE ELECTRONICS, LTD. ALL RIGHTS RESERVED."
    .res $BFFC - *, $FF
    .byte $C8, $CD, $01, $C5
.endif
.assert * = $C000, "The monitor ends the chip at $BFFF."
