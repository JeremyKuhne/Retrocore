;; COMMODORE 128 SCREEN EDITOR ($C000-$CFFF)
;;
;; The screen editor, the first 4K of 318020 (the kernal's chip, at $C000-$FFFF): the keyboard scan and decoding,
;; function keys, the 40- (VIC) and 80-column (VDC) screens and switching between them, windows, logical lines
;; (up to a window's height of linked rows), tab stops, and the control codes and ESC sequences PRINT acts on.
;; The kernal reaches it through the jump table at $C000 and the vectors at CTLVEC to KEYCHK.
;;
;; REVISION picks the chip: 3 (318020-03) or 5 (318020-05). In -05, a function key pressed while another's text
;; is still being typed is ignored (the patch at $CF00), and the kernal's DMA_CALL goes through a patch at $CF80;
;; -05 also adds a copyright notice and different last bytes in the unused space at the end.
;;
;; Names follow Mapping the Commodore 128's (M128), which gives Commodore's names for the editor's routines,
;; tables and variables, and the Programmer's Reference Guide's (C128PRG) for the kernal's, the editor's vectors'
;; defaults (CONTRL, SHIFTD) and the variables M128 leaves out. The rest are our own, named after what the code does.
;;
;; Maintained by hand. C128RomSourceTests check that each revision assembles byte-identically to its chip.

.cpu Mos6502

.ifndef REVISION
REVISION = 5
.endif
.assert REVISION = 3 .or REVISION = 5, "REVISION is 3 (318020-03) or 5 (318020-05)."

; The 8502's port and the kernal's variables.
;; The 8502's port: bit 1 the VIC's colour RAM bank, bit 2 the VIC's character ROM, bit 6 CAPS LOCK (0 = down).
R8502 = $01
DFLTN = $99
DFLTO = $9A

; The editor's global variables.
;; The decode table SCNKEY uses.
KEYTAB = $CC
;; The keyboard buffer's count.
NDX = $D0
;; The function key text left to type.
KYNDX = $D1
;; Where the function key text goes on, in PKYDEF.
KEYIDX = $D2
;; The shift keys SCNKEY found: bit 0 SHIFT, 1 Commodore, 2 CONTROL, 3 ALT, 4 CAPS LOCK.
SHFLAG = $D3
;; The key SCNKEY found: 88 for none.
SFDX = $D4
;; The last key, for repeat.
LSTX = $D5
;; Nonzero while GETSCRN reads an input line back from the screen.
CRSW = $D6
;; Bit 7 set while the 80-column screen is active.
MODE = $D7
;; The VIC's mode for SCNIRQ: 0 text, $FF left alone, otherwise bitmap (bit 7 multicolour, bit 6 split with text).
GRAPHM = $D8
;; The VIC's character ROM bit for the 8502's port (bit 2) in text mode.
CHAREN = $D9
; $DA-$DF are shared: the editor's routines use them under one set of names, KEYSET under another.
;; MOVLINE's source line; INIT80's character ROM pointer.
SEDSAL = $DA
;; FINDLINK's line (the link routines take X back from it); TESTTAB's bit.
BITMSK = $DA
;; CRSRON's attribute.
SAVER = $DB
;; MOVLINE's source attributes.
SEDEAL = $DC
;; SAVEPOS's column.
SEDT1 = $DE
;; SAVEPOS's row.
SEDT2 = $DF
;; KEYSET's new length.
KEYSIZ = $DA
;; KEYSET's end of all the keys' text.
KEYLEN = $DB
;; KEYSET's key, 0 to 9.
KEYNUM = $DC
;; KEYSET's start of the next key's text.
KEYNXT = $DD
;; KEYSET's bank configuration (GETCFG).
KEYBNK = $DE
;; KEYSET's index in PKYDEF.
KEYTMP = $DF

; The active screen's variables, swapped with $0A40 by SWAPPER.
;; The cursor's line in screen memory.
PNT = $E0
;; The cursor's line in colour RAM or the 80-column attributes.
USER = $E2
;; The window: its bottom row, top row, left column and right column.
SCBOT = $E4
SCTOP = $E5
SCLF = $E6
SCRT = $E7
;; The input line's start: row (bit 7 set for none) and column.
LSXP = $E8
LSTP = $E9
;; The input line's end column.
INDX = $EA
;; The cursor's row and column.
TBLX = $EB
PNTR = $EC
;; The screen's last row and column.
LINES = $ED
COLUMNS = $EE
;; The character PRINT is handling.
DATAX = $EF
;; The last character printed, for ESC and HOME.
LSTCHR = $F0
;; The colour, or the 80-column attribute, to print in.
COLOR = $F1
;; The colour or attribute READCHR read.
TCOLOR = $F2
;; $80 in reverse mode.
RVS = $F3
;; Bit 0 set in quote mode.
QTSW = $F4
;; The inserts pending.
INSRT = $F5
;; $FF in auto-insert mode.
INSFLG = $F6
;; Bit 7 locks the character set; bit 6 turns off NO SCROLL and CONTROL-S.
LOCKS = $F7
;; Bit 7 stops scrolling at the window's bottom (UDCRSR, NEXTLIN) and makes SCROLL take a whole logical line; bit 6
;; stops linking lines. C128PRG's name is SCROLL, which M128 gives the routine.
SCROLL_FLAGS = $F8
;; Bit 7 silences the bell.
BEEPER = $F9

; The kernal's RAM routines and vectors.
;; The RAM routine that reads (FETVEC),Y in bank configuration X; the caller stores the page 0 address in FETVEC.
FETCH = $02A2
FETVEC = $02AA
;; The RAM part of the kernal's DMA_CALL.
DMA = $03F0
;; The editor's vectors: PRINT's control codes, its characters from 128 up, ESC sequences, the key logic and the
;; key store.
CTLVEC = $0334
SHFVEC = $0336
ESCVEC = $0338
KEYVEC = $033A
KEYCHK = $033C
;; The decode tables' addresses: normal, SHIFT, Commodore, CONTROL, ALT and CAPS LOCK.
DECODE = $033E
;; The keyboard buffer.
KEYD = $034A
;; The tab stops: a bit per column, 10 bytes.
TABMAP = $0354
;; The line links: a bit per row, set when the row goes on from the one above, 4 bytes.
BITABL = $035E

; The editor's absolute variables.
;; Bit 6 set once the decode tables and function keys are set up.
INIT_STATUS = $0A04
;; The keyboard buffer's size.
XMAX = $0A20
;; $0D while CONTROL-S or NO SCROLL holds output.
PAUSE = $0A21
;; Key repeat: bit 7 for every key, bit 6 for none.
RPTFLG = $0A22
;; The delay between repeats.
KOUNT = $0A23
;; The delay before a key repeats.
DELAY = $0A24
;; The delay between SHIFT Commodore toggles.
LSTSHF = $0A25
;; The 40-column cursor: bit 7 showing, bit 6 not blinking.
BLNON = $0A26
;; Nonzero turns the 40-column cursor off.
BLNSW = $0A27
;; The 40-column cursor's blink count.
BLNCT = $0A28
;; The character and colour under the 40-column cursor.
GDBLN = $0A29
GDCOL = $0A2A
;; The 80-column cursor's mode (R10).
CURMOD = $0A2B
;; The VIC's text screen and characters (for $D018), and bitmap.
VM1 = $0A2C
VM2 = $0A2D
;; The 80-column screen's and attributes' page.
VM3 = $0A2E
VM4 = $0A2F
;; The row of the input line's last nonspace character (INDX is its column).
LINTMP = $0A30
;; Saved X and Y for the 80-column routines.
SAV80A = $0A31
SAV80B = $0A32
;; The 80-column attribute under the cursor.
CURCOL = $0A33
;; The split screen's raster line.
SPLIT = $0A34
;; The 40-column screen's page.
LDTB1_SA = $0A3B
;; The end of a VDC block fill (VDC_BLOCK).
CLR_EA_LO = $0A3C
CLR_EA_HI = $0A3D
;; The inactive screen's variables (PNT to one past BEEPER), and its tab stops and line links.
SWAP_VARIABLES = $0A40
SWAP_TABS = $0A60
;; The function keys' lengths (10 bytes), then their text.
PKYBUF = $1000
PKYDEF = $100A

; The hardware.
SCROLY = $D011
RASTER = $D012
SCROLX = $D016
VMCSB = $D018
VICIRQ = $D019
;; The extra keyboard lines.
XSCAN = $D02F
;; Bit 0 set at 2 MHz.
CLKRATE = $D030
FREHI1 = $D401
VCREG1 = $D404
ATDCY1 = $D405
SUREL1 = $D406
SIGVOL = $D418
;; Bit 7 clear while the 40/80 key is down.
MMUMCR = $D505
MMURCR = $D506
VDCADR = $D600
VDCDAT = $D601
D1PRA = $DC00
D1PRB = $DC01
D2PRA = $DD00

; The kernal's tables and jump table.
;; The decode tables: normal (and ALT), SHIFT, Commodore, CONTROL and CAPS LOCK.
NORMAL_KEYS = $FA80
SHIFT_KEYS = $FAD9
COMMODORE_KEYS = $FB32
CONTROL_KEYS = $FB8B
CAPS_KEYS = $FBE4
;; GETCFG's table: the MMU configuration for each bank.
CONFIGURATIONS = $F7F0
GETCFG = $FF6B
INDFET = $FF74
CLRCH = $FFCC

.org $C000

;; The screen editor's jump table, at fixed addresses. JCINT: CINT.
JCINT:
    JMP CINT
;; DISPLY.
JDISPLY:
    JMP DISPLY
;; KEYIN, the kernal's GETIN from the keyboard.
JKEYIN:
    JMP KEYIN
;; GETSCRN (Commodore's LOOP5), the kernal's BASIN from the keyboard or screen.
JGETSCRN:
    JMP GETSCRN
;; PRINT, the screen's BSOUT.
JPRINT:
    JMP PRINT
;; SCRORG.
JSCRORG:
    JMP SCRORG
;; SCNKEY.
JSCNKEY:
    JMP SCNKEY
;; REPEAT.
JREPEAT:
    JMP REPEAT
;; PLOT.
JPLOT:
    JMP PLOT
;; CRSR80.
JCRSR80:
    JMP CRSR80
;; ESCAPE_KEY, the ESC handler, without going through ESCVEC.
JESCAPE:
    JMP ESCAPE_KEY
;; KEYSET.
JKEYSET:
    JMP KEYSET
;; SCNIRQ.
JSCNIRQ:
    JMP SCNIRQ
;; INIT80.
JINIT80:
    JMP INIT80
;; SWAPPER.
JSWAPPER:
    JMP SWAPPER
;; WINDOW.
JWINDOW:
    JMP WINDOW
    ; Not used.
    .byte $FF, $FF, $FF
;; The 40-column screen's lines: the low bytes of their addresses, row * 40 (SETADDR doubles them for the 80-column
;; screen's rows of 80).
;; Also: LDTB2 (C128PRG)
SADDRTBL:
    .byte $00, $28, $50, $78, $A0, $C8, $F0, $18, $40, $68, $90, $B8, $E0, $08, $30, $58
    .byte $80, $A8, $D0, $F8, $20, $48, $70, $98, $C0
;; The high bytes, for the screen at $0400 (SETADDR uses the low 2 bits, with LDTB1_SA or VM3).
LDTB1:
    .byte $04, $04, $04, $04, $04, $04, $04, $05, $05, $05, $05, $05, $05, $06, $06, $06
    .byte $06, $06, $06, $06, $07, $07, $07, $07, $07
;; The editor's vectors at reset, copied to CTLVEC to KEYCHK.
SCNVCTRS:
    .word CONTRL, SHIFTD, ESCAPE_KEY, KEYLOGIC, STORE_KEY
;; The decode tables' addresses at reset, copied to DECODE: normal, SHIFT, Commodore, CONTROL, ALT (normal's) and
;; CAPS LOCK.
KEYPTRS:
    .word NORMAL_KEYS, SHIFT_KEYS, COMMODORE_KEYS, CONTROL_KEYS, NORMAL_KEYS, CAPS_KEYS
;; Initializes the editor: the VIC bank and character ROM, the variables of both screens (VARTBL), the vectors
;; (SCNVCTRS), the key table pointers and function keys unless INIT_STATUS bit 6 says they are set, the tab stops, and
;; clears both screens, leaving the one the 40/80 key picks active.
CINT:
    LDA #$03
    ORA D2PRA
    STA D2PRA
    LDA #$FB
    AND R8502
    ORA #$02
    STA R8502
    JSR CLRCH
    LDA #$00
    STA SIGVOL
    STA GRAPHM
    STA MODE
    STA NDX
    STA KYNDX
    STA CRSW
    STA PAUSE
    STA BLNON
    STA CHAREN
    STA VM3
    LDA #$14
    STA VM1
    LDA #$78
    STA VM2
    LDA #$08
    STA VM4
    LDA LDTB1
    STA LDTB1_SA
    LDA #$0A
    STA XMAX
    STA BLNCT
    STA BLNSW
    STA DELAY
    LDA #$04
    STA KOUNT
    JSR DEFAULT_TABS
    STA RPTFLG
    ORA MMUMCR
    STA MMUMCR
    LDA #$60
    STA CURMOD
    LDA #$D0
    STA SPLIT
    LDX #$1A
COPY_SCREEN_VARIABLES:
    LDA VARTBL,X
    STA PNT,X
    LDA VARTBL_80,X
    STA SWAP_VARIABLES,X
    DEX
    BPL COPY_SCREEN_VARIABLES
    LDX #$09
COPY_VECTORS:
    LDA SCNVCTRS,X
    STA CTLVEC,X
    DEX
    BPL COPY_VECTORS
    BIT INIT_STATUS
    BVS CLEAR_SCREENS
    LDX #$0B
COPY_KEY_TABLES:
    LDA KEYPTRS,X
    STA DECODE,X
    DEX
    BPL COPY_KEY_TABLES
    LDX #$4C
COPY_KEY_DEFINITIONS:
    LDA KEYDEFS,X
    STA PKYBUF,X
    DEX
    BPL COPY_KEY_DEFINITIONS
    LDA #$40
    ORA INIT_STATUS
    STA INIT_STATUS
CLEAR_SCREENS:
    JSR SWAPPER
    JSR DEFAULT_TABS
    JSR FULLW
    JSR CLEAR
    JSR SWAPPER
    JSR FULLW
    JSR CLEAR
    BIT MMUMCR
    BMI CINT_DONE
    JSR SWAPPER
CINT_DONE:
    RTS
;; Clears the window and homes the cursor.
CLEAR:
    JSR HOME
CLEAR_NEXT_LINE:
    JSR SETADDR
    JSR CLRLINE
    CPX SCBOT
    INX
    BCC CLEAR_NEXT_LINE
; Moves the cursor to the window's top left corner, which also starts the input line.
HOME:
    LDX SCTOP
    STX TBLX
    STX LSXP
HOME_COLUMN:
    LDY SCLF
    STY PNTR
    STY LSTP
;; Points PNT and USER at the cursor's line.
SETLINE:
    LDX TBLX
;; Points PNT at line X of the screen and USER at its attributes (colour RAM, or the 80-column attributes).
;; In: X = the line
;; Keeps: X, Y
SETADDR:
    LDA SADDRTBL,X
    BIT MODE
    BPL STORE_LINE_LOW
    ASL A
STORE_LINE_LOW:
    STA PNT
    LDA LDTB1,X
    AND #$03
    BIT MODE
    BPL VIC_LINE_HIGH
    ROL A
    ORA VM3
    BCC STORE_LINE_HIGH
VIC_LINE_HIGH:
    ORA LDTB1_SA
STORE_LINE_HIGH:
    STA PNT+1
SET_ATTRIBUTE_ADDRESS:
    LDA PNT
    STA USER
    LDA PNT+1
    BIT MODE
    BPL VIC_COLOR_HIGH
    AND #$07
    ORA VM4
    BNE STORE_ATTRIBUTE_HIGH
VIC_COLOR_HIGH:
    AND #$03
    ORA #$D8
STORE_ATTRIBUTE_HIGH:
    STA USER+1
    RTS
;; The editor's part of the IRQ: on the VIC's raster interrupt, sets the VIC up for the text, bitmap or split screen
;; (GRAPHM); then, at all but some of a split screen's interrupts, scans the keyboard (SCNKEY) and blinks the 40-column
;; cursor (CRSR40).
;; Out: carry = set when it scanned the keyboard
SCNIRQ:
    SEC
    LDA VICIRQ
    AND #$01
    BEQ CHECK_MODE
    STA VICIRQ
    LDA GRAPHM
    CMP #$FF
CHECK_MODE:
    BEQ CHECK_FAST_SPLIT
    BIT SCROLY
    BMI BOTTOM_PART
    AND #$40
    BNE SET_TEXT_MODE
BOTTOM_PART:
    SEC
    LDA GRAPHM
    BEQ SET_TEXT_MODE
    BIT GRAPHM
    BVC SET_BITMAP_MODE
    LDA SPLIT
    STA RASTER
SET_BITMAP_MODE:
    LDA R8502
    AND #$FD
    ORA #$04
    PHA
    LDA VM2
    PHA
    LDA SCROLY
    AND #$7F
    ORA #$20
    TAY
    LDA SCROLX
    BIT GRAPHM
    BMI SET_MULTICOLOR
    AND #$EF
    .byte $2C                       ; BIT abs: skips the ORA
SET_MULTICOLOR:
    ORA #$10
    TAX
    BNE SET_VIC
SET_TEXT_MODE:
    LDA #$FF
    STA RASTER
    LDA R8502
    ORA #$02
    AND #$FB
    ORA CHAREN
    PHA
    LDA VM1
    PHA
    LDA SCROLY
    AND #$5F
    TAY
    LDA SCROLX
    AND #$EF
    TAX
    BCS SET_VIC
    LDX #$07
SPLIT_DELAY:
    DEX
    BNE SPLIT_DELAY
    NOP
    NOP
    TAX
SET_VIC:
    PLA
    STA VMCSB
    PLA
    STA R8502
    STY SCROLY
    STX SCROLX
CHECK_FAST_SPLIT:
    BCS SCAN_KEYBOARD
    LDA CLKRATE
    AND #$01
    BEQ SCAN_KEYBOARD
    LDA GRAPHM
    AND #$40
    BEQ SCAN_KEYBOARD
    LDA SCROLY
    BPL SCAN_KEYBOARD
    SEC
SCAN_KEYBOARD:
    CLI
    BCC SCNIRQ_DONE
    JSR SCNKEY
    JSR CRSR40
    SEC
SCNIRQ_DONE:
    RTS
;; Also: LP2 (M128)
;; Takes the next key: from a function key's text first, then from the keyboard buffer.
;; Out: A = the key; carry = clear; interrupts on
KEYIN:
    LDX KYNDX
    BEQ FROM_KEY_BUFFER
    LDY KEYIDX
    LDA PKYDEF,Y
    DEC KYNDX
    INC KEYIDX
    CLI
    CLC
    RTS
FROM_KEY_BUFFER:
    LDY KEYD
SHIFT_KEY_BUFFER:
    LDA KEYD+1,X
    STA KEYD,X
    INX
    CPX NDX
    BNE SHIFT_KEY_BUFFER
    DEC NDX
    TYA
    CLI
    CLC
    RTS
;; GETSCRN's keyboard part: prints a key, then waits for the next with the cursor on, until RETURN, which sets up the
;; line (the input row and columns) for reading back from the screen.
KEYLIN:
    JSR PRINT
WAIT_KEY_CURSOR:
    JSR CRSRON
WAIT_KEY:
    LDA NDX
    ORA KYNDX
    BEQ WAIT_KEY
    JSR CRSROFF
    JSR KEYIN
    CMP #$0D
    BNE KEYLIN
    STA CRSW
    LDA #$00
    STA QTSW
    JSR FINDEND
    STX LINTMP
    JSR FIND_LINE_START
    LDY SCLF
    LDA LSXP
    BMI SET_INPUT_COLUMN
    CMP TBLX
    BCC SET_INPUT_COLUMN
    LDY LSTP
    CMP LINTMP
    BNE CHECK_INPUT_END
    CPY INDX
    BEQ SET_INPUT_ROW
CHECK_INPUT_END:
    BCS END_OF_INPUT
SET_INPUT_ROW:
    STA TBLX
SET_INPUT_COLUMN:
    STY PNTR
    JMP READ_SCREEN_CHAR
;; Also: LOOP5 (M128)
;; Returns the next character of an input line (Commodore's LOOP5). With CRSW zero, reads keys, printing them, until
;; RETURN, then returns the line's characters from the screen one at a time, and a RETURN at its end.
;; Out: A = the character; carry = clear
;; Keeps: X, Y
GETSCRN:
    TYA
    PHA
    TXA
    PHA
    LDA CRSW
    BEQ WAIT_KEY_CURSOR
    BPL READ_SCREEN_CHAR
END_OF_INPUT:
    LDA #$00
    STA CRSW
    LDA #$0D
    LDX #$03
    CPX DFLTN
    BEQ ECHO_RETURN
    CPX DFLTO
    BEQ RETURN_CR
ECHO_RETURN:
    JSR PRINT
RETURN_CR:
    LDA #$0D
    BNE RETURN_CHAR
READ_SCREEN_CHAR:
    JSR SETLINE
    JSR READCHR
    STA DATAX
    AND #$3F
    ASL DATAX
    BIT DATAX
    BPL CHECK_QUOTED
    ORA #$80
CHECK_QUOTED:
    BCC SET_BIT6
    LDX QTSW
    BNE CONVERTED
SET_BIT6:
    BVS CONVERTED
    ORA #$40
CONVERTED:
    JSR QUOTECK
    LDY TBLX
    CPY LINTMP
    BCC NEXT_INPUT_COLUMN
    LDY PNTR
    CPY INDX
    BCC NEXT_INPUT_COLUMN
    ROR CRSW
    BMI CHECK_PI
NEXT_INPUT_COLUMN:
    JSR FORWARD
CHECK_PI:
    CMP #$DE
    BNE RETURN_CHAR
    LDA #$FF
RETURN_CHAR:
    STA DATAX
    PLA
    TAX
    PLA
    TAY
    LDA DATAX
    CLC
    RTS
;; Toggles quote mode (QTSW) when A is a quote.
;; In: A = the character
;; Out: A = the character
;; Keeps: X, Y
QUOTECK:
    CMP #$22
    BNE QUOTECK_DONE
    LDA QTSW
    EOR #$01
    STA QTSW
    LDA #$22
QUOTECK_DONE:
    RTS
;; PRINT's exit: keeps the character as LSTCHR, moves the 80-column cursor, ends quote mode while inserts are pending,
;; and restores the registers PRINT saved.
;; Out: carry = clear
PRNTEXIT:
    LDA DATAX
    STA LSTCHR
    JSR CRSR80
    LDA INSRT
    BEQ RESTORE_REGISTERS
    LSR QTSW
RESTORE_REGISTERS:
    PLA
    TAY
    PLA
    TAX
    PLA
    CLC
    RTS
;; Shows a character, as a screen code, at the cursor and advances it: SETCHAR sets bit 6 first, SETCHAR_CODE doesn't,
;; and both set bit 7 in reverse mode. It uses up a pending insert (INSRT, which INSERT counts), and in auto-insert mode
;; opens a space first.
SETCHAR:
    ORA #$40
SETCHAR_CODE:
    LDX RVS
    BEQ CHECK_INSERTS
SET_REVERSE:
    ORA #$80
CHECK_INSERTS:
    LDX INSRT
    BEQ CHECK_AUTO_INSERT
    DEC INSRT
CHECK_AUTO_INSERT:
    BIT INSFLG
    BPL SHOW_CHAR
    PHA
    JSR INSERT
    LDX #$00
    STX INSRT
    PLA
SHOW_CHAR:
    JSR DISPLY1
;; Moves the cursor one place right, unless it is at the window's end with scrolling off. From the right margin it goes
;; to the next row, which, unless already linked, becomes a new row (OPENLIN) linked to the one above, unless the linker
;; is off.
;; In: Y = the cursor's column
;; Out: carry = set when it didn't move, or the linker left the new row unlinked
UDCRSR:
    CPY SCRT
    BCC ADVANCE_CURSOR
    LDX TBLX
    CPX SCBOT
    BCC ADVANCE_CURSOR
    BIT SCROLL_FLAGS
    BMI UDCRSR_DONE
ADVANCE_CURSOR:
    JSR SETLINE
    JSR FORWARD
    BCC UDCRSR_DONE
    JSR TESTLINK
    BCS UDCRSR_CLEAR
    SEC
    BIT SCROLL_FLAGS
    BVS UDCRSR_DONE
    JSR OPENLIN
UDCRSR_CLEAR:
    CLC
UDCRSR_DONE:
    RTS
;; Moves the cursor down a row, scrolling at the window's bottom (or going to the top with scrolling off).
NEXTLIN:
    LDX TBLX
    CPX SCBOT
    BCC DOWN_ROW
    BIT SCROLL_FLAGS
    BPL SCROLL_FOR_ROW
    LDA SCTOP
    STA TBLX
    BCS SET_NEW_ROW
SCROLL_FOR_ROW:
    JSR SCROLL
    CLC
DOWN_ROW:
    INC TBLX
SET_NEW_ROW:
    JMP SETLINE
;; Opens a blank row at the cursor's, moving it and the rows below down a row (the bottom one is lost) with their links,
;; and links the blank row to the one above.
OPENLIN:
    LDX LSXP
    BMI OPEN_FROM_BOTTOM
    CPX TBLX
    BCC OPEN_FROM_BOTTOM
    INC LSXP
OPEN_FROM_BOTTOM:
    LDX SCBOT
MOVE_LINE_DOWN:
    JSR SETADDR
    LDY SCLF
    CPX TBLX
    BEQ CLEAR_OPENED_LINE
    DEX
    JSR TEST_LINE
    INX
    JSR SET_LINE
    DEX
    JSR MOVLINE
    JMP MOVE_LINE_DOWN
CLEAR_OPENED_LINE:
    JSR CLRLINE
    JMP LINK
;; Scrolls the window up a row (SCRLUP) and unlinks the new top row. With SCROLL_FLAGS bit 7 set it goes on while the
;; top row continued a line, so a whole logical line goes.
SCROLL:
    LDX SCTOP
FIND_TOP_LINE_END:
    INX
    JSR TEST_LINE
    BCC ADJUST_ROWS
    CPX SCBOT
    BCC FIND_TOP_LINE_END
    LDX SCTOP
    INX
    JSR UNLINK
ADJUST_ROWS:
    DEC TBLX
    BIT LSXP
    BMI ADJUST_SAVED_ROW
    DEC LSXP
ADJUST_SAVED_ROW:
    LDX SCTOP
    CPX SEDT2
    BCS SCROLL_ROW
    DEC SEDT2
SCROLL_ROW:
    JSR SCRLUP
    LDX SCTOP
    JSR TEST_LINE
    PHP
    JSR UNLINK
    PLP
    BCC SCROLL_DONE
    BIT SCROLL_FLAGS
    BMI SCROLL
SCROLL_DONE:
    RTS
;; Moves the window's lines from row X + 1 to the bottom up a row, with their links, and clears the bottom row. Holding
;; the Commodore key slows it down.
;; In: X = the row
SCRLUP:
    JSR SETADDR
    LDY SCLF
    CPX SCBOT
    BCS CLEAR_BOTTOM_ROW
    INX
    JSR TEST_LINE
    DEX
    JSR SET_LINE
    INX
    JSR MOVLINE
    JMP SCRLUP
CLEAR_BOTTOM_ROW:
    JSR CLRLINE
    LDA #$7F
    STA D1PRA
    LDA D1PRB
    CMP #$DF
    BNE SCRLUP_DONE
    LDY #$00
SLOW_SCROLL:
    NOP
    DEX
    BNE SLOW_SCROLL
    DEY
    BNE SLOW_SCROLL
SCRLUP_DONE:
    RTS
;; Copies line X, from column Y to the right margin, to the line PNT and USER point at.
;; In: X = the line to copy; Y = the first column
MOVLINE:
    BIT MODE
    BMI MOVE_VDC_LINE
    LDA SADDRTBL,X
    STA SEDEAL
    STA SEDSAL
    LDA LDTB1,X
    AND #$03
    ORA LDTB1_SA
    STA SEDSAL+1
    AND #$03
    ORA #$D8
    STA SEDEAL+1
MOVE_VIC_LINE:
    LDA (SEDSAL),Y
    STA (PNT),Y
    LDA (SEDEAL),Y
    STA (USER),Y
    CPY SCRT
    INY
    BCC MOVE_VIC_LINE
    RTS
MOVE_VDC_LINE:
    STX SAV80A
    STY SAV80B
    LDX #$18
    JSR READREG
    ORA #$80
    JSR WRITEREG
    JSR SCNPOS
    LDX SAV80A
    LDA SADDRTBL,X
    ASL A
    STA SEDSAL
    LDA LDTB1,X
    AND #$03
    ROL A
    ORA VM3
    STA SEDSAL+1
    LDX #$20
    CLC
    TYA
    ADC SEDSAL
    STA SEDSAL
    LDA #$00
    ADC SEDSAL+1
    STA SEDSAL+1
    JSR WRITEREG
    INX
    LDA SEDSAL
    JSR WRITEREG
    SEC
    LDX SCRT
    INX
    TXA
    SBC SAV80B
    STA SAV80B
    LDX #$1E
    JSR WRITEREG
    LDX #$20
    LDA SEDSAL+1
    AND #$07
    ORA VM4
    JSR WRITEREG
    INX
    LDA SEDSAL
    JSR WRITEREG
    JSR ATTRPOS
    LDA SAV80B
    LDX #$1E
    JSR WRITEREG
    LDX SAV80A
    RTS
;; Unlinks line X and fills it, from the left margin to the right margin, with spaces in the current colour (COLOR).
;; In: X = the line
;; Out: X = the line; Y = SCRT
CLRLINE:
    LDY SCLF
    JSR UNLINK
;; Fills line X from column Y to the right margin with spaces in the current colour.
;; In: X = the line; Y = the first column
;; Out: X = the line; Y = SCRT
CLEAR_TO_MARGIN:
    JSR SETADDR
    BIT MODE
    BMI CLEAR_VDC_LINE
    DEY
CLEAR_VIC_CHAR:
    INY
    LDA #$20
    STA (PNT),Y
    LDA COLOR
    STA (USER),Y
    CPY SCRT
    BNE CLEAR_VIC_CHAR
    RTS
CLEAR_VDC_LINE:
    STX SAV80A
    STY SAV80B
    LDX #$18
    JSR READREG
    AND #$7F
    JSR WRITEREG
    LDX #$12
    CLC
    TYA
    ADC PNT
    PHA
    STA CLR_EA_LO
    LDA #$00
    ADC PNT+1
    STA CLR_EA_HI
    JSR WRITEREG
    INX
    PLA
    JSR WRITEREG
    LDA #$20
    JSR WRITE80
    SEC
    LDA SCRT
    SBC SAV80B
    PHA
    BEQ FILL_VDC_ATTRIBUTES
    TAX
    SEC
    ADC CLR_EA_LO
    STA CLR_EA_LO
    LDA #$00
    ADC CLR_EA_HI
    STA CLR_EA_HI
    TXA
    JSR VDC_BLOCK
FILL_VDC_ATTRIBUTES:
    LDX #$12
    CLC
    TYA
    ADC USER
    PHA
    LDA #$00
    ADC USER+1
    JSR WRITEREG
    INX
    PLA
    JSR WRITEREG
    LDA CLR_EA_HI
    AND #$07
    ORA VM4
    STA CLR_EA_HI
    LDA COLOR
    AND #$8F
    JSR WRITE80
    PLA
    BEQ CLEAR_DONE
    JSR VDC_BLOCK
CLEAR_DONE:
    LDX SAV80A
    LDY SCRT
    RTS
;; Fills or copies VDC memory a block at a time: writes the word count (R30), which starts the 8563's fill or copy at
;; the update address, waits for it, and goes on a byte at a time while the update address's high byte (R18) is below
;; CLR_EA_HI or its low byte (R19) is below CLR_EA_LO. VDC_BLOCK_ONE starts with 1 byte.
;; In: A = the first count (VDC_BLOCK)
VDC_BLOCK_ONE:
    LDA #$01
VDC_BLOCK:
    LDX #$1E
    JSR WRITEREG
WAIT_VDC_BLOCK:
    BIT VDCADR
    BPL WAIT_VDC_BLOCK
    LDX #$12
    JSR READREG
    CMP CLR_EA_HI
    BCC VDC_BLOCK_ONE
    LDX #$13
    JSR READREG
    CMP CLR_EA_LO
    BCC VDC_BLOCK_ONE
    RTS
;; Scans the keyboard: sets SHFLAG from the shift keys (and CAPS LOCK) and SFDX to the key (88 for none), points KEYTAB
;; at the normal table, then goes through KEYVEC. With no key down it goes straight to NEW_KEY.
SCNKEY:
    LDA R8502
    AND #$40
    EOR #$40
    LSR A
    LSR A
    STA SHFLAG
    LDY #$58
    STY SFDX
    LDA #$00
    STA D1PRA
    STA XSCAN
    LDX D1PRB
    CPX #$FF
    BNE SCAN_MATRIX
    JMP NEW_KEY
SCAN_MATRIX:
    TAY
    LDA DECODE
    STA KEYTAB
    LDA DECODE+1
    STA KEYTAB+1
    LDA #$FF
    STA XSCAN
    ROL A
SELECT_COLUMN:
    BIT SHFLAG
    BMI SELECT_EXTRA_COLUMN
    STA D1PRA
    BPL READ_ROWS
SELECT_EXTRA_COLUMN:
    STA XSCAN
READ_ROWS:
    LDX #$08
    PHA
DEBOUNCE:
    LDA D1PRB
    CMP D1PRB
    BNE DEBOUNCE
CHECK_ROW:
    LSR A
    BCS NEXT_KEY
    PHA
    LDA (KEYTAB),Y
    CMP #$08
    BEQ SET_SHIFT_BIT
    CMP #$05
    BCS SAVE_KEY
    CMP #$03
    BEQ SAVE_KEY
SET_SHIFT_BIT:
    ORA SHFLAG
    STA SHFLAG
    .byte $2C                       ; BIT abs: skips the STY
SAVE_KEY:
    STY SFDX
    PLA
NEXT_KEY:
    INY
    DEX
    BNE CHECK_ROW
    CPY #$59
    BCS KEYS_SCANNED
    PLA
    SEC
    ROL A
    BCS SELECT_COLUMN
    STA D1PRA
    ROL SHFLAG
    SEC
    ROR SHFLAG
    ROL A
    BNE SELECT_COLUMN
KEYS_SCANNED:
    ASL SHFLAG
    LSR SHFLAG
    PLA
    LDA SFDX
    JMP (KEYVEC)
;; KEYVEC's default: handles NO SCROLL, SHIFT plus the Commodore key (the character set), CONTROL-S, and, for the shift
;; keys that have one, points KEYTAB at their table.
;; In: A = SFDX
KEYLOGIC:
    CMP #$57
    BNE CHECK_SHIFT_KEYS
    BIT LOCKS
    BVS KEYLOGIC_DONE
    LDA LSTSHF
    BNE KEYLOGIC_DONE
    LDA #$0D
    EOR PAUSE
    STA PAUSE
    BVC SET_SHIFT_DELAY
CHECK_SHIFT_KEYS:
    LDA SHFLAG
    BEQ REPEAT
    CMP #$10
    BEQ PICK_CAPS_TABLE
    CMP #$08
    BEQ PICK_TABLE
    AND #$07
    CMP #$03
    BNE CHECK_CONTROL_KEY
    LDA LOCKS
    BMI REPEAT
    LDA LSTSHF
    BNE REPEAT
    BIT MODE
    BPL TOGGLE_VIC_CASE
    LDA COLOR
    EOR #$80
    STA COLOR
    JMP SET_SHIFT_DELAY
TOGGLE_VIC_CASE:
    LDA VM1
    EOR #$02
    STA VM1
SET_SHIFT_DELAY:
    LDA #$08
    STA LSTSHF
    BNE REPEAT
CHECK_CONTROL_KEY:
    ASL A
    CMP #$08
    BCC PICK_TABLE
    LDA #$06
    LDX SFDX
    CPX #$0D
    BNE PICK_TABLE
    BIT LOCKS
    BVS PICK_TABLE
    STX PAUSE
KEYLOGIC_DONE:
    RTS
PICK_CAPS_TABLE:
    LDA #$0A
PICK_TABLE:
    TAX
    LDA DECODE,X
    STA KEYTAB
    LDA DECODE+1,X
    STA KEYTAB+1
;; Decodes the key (SFDX) through KEYTAB and handles key repeat, then stores a new key through KEYCHK.
REPEAT:
    LDY SFDX
    LDA (KEYTAB),Y
    TAX
    CPY LSTX
    BEQ SAME_KEY
    LDY #$10
    STY DELAY
    BNE NEW_KEY
SAME_KEY:
    AND #$7F
    BIT RPTFLG
    BMI COUNT_REPEAT_DELAY
    BVS SCNKEY_DONE
    CMP #$7F
    BEQ NEW_KEY
    CMP #$14
    BEQ COUNT_REPEAT_DELAY
    CMP #$20
    BEQ COUNT_REPEAT_DELAY
    CMP #$1D
    BEQ COUNT_REPEAT_DELAY
    CMP #$11
    BNE SCNKEY_DONE
COUNT_REPEAT_DELAY:
    LDY DELAY
    BEQ COUNT_REPEAT
    DEC DELAY
    BNE SCNKEY_DONE
COUNT_REPEAT:
    DEC KOUNT
    BNE SCNKEY_DONE
    LDY #$04
    STY KOUNT
    LDY NDX
    DEY
    BPL SCNKEY_DONE
NEW_KEY:
    LSR LSTSHF
    LDY SFDX
    STY LSTX
    CPX #$FF
    BEQ SCNKEY_DONE
    LDA #$00
    STA PAUSE
    TXA
    LDX SHFLAG
    JMP (KEYCHK)
;; KEYCHK's default: starts a function key's text (PFKCHRS), or adds the key to the keyboard buffer unless it is full.
;; In: A = the key
STORE_KEY:
    LDX #$09
CHECK_FUNCTION_KEY:
    CMP PFKCHRS,X
    BEQ FUNCTION_KEY
    DEX
    BPL CHECK_FUNCTION_KEY
    LDX NDX
    CPX XMAX
    BCS SCNKEY_DONE
    STA KEYD,X
    INX
    STX NDX
SCNKEY_DONE:
    LDA #$7F
    STA D1PRA
    RTS
FUNCTION_KEY:
.if REVISION = 3
    LDA PKYBUF,X
.else
    JMP FUNCTION_KEY_PATCH
.endif
    STA KYNDX
    LDA #$00
SUM_KEY_LENGTHS:
    DEX
    BMI SET_KEY_INDEX
    CLC
    ADC PKYBUF,X
    BCC SUM_KEY_LENGTHS
SET_KEY_INDEX:
    STA KEYIDX
    RTS
;; The codes of the function keys, F1 to F8, SHIFT RUN/STOP and HELP, in PKYBUF's order.
PFKCHRS:
    .byte $85, $89, $86, $8A, $87, $8B, $88, $8C   ; F1 to F8
    .byte $83, $84                      ; SHIFT RUN/STOP, HELP
;; Blinks the 40-column cursor, while that screen is active: every 20th call, shows the character at the cursor reversed
;; in the current colour, or puts it back in its own (GDBLN, GDCOL), unless the cursor is off (BLNSW) or set not to
;; blink.
CRSR40:
    BIT MODE
    BMI CRSR40_DONE
    LDA BLNSW
    BNE CRSR40_DONE
    DEC BLNCT
    BNE CRSR40_DONE
    LDA BLNON
    AND #$C0
    CMP #$C0
    BEQ CRSR40_DONE
    LDA #$14
    STA BLNCT
    LDY PNTR
    LDX GDCOL
    LDA (PNT),Y
    BIT BLNON
    BMI SHOW_BLINK
    STA GDBLN
    JSR SET_ATTRIBUTE_ADDRESS
    LDA (USER),Y
    STA GDCOL
    LDX COLOR
    LDA GDBLN
SHOW_BLINK:
    EOR #$80
    JSR STORE_CHAR
    LDA BLNON
    EOR #$80
    STA BLNON
CRSR40_DONE:
    RTS
;; Prints a character on the screen (the screen's BSOUT): a control code, an escape sequence, or a character at the
;; cursor, which then advances. Returns through PRNTEXIT.
;; In: A = the character
;; Out: carry = clear
;; Keeps: A, X, Y
PRINT:
    STA DATAX
    PHA
    TXA
    PHA
    TYA
    PHA
WAIT_PAUSE:
    LDA PAUSE
    BNE WAIT_PAUSE
    STA CRSW
    LDA #$C3
    PHA
    LDA #$0B
    PHA
    LDY PNTR
    LDA DATAX
    CMP #$0D
    BEQ RTRN
    CMP #$8D
    BEQ RTRN
    LDX LSTCHR
    CPX #$1B
    BNE CHECK_SHIFTED
    JMP ESCAPE
CHECK_SHIFTED:
    TAX
    BPL CHECK_CONTROL_CODE
    JMP SHIFTED_CHAR
CHECK_CONTROL_CODE:
    CMP #$20
    BCC CONTROL_CHAR
    CMP #$60
    BCC MAKE_SCREEN_CODE
    AND #$DF
    .byte $2C                       ; BIT abs: skips the AND
MAKE_SCREEN_CODE:
    AND #$3F
    JSR QUOTECK
    JMP SETCHAR_CODE
;; RETURN (and SHIFT RETURN): unlinks the row after FINDEND's place (the logical line's last nonspace character), moves
;; the cursor to the next row's left margin (NEXTLIN), and ends the modes (MODESOFF).
RTRN:
    JSR FINDEND
    INX
    JSR UNLINK
    LDY SCLF
    STY PNTR
    JSR NEXTLIN
;; Ends quote, reverse and insert modes, and flashing and underline (ESC O).
MODESOFF:
    LDA COLOR
    AND #$CF
    STA COLOR
    LDA #$00
    STA INSRT
    STA RVS
    STA QTSW
    RTS
;; The control codes below 32 that PRINT acts on.
CONTROL_CODES:
    .byte $02, $07, $09, $0A, $0B, $0C, $0E, $0F, $11, $12, $13, $14, $18, $1D
;; The addresses, less 1 for the RTS that reaches them, of the routines for CONTROL_CODES.
CONTROL_DISPATCH:
    .word UNDERLINE_ON-1, BELL-1, TAB-1, LINE_FEED-1, CASE_LOCK-1, CASE_UNLOCK-1, LOWERCASE-1, FLASH_ON-1
    .word CURSOR_DOWN-1, REVERSE_ON-1, CURSOR_HOME-1, DELETE-1, SET_TAB-1, CURSOR_RIGHT-1
    .assert * - CONTROL_DISPATCH = 2 * (CONTROL_DISPATCH - CONTROL_CODES), "A routine for each control code."
CONTROL_CHAR:
    JMP (CTLVEC)
;; CTLVEC's default: handles a control code below 32. In quote or insert mode the code shows as a reverse character,
;; except DELETE outside insert mode.
;; In: A = the code
CONTRL:
    CMP #$1B
    BEQ COLORSET_DONE
    LDX INSRT
    BNE SHOW_CONTROL
    CMP #$14
    BEQ FIND_CONTROL_CODE
    LDX QTSW
    BEQ FIND_CONTROL_CODE
SHOW_CONTROL:
    LDX #$00
    STX DATAX
    JMP SET_REVERSE
FIND_CONTROL_CODE:
    LDX #$0D
NEXT_CONTROL_CODE:
    CMP CONTROL_CODES,X
    BEQ DISPATCH_CONTROL
    DEX
    BPL NEXT_CONTROL_CODE
;; Sets the colour (COLOR) for a colour code: the VIC's colour, or the VDC's RGBI value in the low nibble.
;; In: A = the code
COLORSET:
    LDX #$0F
FIND_COLOR_CODE:
    CMP COLORTBL,X
    BEQ SET_VIC_COLOR
    DEX
    BPL FIND_COLOR_CODE
    RTS
SET_VIC_COLOR:
    BIT MODE
    BMI SET_VDC_COLOR
    STX COLOR
    RTS
SET_VDC_COLOR:
    LDA COLOR
    AND #$F0
    ORA COLOR80,X
    STA COLOR
COLORSET_DONE:
    RTS
DISPATCH_CONTROL:
    TXA
    ASL A
    TAX
    LDA CONTROL_DISPATCH+1,X
    PHA
    LDA CONTROL_DISPATCH,X
    PHA
    RTS
SHIFTED_CHAR:
    JMP (SHFVEC)
;; SHFVEC's default: handles a character from 128 up: codes 128 to 159 are controls (or reverse characters in quote
;; mode), the rest show at the cursor.
;; In: A = the character
SHIFTD:
    AND #$7F
    CMP #$20
    BCC SHIFTED_CONTROL
    CMP #$7F
    BNE SHOW_SHIFTED
    LDA #$5E
SHOW_SHIFTED:
    JMP SETCHAR
SHIFTED_CONTROL:
    LDX QTSW
    BEQ CHECK_INSERT_KEY
SHOW_SHIFTED_CONTROL:
    ORA #$40
    JMP SET_REVERSE
CHECK_INSERT_KEY:
    CMP #$14
    BNE CHECK_SHIFTED_CODES
    JMP INSERT
CHECK_SHIFTED_CODES:
    LDX INSRT
    BNE SHOW_SHIFTED_CONTROL
    CMP #$11
    BEQ CURSOR_UP
    CMP #$1D
    BEQ CURSOR_LEFT
    CMP #$0E
    BEQ UPPERCASE
    CMP #$12
    BNE CHECK_UNDERLINE_OFF
    JMP REVERSE_OFF
CHECK_UNDERLINE_OFF:
    CMP #$02
    BNE CHECK_FLASH_OFF
    JMP UNDERLINE_OFF
CHECK_FLASH_OFF:
    CMP #$0F
    BNE CHECK_CLEAR
    JMP FLASH_OFF
CHECK_CLEAR:
    CMP #$13
    BNE CHECK_COLOR
    JMP CLEAR
CHECK_COLOR:
    ORA #$80
    BNE COLORSET
;; Cursor right (29).
CURSOR_RIGHT:
    JSR FORWARD
    BCS CHECK_NEW_LINE
    RTS
;; Cursor down (17).
CURSOR_DOWN:
    JSR NEXTLIN
CHECK_NEW_LINE:
    JSR TESTLINK
    BCS CURSOR_CLEAR
    SEC
    ROR LSXP
CURSOR_CLEAR:
    CLC
CURSOR_DONE:
    RTS
;; Cursor up (145), not above the window.
CURSOR_UP:
    LDX SCTOP
    CPX TBLX
    BCS CURSOR_DONE
UP_ROW:
    JSR CHECK_NEW_LINE
    DEC TBLX
    JMP SETLINE
;; Cursor left (157), wrapping to the row above.
CURSOR_LEFT:
    JSR RETREAT
    BCS CURSOR_DONE
    BNE CURSOR_CLEAR
    INC TBLX
    BNE UP_ROW
;; Lower case (14): the VIC's lower case set, or the VDC's alternate set (COLOR bit 7).
LOWERCASE:
    BIT MODE
    BMI VDC_LOWERCASE
    LDA VM1
    ORA #$02
    BNE SET_VM1
VDC_LOWERCASE:
    LDA COLOR
    ORA #$80
    STA COLOR
    RTS
;; Upper case (142).
UPPERCASE:
    BIT MODE
    BMI VDC_UPPERCASE
    LDA VM1
    AND #$FD
SET_VM1:
    STA VM1
    RTS
VDC_UPPERCASE:
    LDA COLOR
    AND #$7F
    STA COLOR
    RTS
;; Locks the character set (11): SHIFT and the Commodore key no longer switch it.
CASE_LOCK:
    LDA #$80
    ORA LOCKS
    BMI SET_LOCKS
;; Unlocks the character set (12).
CASE_UNLOCK:
    LDA #$7F
    AND LOCKS
SET_LOCKS:
    STA LOCKS
    RTS
;; Home (19): the window's top left; a second one in a row also makes the window the whole screen.
CURSOR_HOME:
    LDA LSTCHR
    CMP #$13
    BNE HOME_CURSOR
    JSR FULLW
HOME_CURSOR:
    JMP HOME
;; Reverse off (146).
REVERSE_OFF:
    LDA #$00
    .byte $2C                       ; BIT abs: skips the LDA
;; Reverse on (18).
REVERSE_ON:
    LDA #$80
    STA RVS
    RTS
;; Underline on (2).
UNDERLINE_ON:
    LDA COLOR
    ORA #$20
    STA COLOR
    RTS
;; Underline off (130).
UNDERLINE_OFF:
    LDA COLOR
    AND #$DF
    STA COLOR
    RTS
;; Flashing on (15).
FLASH_ON:
    LDA COLOR
    ORA #$10
    STA COLOR
    RTS
;; Flashing off (143).
FLASH_OFF:
    LDA COLOR
    AND #$EF
    STA COLOR
    RTS
;; Insert (148): opens a space at the cursor, moving the rest of the logical line right, and counts an insert (INSRT).
;; Past the line's last character it only counts; when the line can't grow it does nothing.
INSERT:
    JSR SAVEPOS
    JSR FINDEND
    CPX SEDT2
    BNE CHECK_INSERT_ROOM
    CPY SEDT1
CHECK_INSERT_ROOM:
    BCC COUNT_INSERT
    JSR UDCRSR
    BCS INSERT_DONE
MOVE_RIGHT:
    JSR RETREAT
    JSR READCHR
    JSR FORWARD
    JSR DISPLY2
    JSR RETREAT
    LDX TBLX
    CPX SEDT2
    BNE MOVE_RIGHT
    CPY SEDT1
    BNE MOVE_RIGHT
    JSR SPACE
COUNT_INSERT:
    INC INSRT
    BNE INSERT_DONE
    DEC INSRT
INSERT_DONE:
    JMP RSTRPOS
;; Delete (20): moves the cursor left and the rest of the logical line left over it, clearing the last place.
DELETE:
    JSR CURSOR_LEFT
    JSR SAVEPOS
    BCS RSTRPOS
DELETE_NEXT:
    CPY SCRT
    BCC DELCHAR
    LDX TBLX
    INX
    JSR TEST_LINE
    BCS DELCHAR
    JSR SPACE
;; Moves the cursor back to where SAVEPOS kept it (SEDT1, SEDT2).
RSTRPOS:
    LDA SEDT1
    STA PNTR
    LDA SEDT2
    STA TBLX
    JMP SETLINE
;; Moves the character after the cursor left a place, and the cursor right.
DELCHAR:
    JSR FORWARD
    JSR READCHR
    JSR RETREAT
    JSR DISPLY2
    JSR FORWARD
    JMP DELETE_NEXT
;; Tab (9): moves the cursor to the next tab stop, or the right margin.
TAB:
    LDY PNTR
FIND_TAB:
    INY
    CPY SCRT
    BCS TAB_TO_MARGIN
    JSR TESTTAB
    BEQ FIND_TAB
    .byte $2C                       ; BIT abs: skips the LDY
TAB_TO_MARGIN:
    LDY SCRT
    STY PNTR
    RTS
;; Sets or clears the tab stop at the cursor (24).
SET_TAB:
    LDY PNTR
    JSR TESTTAB
    EOR BITMSK
    STA TABMAP,X
    RTS
;; Finds column Y's bit in TABMAP.
;; In: Y = the column
;; Out: A = its TABMAP byte; X = the byte's index; BITMSK = the bit; zero = clear when the tab stop is set
;; Keeps: Y
TESTTAB:
    TYA
    AND #$07
    TAX
    LDA MASKTBL,X
    STA BITMSK
    TYA
    LSR A
    LSR A
    LSR A
    TAX
    LDA TABMAP,X
    BIT BITMSK
    RTS
;; Clears every tab stop (ESC Z).
CLEAR_TABS:
    LDA #$00
    .byte $2C                       ; BIT abs: skips the LDA
;; Sets a tab stop every 8 columns (ESC Y).
DEFAULT_TABS:
    LDA #$80
    LDX #$09
STORE_TABS:
    STA TABMAP,X
    DEX
    BPL STORE_TABS
TABS_DONE:
    RTS
;; Bell (7): a short tone on voice 1, unless BEEPER is set.
BELL:
    BIT BEEPER
    BMI TABS_DONE
    LDA #$15
    STA SIGVOL
    LDY #$09
    LDX #$00
    STY ATDCY1
    STX SUREL1
    LDA #$30
    STA FREHI1
    LDA #$20
    STA VCREG1
    LDA #$21
    STA VCREG1
    RTS
;; Line feed (10): moves the cursor down a row from the logical line's last nonspace character (FINDEND), keeping its
;; column.
LINE_FEED:
    LDA PNTR
    PHA
    JSR FINDEND
    JSR NEXTLIN
    PLA
    STA PNTR
    RTS
;; Goes through ESCVEC with the character after ESC.
;; In: A = the character
ESCAPE:
    JMP (ESCVEC)
;; ESCVEC's default: ESC ESC ends the modes (MODESOFF); ESC and @ to Z go through ESCTBL.
;; In: A = the character
ESCAPE_KEY:
    CMP #$1B
    BNE DISPATCH_ESCAPE
    LSR DATAX
    JMP MODESOFF
DISPATCH_ESCAPE:
    AND #$7F
    SEC
    SBC #$40
    CMP #$1B
    BCS ESCAPE_DONE
    ASL A
    TAX
    LDA ESCTBL+1,X
    PHA
    LDA ESCTBL,X
    PHA
ESCAPE_DONE:
    RTS
;; The addresses, less 1 for the RTS that reaches them, of the ESC sequences @ to Z.
ESCTBL:
    .word ERASE_TO_WINDOW_END-1, AUTO_INSERT_ON-1, SETBTM-1, AUTO_INSERT_OFF-1  ; @ A B C
    .word DELETE_LINE-1, BLINK_OFF-1, BLINK_ON-1, BELL_ON-1                    ; D E F G
    .word BELL_OFF-1, INSERT_LINE-1, START_OF_LINE-1, END_OF_LINE-1            ; H I J K
    .word SCROLLING_ON-1, SCROLLING_OFF-1, NORMAL_SCREEN-1, MODESOFF-1          ; L M N O
    .word ERASE_TO_START-1, ERASE_TO_END-1, REVERSE_SCREEN-1, SOLID_CURSOR-1    ; P Q R S
    .word SETTOP-1, UNDERLINE_CURSOR-1, SCROLL_UP-1, SCROLL_DOWN-1             ; T U V W
    .word SWITCH_SCREEN-1, DEFAULT_TABS-1, CLEAR_TABS-1                         ; X Y Z
;; Sets the window's top left corner at the cursor (ESC T).
SETTOP:
    CLC
    .byte $24                       ; BIT zp: skips the SEC
;; Sets the window's bottom right corner at the cursor (ESC B).
SETBTM:
    SEC
    LDX PNTR
    LDA TBLX
;; Sets a corner of the window and clears the line links.
;; In: carry = clear for the top left, set for the bottom right; A = the row; X = the column
WINDOW:
    BCC SET_TOP_LEFT
SET_BOTTOM_RIGHT:
    STA SCBOT
    STX SCRT
    JMP CLEAR_LINKS
;; Makes the window the whole screen, and clears the line links.
FULLW:
    LDA LINES
    LDX COLUMNS
    JSR SET_BOTTOM_RIGHT
    LDA #$00
    TAX
SET_TOP_LEFT:
    STA SCTOP
    STX SCLF
CLEAR_LINKS:
    LDA #$00
    LDX #$04
CLEAR_LINK_BYTE:
    STA BITABL-1,X
    DEX
    BNE CLEAR_LINK_BYTE
    RTS
;; Inserts a blank line at the cursor (ESC I).
INSERT_LINE:
    JSR OPENLIN
    JSR HOME_COLUMN
    INX
    JSR TEST_LINE
    PHP
    JSR SETLINK
    PLP
    BCS INSERT_LINE_DONE
    SEC
    ROR LSXP
INSERT_LINE_DONE:
    RTS
;; Deletes the cursor's logical line (ESC D), scrolling the window below it up.
DELETE_LINE:
    JSR FIND_LINE_START
    LDA SCTOP
    PHA
    LDA TBLX
    STA SCTOP
    LDA SCROLL_FLAGS
    PHA
    LDA #$80
    STA SCROLL_FLAGS
    JSR ADJUST_ROWS
    PLA
    STA SCROLL_FLAGS
    LDA SCTOP
    STA TBLX
    PLA
    STA SCTOP
    SEC
    ROR LSXP
    JMP HOME_COLUMN
;; Erases from the cursor to the end of the logical line (ESC Q).
ERASE_TO_END:
    JSR SAVEPOS
ERASE_ROW_END:
    JSR CLEAR_TO_MARGIN
    INC TBLX
    JSR SETLINE
    LDY SCLF
    JSR TESTLINK
    BCS ERASE_ROW_END
ERASE_DONE:
    JMP RSTRPOS
;; Erases from the logical line's start to the cursor (ESC P).
ERASE_TO_START:
    JSR SAVEPOS
ERASE_BACK:
    JSR SPACE
    CPY SCLF
    BNE ERASE_PREVIOUS
    JSR TESTLINK
    BCC ERASE_DONE
ERASE_PREVIOUS:
    JSR RETREAT
    BCC ERASE_BACK
;; Erases from the cursor to the end of the window (ESC @).
ERASE_TO_WINDOW_END:
    JSR SAVEPOS
ERASE_NEXT_ROW:
    JSR CLEAR_TO_MARGIN
    INC TBLX
    JSR SETLINE
    LDY SCLF
    JSR TESTLINK
    BCS ERASE_NEXT_ROW
    LDA TBLX
    CMP SCBOT
    BCC ERASE_NEXT_ROW
    BEQ ERASE_NEXT_ROW
    JMP RSTRPOS
;; Scrolls the window up through SCROLL (ESC V).
SCROLL_UP:
    JSR SAVEPOS
    TXA
    PHA
    JSR SCROLL
    PLA
    STA SEDT2
    JMP RSTRPOS
;; Scrolls the window down a line (ESC W).
SCROLL_DOWN:
    JSR SAVEPOS
    JSR TESTLINK
    BCS OPEN_TOP_LINE
    SEC
    ROR LSXP
OPEN_TOP_LINE:
    LDA SCTOP
    STA TBLX
    JSR OPENLIN
    JSR UNLINK
    JMP RSTRPOS
;; Allows scrolling (ESC L).
SCROLLING_ON:
    LDA #$00
    .byte $2C                       ; BIT abs: skips the LDA
;; Stops scrolling (ESC M).
SCROLLING_OFF:
    LDA #$80
    STA SCROLL_FLAGS
    RTS
;; Ends auto-insert mode (ESC C).
AUTO_INSERT_OFF:
    LDA #$00
    .byte $2C                       ; BIT abs: skips the LDA
;; Starts auto-insert mode (ESC A).
AUTO_INSERT_ON:
    LDA #$FF
    STA INSFLG
    RTS
;; Makes the 80-column cursor a block (ESC S).
SOLID_CURSOR:
    BIT MODE
    BPL CURSOR_MODE_DONE
    LDA CURMOD
    AND #$E0
    JMP SET_CURSOR_MODE
;; Makes the 80-column cursor an underline (ESC U).
UNDERLINE_CURSOR:
    BIT MODE
    BPL CURSOR_MODE_DONE
    LDA CURMOD
    AND #$E0
    ORA #$07
    BNE SET_CURSOR_MODE
;; Stops the cursor blinking (ESC E).
BLINK_OFF:
    BIT MODE
    BPL VIC_BLINK_OFF
    LDA CURMOD
    AND #$1F
SET_CURSOR_MODE:
    STA CURMOD
    JMP WRITE_CURSOR_MODE
VIC_BLINK_OFF:
    LDA BLNON
    ORA #$40
    BNE SET_BLNON
;; Makes the cursor blink (ESC F).
BLINK_ON:
    BIT MODE
    BPL VIC_BLINK_ON
    LDA CURMOD
    AND #$1F
    ORA #$60
    BNE SET_CURSOR_MODE
VIC_BLINK_ON:
    LDA BLNON
    AND #$BF
SET_BLNON:
    STA BLNON
CURSOR_MODE_DONE:
    RTS
;; Allows the bell (ESC G).
BELL_ON:
    LDA #$00
    .byte $2C                       ; BIT abs: skips the LDA
;; Silences the bell (ESC H).
BELL_OFF:
    LDA #$80
    STA BEEPER
    RTS
;; Makes the 80-column screen reverse (ESC R).
REVERSE_SCREEN:
    LDX #$18
    JSR READREG
    ORA #$40
    BNE SET_SCREEN_MODE
;; Makes the 80-column screen normal (ESC N).
NORMAL_SCREEN:
    LDX #$18
    JSR READREG
    AND #$BF
SET_SCREEN_MODE:
    JMP WRITEREG
;; Moves the cursor a place right (UDCRSR) from the logical line's last nonspace character (FINDEND) (ESC K).
END_OF_LINE:
    JSR FINDEND
    JMP UDCRSR
;; Reads the character and attribute at the cursor.
;; Out: A = the screen code; TCOLOR = its colour or attribute; Y = PNTR
READCHR:
    LDY PNTR
    BIT MODE
    BMI READ_VDC_CHAR
    LDA (USER),Y
    STA TCOLOR
    LDA (PNT),Y
    RTS
READ_VDC_CHAR:
    JSR ATTRPOS
    JSR READ80
    STA TCOLOR
    JSR SCNPOS
    JSR READ80
    RTS
;; Tests whether the cursor's line (TESTLINK) or line X (TEST_LINE) is linked to the one above.
;; Out: carry = set when it is; X = the line
;; Keeps: Y
TESTLINK:
    LDX TBLX
TEST_LINE:
    JSR FINDLINK
    AND BITABL,X
    CMP #$01
    JMP RESTORE_LINE
;; Links the cursor's line (SETLINK) or line X (SET_LINE) to the one above when carry is set, or unlinks it when clear.
;; Out: X = the line
;; Keeps: Y
SETLINK:
    LDX TBLX
SET_LINE:
    BCS LINK
;; Unlinks line X from the one above.
;; In: X = the line
;; Out: X = the line (back from BITMSK)
;; Keeps: Y
UNLINK:
    JSR FINDLINK
    EOR #$FF
    AND BITABL,X
STORE_LINKS:
    STA BITABL,X
RESTORE_LINE:
    LDX BITMSK
    RTS
;; Links line X to the one above, unless the linker is off (SCROLL_FLAGS bit 6).
;; In: X = the line
;; Out: X = the line (back from BITMSK)
;; Keeps: Y
LINK:
    BIT SCROLL_FLAGS
    BVS TEST_LINE
    JSR FINDLINK
    ORA BITABL,X
    BNE STORE_LINKS
;; Finds line X's bit in BITABL.
;; In: X = the line
;; Out: A = the bit; X = the byte's index; BITMSK = the line
;; Keeps: Y
FINDLINK:
    STX BITMSK
    TXA
    AND #$07
    TAX
    LDA MASKTBL,X
    PHA
    LDA BITMSK
    LSR A
    LSR A
    LSR A
    TAX
    PLA
    RTS
;; Moves the cursor to the start of the logical line (ESC J).
START_OF_LINE:
    LDY SCLF
    STY PNTR
FIND_LINE_START:
    JSR TESTLINK
    BCC SET_START_LINE
    DEC TBLX
    BPL FIND_LINE_START
    INC TBLX
SET_START_LINE:
    JMP SETLINE
;; Finds the logical line's end: moves the cursor onto its last nonspace character (or the first row's left margin when
;; the line is blank) and sets INDX to that column.
;; Out: X = TBLX; Y = INDX
FINDEND:
    INC TBLX
    JSR TESTLINK
    BCS FINDEND
    DEC TBLX
    JSR SETLINE
    LDY SCRT
    STY PNTR
CHECK_LAST_CHAR:
    JSR READCHR
    LDX TBLX
    CMP #$20
    BNE SET_LINE_END
    CPY SCLF
    BNE BACK_ONE
    JSR TESTLINK
    BCC SET_LINE_END
BACK_ONE:
    JSR RETREAT
    BCC CHECK_LAST_CHAR
SET_LINE_END:
    STY INDX
    RTS
;; Moves the cursor right, to the next row's left margin from the right margin.
;; Out: carry = set when it went to the next row; Y = PNTR
;; Keeps: A
FORWARD:
    PHA
    LDY PNTR
    CPY SCRT
    BCC SET_COLUMN
    JSR NEXTLIN
    LDY SCLF
    DEY
    SEC
SET_COLUMN:
    INY
    STY PNTR
    PLA
    RTS
;; Moves the cursor left, to the row above's right margin from the left margin.
;; Out: carry = set when it was already at the window's top left; zero = set, with carry clear, when it went to the row
;; above
;; Keeps: A
RETREAT:
    LDY PNTR
    DEY
    BMI PREVIOUS_ROW
    CPY SCLF
    BCS SET_RETREAT_COLUMN
PREVIOUS_ROW:
    LDY SCTOP
    CPY TBLX
    BCS RETREAT_DONE
    DEC TBLX
    PHA
    JSR SETLINE
    PLA
    LDY SCRT
SET_RETREAT_COLUMN:
    STY PNTR
    CPY SCRT
    CLC
RETREAT_DONE:
    RTS
;; Keeps the cursor's column in SEDT1 and row in SEDT2.
;; Out: Y = PNTR; X = TBLX
SAVEPOS:
    LDY PNTR
    STY SEDT1
    LDX TBLX
    STX SEDT2
    RTS
;; Shows a space at the cursor in the current colour, without flashing, underline or reverse.
SPACE:
    LDA COLOR
    AND #$8F
    TAX
    LDA #$20
    .byte $2C                       ; BIT abs: skips the LDX
;; Shows a screen code at the cursor in the current colour (COLOR).
;; In: A = the screen code
DISPLY1:
    LDX COLOR
    .byte $2C                       ; BIT abs: skips the LDX
;; Shows a screen code at the cursor in the colour READCHR read (TCOLOR).
;; In: A = the screen code
DISPLY2:
    LDX TCOLOR
;; Shows a screen code at the cursor, and has the 40-column cursor blink again soon (BLNCT = 2).
;; In: A = the screen code; X = the colour or attribute
DISPLY:
    TAY
    LDA #$02
    STA BLNCT
    JSR SET_ATTRIBUTE_ADDRESS
    TYA
    LDY PNTR
STORE_CHAR:
    BIT MODE
    BMI STORE_VDC_CHAR
    STA (PNT),Y
    TXA
    STA (USER),Y
    RTS
STORE_VDC_CHAR:
    PHA
    TXA
    PHA
    JSR ATTRPOS
    PLA
    JSR WRITE80
    JSR SCNPOS
    PLA
    JMP WRITE80
;; Returns the window's size.
;; Out: X = its columns less 1; Y = its rows less 1; A = the screen's last column (COLUMNS)
SCRORG:
    SEC
    LDA SCBOT
    SBC SCTOP
    TAY
    SEC
    LDA SCRT
    SBC SCLF
    TAX
    LDA COLUMNS
    RTS
;; Reads or sets the cursor's place in the window.
;; In: carry = set to read; clear to set, with X = the row and Y = the column
;; Out: carry = set when the place is outside the window (nothing changes); X = the row and Y = the column after a read
PLOT:
    BCS READ_PLOT
    TXA
    ADC SCTOP
    BCS PLOT_DONE
    CMP SCBOT
    BEQ CHECK_PLOT_COLUMN
    BCS PLOT_DONE
CHECK_PLOT_COLUMN:
    PHA
    CLC
    TYA
    ADC SCLF
    BCS PLOT_OUTSIDE
    CMP SCRT
    BEQ SET_PLOT
    BCC SET_PLOT
PLOT_OUTSIDE:
    PLA
PLOT_DONE:
    RTS
SET_PLOT:
    STA PNTR
    STA LSTP
    PLA
    STA TBLX
    STA LSXP
    JSR SETLINE
    JSR CRSR80
READ_PLOT:
    LDA TBLX
    SBC SCTOP
    TAX
    SEC
    LDA PNTR
    SBC SCLF
    TAY
    CLC
    RTS
;; Gives a function key new text.
;; In: X = the key, 1 to 10; Y = the text's length; A = the page 0 address of the text's address, followed by its bank
;; Out: carry = set when there is no room
KEYSET:
    DEX
    STX KEYNUM
    STY KEYSIZ
    STA FETVEC
    TAY
    LDX $02,Y
    JSR GETCFG
    STA KEYBNK
    LDX #$0A
    JSR KEY_OFFSET
    STA KEYLEN
    LDX KEYNUM
    INX
    JSR KEY_OFFSET
    STA KEYNXT
    LDX KEYNUM
    LDA KEYSIZ
    SEC
    SBC PKYBUF,X
    BEQ COPY_DEFINITION
    BCC MOVE_DEFINITIONS_DOWN
    CLC
    ADC KEYLEN
    BCS KEYSET_RETURN
    TAX
    LDY KEYLEN
MOVE_DEFINITIONS_UP:
    CPY KEYNXT
    BEQ COPY_DEFINITION
    DEY
    DEX
    LDA PKYDEF,Y
    STA PKYDEF,X
    BCS MOVE_DEFINITIONS_UP
MOVE_DEFINITIONS_DOWN:
    ADC KEYNXT
    TAX
    LDY KEYNXT
MOVE_DOWN_NEXT:
    CPY KEYLEN
    BCS COPY_DEFINITION
    LDA PKYDEF,Y
    STA PKYDEF,X
    INY
    INX
    BCC MOVE_DOWN_NEXT
COPY_DEFINITION:
    LDX KEYNUM
    JSR KEY_OFFSET
    TAX
    LDY KEYNUM
    LDA KEYSIZ
    STA PKYBUF,Y
    LDY #$00
COPY_DEFINITION_BYTE:
    DEC KEYSIZ
    BMI KEYSET_DONE
    STX KEYTMP
    LDX KEYBNK
    LDA FETVEC
    SEI
    JSR FETCH
    CLI
    LDX KEYTMP
    STA PKYDEF,X
    INX
    INY
    BNE COPY_DEFINITION_BYTE
KEYSET_DONE:
    CLC
KEYSET_RETURN:
    RTS
;; Adds the lengths of the keys before key X: where its text starts in PKYDEF.
;; In: X = the key, 0 to 9 (10 for the end of all of them)
;; Out: A = the offset
KEY_OFFSET:
    LDA #$00
    CLC
ADD_KEY_LENGTH:
    DEX
    BMI KEY_OFFSET_DONE
    ADC PKYBUF,X
    BCC ADD_KEY_LENGTH
KEY_OFFSET_DONE:
    RTS
;; Switches screens (ESC X).
SWITCH_SCREEN:
    STA LSTCHR
;; Switches between the 40- and 80-column screens: swaps the screen variables with their copy at $0A40, the tab stops
;; and line links with theirs at $0A60, and flips MODE.
SWAPPER:
    LDX #$1A
SWAP_SCREEN_VARIABLES:
    LDY SWAP_VARIABLES,X
    LDA PNT,X
    STA SWAP_VARIABLES,X
    TYA
    STA PNT,X
    DEX
    BPL SWAP_SCREEN_VARIABLES
    LDX #$0D
SWAP_TABS_AND_LINKS:
    LDY SWAP_TABS,X
    LDA TABMAP,X
    STA SWAP_TABS,X
    TYA
    STA TABMAP,X
    DEX
    BPL SWAP_TABS_AND_LINKS
    LDA MODE
    EOR #$80
    STA MODE
CRSR80_DONE:
    RTS
;; Puts the 80-column cursor (R14-R15) at the cursor's place, when the 80-column screen is active.
CRSR80:
    BIT MODE
    BPL CRSR80_DONE
    LDX #$0E
    CLC
    LDA PNT
    ADC PNTR
    PHA
    LDA PNT+1
    ADC #$00
    JSR WRITEREG
    INX
    PLA
    JMP WRITEREG
;; Turns the cursor on: the 80-column cursor takes the current colour, the 40-column one starts blinking.
CRSRON:
    BIT MODE
    BPL VIC_CURSOR_ON
    JSR SET_ATTRIBUTE_ADDRESS
    LDY PNTR
    JSR ATTRPOS
    JSR READ80
    STA CURCOL
    AND #$F0
    STA SAVER
    JSR ATTRPOS
    LDA COLOR
    AND #$0F
    ORA SAVER
    JSR WRITE80
WRITE_CURSOR_MODE:
    LDX #$0A
    LDA CURMOD
    JMP WRITEREG
VIC_CURSOR_ON:
    LDA #$00
    STA BLNSW
    RTS
;; Turns the cursor off, putting back the character or attribute under it.
;; In: A = nonzero (the 40-column cursor's BLNSW)
CRSROFF:
    BIT MODE
    BPL VIC_CURSOR_OFF
    JSR ATTRPOS
    LDA CURCOL
    JSR WRITE80
    LDX #$0A
    LDA #$20
    JMP WRITEREG
VIC_CURSOR_OFF:
    STA BLNSW
    LDA BLNON
    BPL CRSROFF_DONE
    AND #$40
    STA BLNON
    LDA GDBLN
    LDX GDCOL
    JSR DISPLY
CRSROFF_DONE:
    RTS
;; Writes A to VDC memory at the update address (R31), which then advances.
;; Keeps: A, Y
WRITE80:
    LDX #$1F
;; Writes A to VDC register X.
;; Keeps: A, X, Y
WRITEREG:
    STX VDCADR
WAIT_WRITE:
    BIT VDCADR
    BPL WAIT_WRITE
    STA VDCDAT
    RTS
;; Reads VDC memory at the update address (R31), which then advances.
;; Out: A = the byte
;; Keeps: Y
READ80:
    LDX #$1F
;; Reads VDC register X.
;; Out: A = the value
;; Keeps: X, Y
READREG:
    STX VDCADR
WAIT_READ:
    BIT VDCADR
    BPL WAIT_READ
    LDA VDCDAT
    RTS
;; Sets the VDC's update address (R18-R19) to column Y of the line PNT points at.
;; Keeps: Y
SCNPOS:
    LDX #$12
    CLC
    TYA
    ADC PNT
    PHA
    LDA #$00
    ADC PNT+1
    JSR WRITEREG
    PLA
    INX
    JMP WRITEREG
;; Sets the VDC's update address (R18-R19) to column Y of the attributes USER points at.
;; Keeps: Y
ATTRPOS:
    LDX #$12
    CLC
    TYA
    ADC USER
    PHA
    LDA #$00
    ADC USER+1
    JSR WRITEREG
    PLA
    INX
    JMP WRITEREG
;; Copies the character ROM (bank 14's $D000-$DFFF) to the VDC's character memory at $2000, padding each 8-byte
;; character to 16.
INIT80:
    LDA #$00
    LDY #$D0
    STA SEDSAL
    STY SEDSAL+1
    LDX #$12
    LDA #$20
    JSR WRITEREG
    INX
    LDA #$00
    JSR WRITEREG
    LDY #$00
COPY_CHARACTER:
    LDX #$0E
    LDA #$DA
    JSR INDFET
    JSR WRITE80
    INY
    CPY #$08
    BCC COPY_CHARACTER
    LDA #$00
PAD_CHARACTER:
    JSR WRITE80
    DEY
    BNE PAD_CHARACTER
    CLC
    LDA SEDSAL
    ADC #$08
    STA SEDSAL
    BCC COPY_CHARACTER
    INC SEDSAL+1
    LDA SEDSAL+1
    CMP #$E0
    BCC COPY_CHARACTER
    RTS
;; The colour codes, in the VIC's colour order.
COLORTBL:
    .byte $90, $05, $1C, $9F, $9C, $1E, $1F, $9E, $81, $95, $96, $97, $98, $99, $9A, $9B
;; The VDC's RGBI value for each VIC colour.
COLOR80:
    .byte $00, $0F, $08, $07, $0B, $04, $02, $0D, $0A, $0C, $09, $06, $01, $05, $03, $0E
;; The bits of a byte, from bit 7 down: the masks for TABMAP and BITABL.
MASKTBL:
    .byte $80, $40, $20, $10, $08, $04, $02, $01
;; The screen variables (PNT to BEEPER) at reset: the 40-column screen's, then (VARTBL_80) the 80-column screen's. CINT
;; copies 27 bytes from each, one past the end.
VARTBL:
    .word $0400, $D800                  ; PNT, USER
    .byte 24, 0, 0, 39                  ; SCBOT, SCTOP, SCLF, SCRT
    .byte 0, 0, 0, 0, 0                 ; LSXP, LSTP, INDX, TBLX, PNTR
    .byte 24, 39                        ; LINES, COLUMNS
    .byte 0, 0                          ; DATAX, LSTCHR
    .byte $0D, $0D                      ; COLOR, TCOLOR: light green
    .byte 0, 0, 0, 0, 0, 0, 0           ; RVS, QTSW, INSRT, INSFLG, LOCKS, SCROLL_FLAGS, BEEPER
VARTBL_80:
    .word $0000, $0800                  ; PNT, USER
    .byte 24, 0, 0, 79                  ; SCBOT, SCTOP, SCLF, SCRT
    .byte 0, 0, 0, 0, 0                 ; LSXP, LSTP, INDX, TBLX, PNTR
    .byte 24, 79                        ; LINES, COLUMNS
    .byte 0, 0                          ; DATAX, LSTCHR
    .byte $07, $07                      ; COLOR, TCOLOR: cyan
    .byte 0, 0, 0, 0, 0, 0, 0           ; RVS, QTSW, INSRT, INSFLG, LOCKS, SCROLL_FLAGS, BEEPER
    .assert VARTBL_80 - VARTBL = BEEPER + 1 - PNT, "A byte for each screen variable."
;; The function keys' text at reset: the 10 lengths (PKYBUF), then the text (PKYDEF).
KEYDEFS:
    .byte 7, 6, 10, 7, 6, 4, 5, 8, 9, 5
    .byte "GRAPHIC"                     ; F1
    .byte "DLOAD", $22                  ; F2
    .byte "DIRECTORY", $0D              ; F3
    .byte "SCNCLR", $0D                 ; F4
    .byte "DSAVE", $22                  ; F5
    .byte "RUN", $0D                    ; F6
    .byte "LIST", $0D                   ; F7
    .byte "MONITOR", $0D                ; F8
    .byte "D", $CC, $22, "*", $0D, "RUN", $0D  ; SHIFT RUN/STOP: DLOAD"* (D and shifted L), RUN
    .byte "HELP", $0D                   ; HELP
KEYDEFS_END:

.if REVISION = 3
    .res $CFFE - *, $FF
    .byte $00, $C3
.else
    .res $CF00 - *, $FF
;; -05's FUNCTION_KEY: ignores a function key while another's text is still being typed (KYNDX), and returns
;; through SCNKEY_DONE.
FUNCTION_KEY_PATCH:
    LDA KYNDX
    BNE PATCH_DONE
    LDA PKYBUF,X
    STA KYNDX
    LDA #$00
    CLC
PATCH_SUM_LENGTHS:
    DEX
    BMI PATCH_SET_INDEX
    ADC PKYBUF,X
    BCC PATCH_SUM_LENGTHS
PATCH_SET_INDEX:
    STA KEYIDX
PATCH_DONE:
    JMP SCNKEY_DONE

    .res $CF80 - *, $FF
;; -05's DMA_CALL (the kernal's jump table entry at $FF50 comes here): for the transfer, sets the VIC's bank in
;; the RAM configuration register (bits 6-7), which the expansion's DMA reaches, to bank X's RAM bank (from
;; GETCFG's table), runs DMA with X = that configuration and interrupts off, then puts the register back.
;; In: X = the bank; Y = the DMA command
DMA_CALL_PATCH:
    LDA MMURCR
    PHA
    EOR CONFIGURATIONS,X
    AND #$3F
    EOR CONFIGURATIONS,X
    STA MMURCR
    LDA CONFIGURATIONS,X
    TAX
    PHP
    SEI
    JSR DMA
    PLP
    PLA
    STA MMURCR
    RTS

    .res $CFC0 - *, $FF
    .byte "(C)1986 COMMODORE ELECTRONICS, LTD. ALL RIGHTS RESERVED."
    .res $CFFC - *, $FF
    .byte $76, $8F, $01, $3C
.endif
.assert * = $D000, "The editor ends at $CFFF."
