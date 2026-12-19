; COMMODORE 128 BASIC 7.0: THE FUNCTIONS ($8000-$882D)

; FRE to RND, DEF FN, the string functions and the string routines.

;; FRE(n) function. FRE(0) returns the free bytes of bank 0 between the end of program text (TEXT_TOP) and MAX_MEM_0;
;; FRE(1) runs garbage collection and returns the free bytes of bank 1 between STREND and FRETOP. Any other argument
;; gives ILLEGAL QUANTITY.
;; In: FAC1 = argument
;; Out: FAC1 = free byte count (unsigned)
FRE:
    JSR CONINT
    CPX #1
    BCC FRE_BANK0
    BEQ FRE_BANK1
    JMP FCERR

;; FRE(0) path. If the subtraction borrows (TEXT_TOP above MAX_MEM_0, which should never happen) it falls into the
;; hidden credits printer below instead of returning; with normal memory pointers it goes straight to
;; FRE_FLOAT_RESULT.
FRE_BANK0:
    SEC
    LDA MAX_MEM_0
    SBC TEXT_TOP
    TAY
    LDA MAX_MEM_0+1
    SBC TEXT_TOP+1
    BCS FRE_FLOAT_RESULT
    LDX FRETOP
    INX
    INY
    STA ARISGN
    TYA
    SEC
    SBC #5
    STA FACOV

;; Inner loop of the hidden designers' credits printer, whose real entry is $8020 (the STA ARISGN eight bytes before
;; this label), reached by SYS 32800,123,45,6. With those register values it XOR-decodes ENCODED_MESSAGE (each byte
;; XORed with A=123 and a counter starting at Y-5=1, starting from $AE37+X=$AE64) and prints each character with BSOUT
;; ($FFD2) until a byte decodes to 0. The text is a clear screen, then "Brought to you by..." followed by the software
;; and hardware designers' names and "Link arms, don't make them." Other register values print garbage.
;; In: X = start offset from $AE37, ARISGN = XOR key, FACOV = running counter
FRE_CREDITS_LOOP:
    LDA FACOV
    EOR $AE37,X
    EOR ARISGN
    BEQ VAL_2
    JSR $FFD2
    INC FACOV
    INX
    BNE FRE_CREDITS_LOOP
    RTS

;; FRE(1) path: forces a garbage collection, then computes FRETOP - STREND.
FRE_BANK1:
    JSR GARBA2
    SEC
    LDA FRETOP
    SBC STREND
    TAY
    LDA FRETOP+1
    SBC STREND+1
FRE_FLOAT_RESULT:
    JMP NOSFLT

;; VAL(string) function: converts the string's text to a number. An empty string returns 0.
;; In: FAC1 = string descriptor
;; Out: FAC1 = value
VAL:
    JSR LEN1
    BNE VAL_1
    JMP ZEROFC

;; Body of VAL, also reached through the JVAL_1 jump-table entry. It temporarily replaces the byte after the string
;; (in bank 1) with 0 so the number parser stops there, runs FIN on the text with the bank-1 flag, and then puts the
;; original byte back.
;; In: A = string length (nonzero), INDEX1 = string address in bank 1
;; Out: FAC1 = value
VAL_1:
    CLC
    ADC INDEX1
    STA STRNG2
    LDA INDEX1+1
    ADC #0
    STA STRNG2+1
    LDY #0
    LDA #STRNG2
    JSR INDSUB_RAM1
    PHA
    TYA
    STA (STRNG2),Y
    JSR FIN_CHRGET_2
    LDX #1
    JSR FIN
    PLA
    LDY #0
    STA (STRNG2),Y

;; Shared RTS; also the exit of the credits printer in FRE when a byte decodes to 0.
VAL_2:
    RTS

;; DEC(string) function: converts a hex string of 1 to 4 digits (0-9, A-F, spaces ignored) to an unsigned number
;; 0-65535. A fifth digit or any other character gives ILLEGAL QUANTITY; an empty or all-space string gives 0.
;; In: FAC1 = string descriptor
;; Out: FAC1 = value
;; Also: DEC (M128)
DCML:
    JSR LEN1
    STA INDEX2
    LDY #0
    STY INDEX2+1
    STY STRNG2
    STY STRNG2+1

;; Loop head of DEC: fetch the next string character, skipping spaces, until the whole length is used.
DEC010:
    CPY INDEX2
    BEQ DEC050
    JSR INDIN1_RAM1
    INY
    CMP #' '
    BEQ DEC010
    INC INDEX2+1
    LDX INDEX2+1
    CPX #5
    BEQ DECBAD
    CMP #'0'
    BCC DECBAD
    CMP #':'
    BCC DEC030
    CMP #'A'
    BCC DECBAD
    CMP #'G'
    BCS DECBAD
    SBC #7

;; Converts the digit character to 0-15 and shifts it into the 16-bit result in STRNG2.
DEC030:
    SBC #$2F
    ASL
    ASL
    ASL
    ASL
    LDX #4

;; Shifts one bit of the new digit into STRNG2/STRNG2+1 (four passes per digit).
DEC040:
    ASL
    ROL STRNG2
    ROL STRNG2+1
    DEX
    BNE DEC040
    BEQ DEC010

;; End of DEC: floats the 16-bit result.
DEC050:
    LDY STRNG2
    LDA STRNG2+1
    JMP NOSFLT

;; ILLEGAL QUANTITY exit for DEC.
DECBAD:
    JMP FCERR

;; PEEK(address) function: reads one byte from the bank selected by the BANK statement (CURRENT_BANK) using the
;; kernal's fetch routine. POKER (also LINNUM) is saved and restored because a statement may be using it.
;; In: FAC1 = address 0-65535
;; Out: FAC1 = byte value
PEEK:
    LDA POKER+1
    PHA
    LDA POKER
    PHA
    JSR CHKNUM
    JSR GETADR
    LDX CURRENT_BANK
    LDY #0
    LDA #POKER
    JSR _FETCH
    TAY
    PLA
    STA POKER
    PLA
    STA POKER+1
    JMP SNGFLT

;; POKE address,value statement: writes the byte into the bank in CURRENT_BANK using the kernal's stash routine. On
;; entry: TXTPTR at the arguments.
POKE:
    JSR GETNUM
    TXA
    LDY #0
    LDX #POKER
    STX _STASH_VECTOR
    LDX CURRENT_BANK
    JMP _STASH

;; ERR$(n) function: returns the text of BASIC error message n (1 to ERRLST, 41). It counts the message's printable
;; characters, allocates a string, then copies them with the end-of-message bit stripped. Out-of-range n gives ILLEGAL
;; QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = string descriptor (returns past the caller's numeric type check)
ERRD:
    JSR CONINT
    DEX
    TXA
    CMP #ERRLST
    BCS ERRERR
    JSR ERSTUP
    LDY #$FF
    LDX #0
ERRD_COUNT_CHAR:
    INX
ERRD_COUNT_NEXT:
    INY
    LDA (INDEX2),Y
    BMI ERRD_ALLOCATE
    CMP #$20
    BCC ERRD_COUNT_NEXT
    BCS ERRD_COUNT_CHAR
ERRD_ALLOCATE:
    TXA
    JSR STRSPA
    LDX #0
    LDY #$FF
    STA SW_ROM_RAM1
ERRD_COPY_CHAR:
    INY
    LDA (INDEX2),Y
    CMP #$20
    BCC ERRD_COPY_CHAR
    JSR SWAPXY
    PHA
    AND #$7F
    STA (DSCTMP+1),Y
    JSR SWAPXY
    INX
    PLA
    BPL ERRD_COPY_CHAR
    JMP CHRD1

;; ILLEGAL QUANTITY exit for ERR$.
ERRERR:
    JMP FCERR

;; Exchanges X and Y, leaving A and the stack untouched. ERR$ uses it to switch between its source and destination
;; indexes; sprite code elsewhere calls it too.
;; In: X, Y
;; Out: X = old Y, Y = old X
;; Keeps: A
SWAPXY:
    PHA
    TXA
    PHA
    TYA
    TAX
    PLA
    TAY
    PLA
    RTS

;; HEX$(n) function: returns a 4-character uppercase hex string for n in 0-65535. POKER is saved and restored.
;; In: FAC1 = n
;; Out: FAC1 = string descriptor (returns past the caller's numeric type check)
HEXD:
    JSR CHKNUM
    LDA POKER
    PHA
    LDA POKER+1
    PHA
    JSR GETADR
    LDA #4
    JSR STRSPA
    LDY #0
    LDA POKER+1
    STA SW_ROM_RAM1
    JSR HEXIT
    LDA POKER
    JSR HEXIT
    PLA
    STA POKER+1
    PLA
    STA POKER
    JMP CHRD1

;; Stores a byte as two hex digit characters into the new string at (DSCTMP+1),Y, high nibble first.
;; In: A = byte, Y = index into the string
;; Out: Y = Y + 2
HEXIT:
    PHA
    LSR
    LSR
    LSR
    LSR
    JSR DOHEX
    PLA

;; Stores the low nibble of A as one hex digit character at (DSCTMP+1),Y and advances Y.
;; In: A = value (low nibble used), Y = index
;; Out: Y = Y + 1
DOHEX:
    AND #$0F
    CMP #$0A
    BCC DOHEX_ADD_ZERO
    ADC #6
DOHEX_ADD_ZERO:
    ADC #'0'
    STA (DSCTMP+1),Y
    INY
    RTS

;; RGR(x) function: returns the current GRAPHIC mode 0-9 (the argument is ignored).
;; Out: FAC1 = mode
RGR:
    JSR CHKNUM
    JSR UNPACK_GRAPHM
    TAY
    JMP SNGFLT

;; Converts the packed graphic mode bits in _GRAPHM back to the GRAPHIC statement's mode number, adding 5 when the
;; 80-column screen is active. Also used by the graphics code.
;; Out: A = mode 0-9
UNPACK_GRAPHM:
    LDA _GRAPHM
    CLC
    ROL
    ROL
    ROL
    ADC #0
    BIT _MODE
    BPL UNPACK_GRAPHM_DONE
    ADC #5
UNPACK_GRAPHM_DONE:
    RTS

;; RCLR(n) function: returns a color source as a color number 1-16. n = 0 VIC background, 1 graphic foreground, 2
;; multicolor 1, 3 multicolor 2, 4 VIC border, 5 text color of the current screen, 6 the 8563 background (register
;; 26). 80-column values are translated from 8563 RGBI codes through _8563_UNADJUST. Other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = color 1-16
RCLR:
    JSR CONINT
    JSR PUT_IO_IN_MAP
    DEX
    BMI RCLR_VIC_BACKGROUND
    DEX
    BMI RCLR_FOREGROUND
    DEX
    BMI RCLR_MULTICOLOR_1
    DEX
    BMI RCLR_MULTICOLOR_2
    DEX
    BMI RCLR_VIC_BORDER
    DEX
    BMI RCLR_TEXT_COLOR
    DEX
    BMI RCLR_8563_BACKGROUND
    JMP FCERR
RCLR_VIC_BACKGROUND:
    LDA VIC_BACKGROUND
    AND #$7F
    JMP RCLR_FLOAT_COLOR
RCLR_FOREGROUND:
    LDA FOREGROUND
    JMP RCLR_FLOAT_COLOR
RCLR_MULTICOLOR_1:
    LDA MULTICOLOR_1
    JMP RCLR_FLOAT_COLOR
RCLR_MULTICOLOR_2:
    LDA MULTICOLOR_2
    JMP RCLR_FLOAT_COLOR
RCLR_VIC_BORDER:
    LDA VIC_BORDER
    JMP RCLR_FLOAT_COLOR
RCLR_TEXT_COLOR:
    LDA _TEXT_COLOR
    BIT _MODE
    BPL RCLR_FLOAT_COLOR
    BMI RCLR_UNADJUST_8563
RCLR_8563_BACKGROUND:
    LDA #26
    STA _8563_ADDR
    LDA _8563_DATA
RCLR_UNADJUST_8563:
    AND #$0F
    TAX
    LDA _8563_UNADJUST,X
RCLR_FLOAT_COLOR:
    AND #$0F
    TAY
    INY
    JMP SNGFLT

;; Table translating an 8563 RGBI color code (0-15) to the matching VIC color number (0-15), so 80-column colors
;; report the same numbers as 40-column ones.
_8563_UNADJUST:
    .byte $0,$C,$6,$E,$5,$D,$B,$3
    .byte $2,$A,$8,$4,$9,$7,$F,$1

;; JOY(n) function for joystick 1 or 2: returns 0 (centered) or a direction 1-8 (1 = up, counting clockwise), plus 128
;; when the fire button is pressed. Joystick 1 is read from the CIA 1 port B register and joystick 2 from port A, with
;; interrupts off and the keyboard lines set high while reading. A reading with opposite directions both active (low
;; nibble below 5) indexes the bytes before JOYTAB and returns a meaningless value.
;; In: FAC1 = n
;; Out: FAC1 = value
JOY:
    JSR CONINT
    DEX
    CPX #2
    BCS JOY_ERROR
    TXA
    EOR #1
    TAX
    PHP
    JSR PUT_IO_IN_MAP
    SEI
    LDA D1PRA
    PHA
    LDY #$FF
    STY D1PRA
JOY_READ_PORT:
    LDA D1PRA,X
    CMP D1PRA,X
    BNE JOY_READ_PORT
    TAX
    PLA
    STA D1PRA
    TXA
    PLP
    AND #$0F
    TAY
    LDA JOYTAB-5,Y
    TAY
    TXA
    AND #$10
    BNE JOY_FLOAT_RESULT
    TYA
    ORA #$80
    TAY
JOY_FLOAT_RESULT:
    JMP SNGFLT
JOY_ERROR:
    JMP FCERR

;; Table mapping the joystick's 4 direction bits (values 5-15) to JOY's direction numbers 0-8.
JOYTAB:
    .byte 4,2,3,0,6,8,7,0,5,1,0

;; POT(n) function: reads a paddle through SID. n = 1/2 are the X/Y paddles on control port 1, 3/4 those on port 2.
;; Selects the paddle pair through CIA 1 port A, waits for SID to sample, then adds 256 when that paddle's fire button
;; is pressed. Other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = value 0-255, or 256-511 with the button pressed
POT:
    JSR CHKCLS
    JSR CONINT
    DEX
    CPX #4
    BCS POT_ERROR
    JSR PUT_IO_IN_MAP
    LDY #0
    TXA
    LDX #$40
    LSR
    BCC POT_SELECT_PORT
    INY
POT_SELECT_PORT:
    LSR
    BCC POT_SELECT_PADDLES
    LDX #$80
POT_SELECT_PADDLES:
    STX POT_TEMP_1
    PHP
    SEI
    LDA D1PRA
    PHA
    STX D1PRA
    LDX #0
POT_SETTLE_DELAY:
    INX
    BNE POT_SETTLE_DELAY
POT_READ_SID:
    LDA SID+25,Y
    CMP SID+25,Y
    BNE POT_READ_SID
    STA POT_TEMP_2
    LDX #0
    BIT POT_TEMP_1
    BMI POT_BUTTON_MASK
    INX
POT_BUTTON_MASK:
    LDA #4
    DEY
    BMI POT_TEST_BUTTON
    ASL
POT_TEST_BUTTON:
    LDY #$FF
    STY D1PRA
    INY
    AND D1PRA,X
    BNE POT_RESTORE_KEYBOARD
    INY
POT_RESTORE_KEYBOARD:
    PLA
    STA D1PRA
    TYA
    LDY POT_TEMP_2
    PLP
    JMP NOSFLT

;; ILLEGAL QUANTITY exit shared by POT and PEN.
POT_ERROR:
    JMP FCERR

;; PEN(n) function for the light pen. n = 0/1 return the VIC pen X/Y position from the copy the IRQ handler latched (X
;; is doubled to 0-511), then clear it so a later read returns 0 until the pen triggers again; n = 2/3 return the 8563
;; pen column/row (registers 17/16); n = 4 returns 1 if the 8563 status shows a pen trigger, else 0. Positions are not
;; scaled. Other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = value
PEN:
    JSR CHKCLS
    JSR CONINT
    CPX #5
    BCS POT_ERROR
    CPX #2
    BCS PEN_8563
    LDY VIC_SAVE+19,X
    STY POT_TEMP_1
    LDA #0
    STA VIC_SAVE+19,X
    CPX #0
    BNE PEN_FLOAT_VIC
    ASL POT_TEMP_1
    ADC #0
PEN_FLOAT_VIC:
    LDY POT_TEMP_1
    JMP NOSFLT
PEN_8563:
    JSR PUT_IO_IN_MAP
    CPX #4
    BEQ PEN_8563_TRIGGER
    LDY #17
    CPX #2
    BEQ PEN_READ_8563_REG
    DEY
PEN_READ_8563_REG:
    STY _8563_ADDR
    LDY _8563_DATA
    JMP SNGFLT
PEN_8563_TRIGGER:
    LDA _8563_ADDR
    LDY #0
    AND #64
    BEQ PEN_FLOAT_TRIGGER
    INY
PEN_FLOAT_TRIGGER:
    JMP SNGFLT

;; POINTER(variable) function: returns the address in bank 1 of the variable's value (for a string, its descriptor). A
;; variable that does not exist is not created; the result is 0. PTRGET recognizes this caller by the return address
;; POINTER_RET and hands back the dummy pointer to ZERO. A name not starting with a letter gives SYNTAX ERROR.
;; Out: FAC1 = address or 0
POINTER:
    JSR CHRGET
    JSR CHKOPN
    JSR ISLETC
    BCC POINTER_ERR
    JSR PTRGET
    TAX
    TYA
    PHA
    JSR CHKCLS
    TXA
    TAY
    PLA
    CMP #>ZERO
    BNE POINTER_FLOAT_ADDRESS
    LDA #0
    TAY
POINTER_FLOAT_ADDRESS:
    JMP NOSFLT

;; SYNTAX ERROR exit for POINTER.
POINTER_ERR:
    JMP SNERR

;; RSPRITE(sprite,n) function, sprite 1-8. n = 0 enabled, 1 color (1-16), 2 background priority bit, 3 X expansion, 4
;; Y expansion, 5 multicolor; all but n = 1 return 0 or 1, read from the VIC register named in RSPMOD. In -02
;; (REVISION = 2) the range check accepted sprite numbers 1-16, reading registers and masks beyond sprite 8 (release
;; note 13).
;; Out: FAC1 = value
RSPRITE:
    JSR CONINT
    DEX
.if REVISION = 2
    CPX #16
.else
    CPX #8
.endif
    BCS RSPRITE_ERROR
    TXA
    PHA
    JSR CHKCOM
    JSR GETBYT
    JSR CHKCLS
    CPX #6
    BCS RSPRITE_ERROR
    PLA
    TAY
    JSR PUT_IO_IN_MAP
    LDA VIC+39,Y
    AND #$0F
    CLC
    ADC #1
    CPX #1
    BEQ RSPRITE_FLOAT_RESULT
    LDA RSPMOD,X
    TAX
    LDA SBITS,Y
    AND VIC,X
    BEQ RSPRITE_FLOAT_RESULT
    LDA #1
RSPRITE_FLOAT_RESULT:
    TAY
    JMP SNGFLT
RSPRITE_ERROR:
    JMP FCERR

;; Table of VIC register offsets RSPRITE reads for argument 0-5 (enable, color, priority, X expand, Y expand,
;; multicolor); the color entry is unused because n = 1 is handled separately.
RSPMOD:
    .byte 21,39,27,29,23,28

;; RSPCOLOR(n) function: returns sprite multicolor register 1 or 2 as a color 1-16; other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = color
RSPCOLOR:
    JSR CHKCLS
    JSR CONINT
    DEX
    CPX #2
    BCS RSPCOLOR_ERROR
    JSR PUT_IO_IN_MAP
    LDA VIC+37,X
    AND #$0F
    TAY
    INY
    JMP SNGFLT
RSPCOLOR_ERROR:
    JMP FCERR

;; BUMP(n) function: returns the sprite collision bits gathered by the IRQ handler, n = 1 sprite-sprite, n = 2
;; sprite-background, and clears them so the next call reports only new collisions.
;; In: FAC1 = n
;; Out: FAC1 = bit mask 0-255
BUMP:
    JSR CHKCLS
    JSR CONINT
    DEX
    CPX #2
    BCS BUMP_ERROR
    SEI
    LDY VIC_SAVE+17,X
    LDA #0
    STA VIC_SAVE+17,X
    CLI
    JMP SNGFLT
BUMP_ERROR:
    JMP FCERR

;; RSPPOS(sprite,n) function, sprite 1-8: n = 0 X position (0-511, including the MSB bit), 1 Y position, 2 the MOVSPR
;; speed. Positions come from the VIC_SAVE copy and are not scaled. In -02 (REVISION = 2) sprite numbers 1-16 were
;; accepted (release note 13).
;; Out: FAC1 = value
RSPPOS:
    JSR CONINT
    DEX
.if REVISION = 2
    CPX #16
.else
    CPX #8
.endif
    BCS RSPPOS_ERROR
    TXA
    PHA
    JSR CHKCOM
    JSR GETBYT
    JSR CHKCLS
    CPX #3
    BCS RSPPOS_ERROR
    PLA
    TAY
    CPX #2
    BNE RSPPOS_POSITION
    LDX SPROFF,Y
    LDY SPRITE_DATA,X
    JMP SNGFLT
RSPPOS_POSITION:
    SEI
    LDA SBITS,Y
    AND VIC_SAVE+16
    BEQ RSPPOS_PUSH_X_MSB
    LDA #1
RSPPOS_PUSH_X_MSB:
    PHA
    TYA
    ASL
    TAY
    TXA
    LSR
    BCC RSPPOS_READ_LOW
    INY
    PLA
    LDA #0
    PHA
RSPPOS_READ_LOW:
    LDA VIC_SAVE,Y
    CLI
    TAY
    PLA
    JMP NOSFLT
RSPPOS_ERROR:
    JMP FCERR

;; XOR(a,b) function: exclusive OR of two unsigned 16-bit values (0-65535 each). POKER is saved and restored.
;; In: FAC1 = first argument, TXTPTR at the comma
;; Out: FAC1 = result 0-65535
XOR:
    LDA POKER
    PHA
    LDA POKER+1
    PHA
    JSR CHKNUM
    JSR GETADR
    PHA
    TYA
    PHA
    JSR COMWRD
    JSR CHKCLS
    PLA
    EOR POKER
    TAY
    PLA
    EOR POKER+1
    JSR NOSFLT
    PLA
    STA POKER+1
    PLA
    STA POKER
    RTS

;; RWINDOW(n) function: n = 0 returns the window's bottom row minus its top row, n = 1 its right column minus its left
;; column (so a full 40-column screen gives 24 and 39, one less than the line and column counts the manual describes),
;; n = 2 returns 40 or 80 for the active screen. Other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = value
RWINDOW:
    JSR CHKCLS
    JSR CONINT
    CPX #2
    BEQ RWINDOW_SCREEN_WIDTH
    BCS RWINDOW_ERROR
    CPX #0
    BNE RWINDOW_WIDTH
    LDA _SCREEN_BOTTOM
    SEC
    SBC _SCREEN_TOP
    BCS RWINDOW_FLOAT_RESULT
RWINDOW_WIDTH:
    LDA _SCREEN_RIGHT
    SEC
    SBC _SCREEN_LEFT
    BCS RWINDOW_FLOAT_RESULT
RWINDOW_SCREEN_WIDTH:
    LDA #40
    BIT _MODE
    BPL RWINDOW_FLOAT_RESULT
    LDA #80
RWINDOW_FLOAT_RESULT:
    TAY
    JMP SNGFLT
RWINDOW_ERROR:
    JMP FCERR

;; RND(x) function. x < 0 reseeds the generator from x itself, x > 0 returns the next pseudo-random number from the
;; seed in RNDX, and x = 0 builds the number from the CIA 1 timer A and B counters. The result is between 0 and 1 and
;; becomes the new seed.
;; In: FAC1 = x
;; Out: FAC1 = random number, RNDX = same value
RND:
    JSR SIGN

;; RND after the sign test; also reached through the JRND_0 jump-table entry. On entry: A and flags = sign of FAC1 as
;; returned by SIGN.
RND_0:
    BMI RND1
    BNE QSETNR
    JSR PUT_IO_IN_MAP
    LDA D1PRA+6
    STA FACHO
    LDA D1PRA+7
    STA FACMO
    LDA D1PRA+4
    STA FACMOH
    LDA D1PRA+5
    STA FACLO
    JMP STRNEX

;; RND with a positive argument: loads the last seed and computes seed * RMULC + RADDC.
QSETNR:
    LDA #<RNDX
    LDY #>RNDX
    JSR MOVFM
    LDA #<RMULC
    LDY #>RMULC
    JSR ROMMLT
    LDA #<RADDC
    LDY #>RADDC
    JSR ROMADD

;; Scrambles FAC1 by swapping its first and last mantissa bytes and its two middle ones (used directly for a negative
;; argument).
RND1:
    LDX FACLO
    LDA FACHO
    STA FACLO
    STX FACHO
    LDX FACMOH
    LDA FACMO
    STA FACMOH
    STX FACMO

;; Common end of RND: makes FAC1 positive with exponent $80 (the old exponent is shifted in as the rounding byte),
;; normalizes it and stores it into RNDX.
STRNEX:
    LDA #0
    STA FACSGN
    LDA FACEXP
    STA FACOV
    LDA #128
    STA FACEXP
    JSR NORMAL
    LDX #<RNDX
    LDY #>RNDX
    JMP MOVMF

;; RND multiplier constant, 11879546 in 5-byte floating point.
RMULC:
    .byte 152,53,68,122,0

;; RND addend constant, about 3.9276777E-8 in 5-byte floating point.
RADDC:
    .byte 104,40,177,70,0

;; Floating point -32768, the one value at or beyond 32768 in magnitude that AYINT accepts.
N32768:
    .byte 144,128,0,0,0

;; Converts FAC1 to a signed 16-bit integer (-32768 to 32767, else ILLEGAL QUANTITY). Its address is installed in the
;; ADRAY1 vector for machine-language use.
;; In: FAC1
;; Out: A = high byte, Y = low byte
FLPINT:
    JSR AYINT
    LDA FACMO
    LDY FACLO
    RTS

;; Advances TXTPTR, evaluates an expression and converts it to a non-negative integer; used for array subscripts.
;; Out: FACMO/FACLO = integer (high/low)
INTIDX:
    JSR CHRGET
    JSR FRMEVL

;; Converts FAC1 to an integer 0-32767; a negative or string value gives an error (ILLEGAL QUANTITY or TYPE MISMATCH).
;; In: FAC1
;; Out: FACMO/FACLO = integer (high/low)
POSINT:
    JSR CHKNUM
    LDA FACSGN
    BMI NONONO

;; Converts FAC1 to a signed 16-bit integer, giving ILLEGAL QUANTITY outside -32768 to 32767. Also reached through the
;; JAYINT jump-table entry.
;; In: FAC1
;; Out: FACMO/FACLO = integer (high/low)
AYINT:
    LDA FACEXP
    CMP #144
    BCC QINTGO
    LDA #<N32768
    LDY #>N32768
    JSR FCOMP

;; Error test shared by POSINT and AYINT: zero continues to QINT, otherwise ILLEGAL QUANTITY.
NONONO:
    BEQ QINTGO
    JMP FCERR

;; Tail jump to QINT.
QINTGO:
    JMP QINT

;; Floats an unsigned 16-bit integer into FAC1. Most numeric functions in this chunk return through it or SNGFLT.
;; In: A = high byte, Y = low byte
;; Out: FAC1 = value 0-65535
NOSFLT:
    JSR STOINT
    SEC
    JMP FLOATC

;; POS(x) function: returns the cursor column inside the current window, read with the kernal PLOT call; the argument
;; is ignored.
;; Out: FAC1 = column
POS:
    SEC
    JSR K_JPLOT

;; Floats an unsigned byte into FAC1.
;; In: Y = value 0-255
;; Out: FAC1 = value
SNGFLT:
    LDA #0
    JMP GIVAYF

;; Checks that a program is running; in direct mode gives ILLEGAL DIRECT. Used by DEF, GET, INPUT, TRAP and RESUME.
;; In: RUNMOD
ERRDIR:
    BIT RUNMOD
    BMI STORTS
    LDX #ERRID
    .byte $2C

;; Gives UNDEF'D FUNCTION (FN called before its DEF).
ERRGUF:
    LDX #ERRUF
    JMP ERROR

;; Places a 16-bit integer in the FAC1 mantissa and marks the value numeric, as the first step of floating it.
;; In: A = high byte, Y = low byte
;; Out: X = $90 (exponent for FLOATC)
STOINT:
    LDX #0
    STX VALTYP
    STA FACHO
    STY FACHO+1
    LDX #$90

;; Shared RTS.
STORTS:
    RTS

;; Checks that BASIC is in direct mode; inside a running program it gives the direct-mode-only error (ERROID). Used by
;; AUTO, RENUMBER and DELETE.
;; In: RUNMOD
ERRIND:
    BIT RUNMOD
    BMI ERRIND_IN_PROGRAM
    RTS
ERRIND_IN_PROGRAM:
    LDX #ERROID
    JMP ERROR

;; DEF FNname(variable)=expression statement (program mode only). It finds or creates the function's entry and stores
;; five bytes in it: the text pointer to the formula, the pointer to the argument variable and the first formula
;; character; then it skips the rest of the statement like DATA. Only numeric functions with one numeric argument are
;; possible. On entry: TXTPTR at the FN token.
DEF:
    JSR GETFNM
    JSR ERRDIR
    JSR CHKOPN
    LDA #$80
    STA SUBFLG
    JSR PTRGET
    JSR CHKNUM
    JSR CHKCLS
    LDA #EQULTK
    JSR SYNCHR
    PHA
    LDA VARPNT+1
    PHA
    LDA VARPNT
    PHA
    LDA TXTPTR+1
    PHA
    LDA TXTPTR
    PHA
    JSR DATA
    JMP DEFFIN

;; Checks for the FN token and finds or creates the function's entry (a variable whose name has the high bit set)
;; through PTRGT2. A string function name gives TYPE MISMATCH.
;; Out: DEFPNT = address of the entry's value
GETFNM:
    LDA #FNTK
    JSR SYNCHR
    ORA #$80
    STA SUBFLG
    JSR PTRGT2
    STA DEFPNT
    STY DEFPNT+1
    JMP CHKNUM

;; Evaluates FNname(argument) inside an expression. It saves the argument variable's current value on the stack,
;; stores the argument in it, evaluates the stored formula with TXTPTR pointed at it, then restores TXTPTR and the
;; variable. A function that was never defined gives UNDEF'D FUNCTION; extra text after the formula gives SYNTAX
;; ERROR.
;; Out: FAC1 = result
;; Also: FN (M128)
FNDOER:
    JSR GETFNM
    LDA DEFPNT+1
    PHA
    LDA DEFPNT
    PHA
    JSR PARCHK
    JSR CHKNUM
    PLA
    STA DEFPNT
    PLA
    STA DEFPNT+1
    LDY #2
    JSR INDDEF
    STA VARPNT
    TAX
    INY
    JSR INDDEF
    BEQ ERRGUF
    STA VARPNT+1
    INY

;; Loop in FNDOER that pushes the argument variable's five value bytes from bank 1.
DEFSTF:
    LDA #VARPNT
    JSR INDSUB_RAM1
    PHA
    DEY
    BPL DEFSTF
    LDY VARPNT+1
    STA SW_ROM_RAM1
    JSR MOVMF
    LDA TXTPTR+1
    PHA
    LDA TXTPTR
    PHA
    JSR INDDEF
    STA TXTPTR
    INY
    JSR INDDEF
    STA TXTPTR+1
    LDA VARPNT+1
    PHA
    LDA VARPNT
    PHA
    JSR FRMNUM
    PLA
    STA DEFPNT
    PLA
    STA DEFPNT+1
    JSR CHRGOT
    BEQ FNDOER_RESTORE_TXTPTR
    JMP SNERR
FNDOER_RESTORE_TXTPTR:
    PLA
    STA TXTPTR
    PLA
    STA TXTPTR+1

;; Pops five bytes from the stack and stores them at (DEFPNT) in bank 1: DEF uses it to store the definition, FNDOER
;; to restore the argument variable. On entry: DEFPNT = destination, stack = five bytes.
DEFFIN:
    LDY #0
    STA SW_ROM_RAM1
DEFFIN_STORE_BYTE:
    PLA
    STA (DEFPNT),Y
    INY
    CPY #5
    BNE DEFFIN_STORE_BYTE
    RTS

;; STR$(n) function: formats the number as PRINT would (into the buffer at LOFBUF) and makes a string of it.
;; In: FAC1 = n
;; Out: FAC1 = string descriptor (returns past the caller's numeric type check)
STRD:
    JSR CHKNUM
    LDY #0
    JSR FOUTC
    PLA
    PLA

;; Makes a temporary string from the number text in the buffer at LOFBUF; used by STR$ and by TI$.
;; Out: FAC1 = string descriptor
TIMSTR:
    LDA #<LOFBUF
    LDY #>LOFBUF
    JMP STRLIT

;; CHR$(n) function: returns a one-character string with code n (0-255).
;; In: FAC1 = n
;; Out: FAC1 = string descriptor (returns past the caller's numeric type check)
CHRD:
    JSR CONINT
    TXA
    PHA
    LDA #1
    JSR STRSPA
    PLA
    LDY #0
    STA SW_ROM_RAM1
    STA (DSCTMP+1),Y

;; Common exit of the string functions: drops the function dispatcher's return address, so the numeric type check
;; after the call is skipped, and makes the temporary descriptor from DSCTMP via PUTNEW.
CHRD1:
    PLA
    PLA
    JMP PUTNEW

;; LEFT$(string,n) function: the first n characters, or the whole string when n is at least its length.
;; Out: FAC1 = string descriptor
LEFTD:
    JSR PREAM
    PHA
    JSR INDDPT
    STA SYNTMP
    PLA
    CMP SYNTMP
    TYA

;; Common part of LEFT$, RIGHT$ and MID$: with carry set it takes the whole source string, otherwise X characters
;; starting at offset A. It allocates the new string, frees the source, copies the characters and makes a temporary
;; descriptor.
;; In: carry, A = offset, X = length, DSCPNT = source descriptor
RLEFT:
    BCC RLEFT_PUSH_OFFSET
    JSR INDDPT
    TAX
    TYA
RLEFT_PUSH_OFFSET:
    PHA

;; Entry of RLEFT with the offset on the stack and the length in X.
RLEFT2:
    TXA

;; Entry of RLEFT with the offset on the stack and the length in A.
RLEFT3:
    PHA
    JSR STRSPA
    LDA DSCPNT
    LDY DSCPNT+1
    JSR FRETMP
    PLA
    TAY
    PLA
    CLC
    ADC INDEX
    STA INDEX
    BCC RLEFT3_COPY
    INC INDEX+1
RLEFT3_COPY:
    TYA
    JSR MOVDO
    JMP PUTNEW

;; RIGHT$(string,n) function: the last n characters, or the whole string when n is at least its length.
;; Out: FAC1 = string descriptor
RIGHTD:
    JSR PREAM
    PHA
    JSR INDDPT
    STA SYNTMP
    PLA
    CLC
    SBC SYNTMP
    EOR #$FF
    JMP RLEFT

;; MID$(string,start[,length]) function: up to length characters (default 255) from position start; a start beyond the
;; end gives an empty string and start 0 gives ILLEGAL QUANTITY.
;; Out: FAC1 = string descriptor
MIDD:
    LDA #255
    STA FACLO
    JSR CHRGOT
    CMP #')'
    BEQ MIDD_GOT_LENGTH
    JSR CHKCOM
    JSR GETBYT
MIDD_GOT_LENGTH:
    JSR PREAM
    BEQ GOFUC
    DEX
    TXA
    PHA
    LDX #0
    PHA
    JSR INDDPT
    STA SYNTMP
    PLA
    CLC
    SBC SYNTMP
    BCS RLEFT2
    EOR #$FF
    CMP FACLO
    BCC RLEFT3
    LDA FACLO
    BCS RLEFT3

;; Parameter setup for LEFT$, RIGHT$ and MID$: checks the closing parenthesis, takes the string descriptor and byte
;; argument that the dispatcher pushed, and drops the dispatcher's return address so the function returns straight to
;; the expression evaluator.
;; Out: DSCPNT = string descriptor address, A = X = byte argument, Y = 0, zero = set when the argument is 0
PREAM:
    JSR CHKCLS
    PLA
    TAY
    PLA
    STA JMPER+1
    PLA
    PLA
    PLA
    TAX
    PLA
    STA DSCPNT
    PLA
    STA DSCPNT+1
    LDA JMPER+1
    PHA
    TYA
    PHA
    LDY #0
    TXA
    RTS

;; LEN(string) function.
;; In: FAC1 = string descriptor
;; Out: FAC1 = length
LEN:
    JSR LEN1
    JMP SNGFLT

;; Frees the string in FAC1 and marks the result numeric.
;; In: FAC1 = string descriptor
;; Out: A = Y = length, zero = set for an empty string, INDEX = string address
LEN1:
    JSR FRESTR
    LDX #0
    STX VALTYP
    TAY
    RTS

;; ASC(string) function: code of the first character; an empty string returns 0 rather than an error.
;; In: FAC1 = string descriptor
;; Out: FAC1 = value
ASC:
    JSR LEN1
    BEQ ASC_FLOAT_RESULT
    LDY #0
    JSR INDIN1_RAM1
    TAY
ASC_FLOAT_RESULT:
    JMP SNGFLT

;; ILLEGAL QUANTITY exit for MID$.
GOFUC:
    JMP FCERR

;; Saves FAC1's descriptor pointer in DSCPNT and allocates string space.
;; In: A = length, FACMO = current descriptor address
;; On exit: As STRSPA.
STRINI:
    LDX FACMO
    LDY FACMO+1
    STX DSCPNT
    STY DSCPNT+1

;; Allocates string space in bank 1 (garbage collecting if needed, OUT OF MEMORY if impossible) and records it in
;; DSCTMP.
;; In: A = length
;; Out: DSCTMP = length, DSCTMP+1/+2 = address, X/Y = address (low/high)
STRSPA:
    JSR GETSPA
    STX DSCTMP+1
    STY DSCTMP+2
    STA DSCTMP
    RTS

;; Makes a temporary string from text in bank 0 that ends at a zero byte or a quote. The characters are always copied
;; into bank 1 string space.
;; In: A/Y = text address (low/high)
;; Out: FAC1 = string descriptor, STRNG2 = address of the terminator (past it when it was a quote)
STRLIT:
    LDX #'"'
    STX CHARAC
    STX ENDCHR

;; STRLIT with caller-chosen terminators in CHARAC and ENDCHR (besides zero); used by the INPUT/READ data scanner.
;; In: A/Y = text address, CHARAC, ENDCHR = terminators
STRLT2:
    STA STRNG1
    STY STRNG1+1
    STA DSCTMP+1
    STY DSCTMP+2
    LDY #255

;; Scan loop of STRLIT that counts characters up to a terminator.
STRGET:
    INY
    JSR INDST1
    BEQ STRFI1
    CMP CHARAC
    BEQ STRFIN
    CMP ENDCHR
    BNE STRGET

;; STRLIT found a terminator; a quote is stepped over.
STRFIN:
    CMP #'"'
    BEQ STRFI2

;; STRLIT ended at a zero byte or non-quote terminator.
STRFI1:
    CLC

;; Records the length and computes STRNG2.
STRFI2:
    STY DSCTMP
    TYA
    ADC STRNG1
    STA STRNG2
    LDX STRNG1+1
    BCC STRST2
    INX

;; Stores the high byte of STRNG2.
STRST2:
    STX STRNG2+1
    TYA

;; Copies a string of known length from bank 0 into new string space and makes a temporary descriptor; used directly
;; by the sprite code.
;; In: A = length, STRNG1 = text address in bank 0
;; Out: FAC1 = string descriptor
STRLIT_1:
    JSR STRINI
    TAY
    BEQ PUTNEW
    PHA
STRLIT_COPY_CHAR:
    DEY
    JSR INDST1
    STA SW_ROM_RAM1
    STA (FRESPC),Y
    TYA
    BNE STRLIT_COPY_CHAR
    PLA
    JSR MVDONE

;; Copies the descriptor in DSCTMP into the next free temporary descriptor and makes it FAC1's value. When all three
;; temporaries are in use it gives STRING TOO COMPLEX.
;; In: DSCTMP
;; Out: FACMO/FACMO+1 = descriptor address, VALTYP = $FF, LASTPT = this temporary
PUTNEW:
    LDX TEMPPT
    CPX #TEMPST+STRSIZ+STRSIZ+STRSIZ
    BNE PUTNEW_STORE_TEMP
    LDX #ERRST
    JMP ERROR
PUTNEW_STORE_TEMP:
    LDA DSCTMP
    STA 0,X
    LDA DSCTMP+1
    STA 1,X
    LDA DSCTMP+2
    STA 2,X
    LDY #0
    STX FACMO
    STY FACMO+1
    STY FACOV
    DEY
    STY VALTYP
    STX LASTPT
    INX
    INX
    INX
    STX TEMPPT
    RTS

;; String concatenation for +, entered from the evaluator with the left string in FAC1. It evaluates the right term,
;; checks the combined length (over 255 gives STRING TOO LONG), copies both strings into new space, frees both
;; operands and continues the expression at TSTOP.
CAT:
    LDA FACLO
    PHA
    LDA FACMO
    PHA
    JSR EVAL
    JSR CHKSTR
    PLA
    STA STRNG1
    PLA
    STA STRNG1+1
    LDY #0
    JSR INDST1_RAM1
    STA SYNTMP
    JSR INDFMO
    CLC
    ADC SYNTMP
    BCC SIZEOK
    JMP ERRLEN

;; CAT after the length check: allocates and copies.
SIZEOK:
    JSR STRINI
    JSR MOVINS
    LDA DSCPNT
    LDY DSCPNT+1
    JSR FRETMP
    JSR MOVDO
    LDA STRNG1
    LDY STRNG1+1
    JSR FRETMP
    JSR PUTNEW
    JMP TSTOP

;; Copies the string whose descriptor is at STRNG1 (bank 1) to FRESPC and advances FRESPC.
;; In: STRNG1 = descriptor address
MOVINS:
    LDY #0
    JSR INDST1_RAM1
    PHA
    INY
    JSR INDST1_RAM1
    TAX
    INY
    JSR INDST1_RAM1
    TAY
    PLA

;; Copies A bytes from X/Y to FRESPC (falls into MOVDO).
;; In: A = length, X/Y = source (low/high)
MOVSTR:
    STX INDEX
    STY INDEX+1

;; Copies A bytes from (INDEX) in bank 1 to (FRESPC) and advances FRESPC.
;; In: A = length, INDEX = source
MOVDO:
    TAY
    BEQ MVDONE
    PHA

;; Copy loop of MOVDO, last byte first.
MOVLP:
    DEY
    JSR INDIN1_RAM1
    STA (FRESPC),Y
    TYA
    BNE MOVLP
    PLA

;; Advances FRESPC by A.
;; In: A = byte count
MVDONE:
    CLC
    ADC FRESPC
    STA FRESPC
    BCC MVSTRT
    INC FRESPC+1

;; Shared RTS.
MVSTRT:
    RTS

;; Evaluates an expression that must be a string and frees it. On exit: As FRETMP.
FRMSTR:
    JSR FRMEVL

;; Checks that FAC1 holds a string (TYPE MISMATCH otherwise) and frees it. On exit: As FRETMP.
FRESTR:
    JSR CHKSTR

;; Frees the string whose descriptor FAC1 points to. On exit: As FRETMP.
FREFAC:
    LDA FACMO
    LDY FACMO+1

;; Frees a string: if the descriptor is the last temporary it is released, and the string's bytes in string space are
;; marked as garbage; if they are the lowest in string space FRETOP is raised past them at once.
;; In: A/Y = descriptor address (low/high)
;; Out: A = length, X/Y = string address (low/high), INDEX = string address
FRETMP:
    STA INDEX
    STY INDEX+1
    JSR FRETMS
    BNE FRE02
    JSR STRADJ
    BCC FRE02
    DEY
    LDA #$FF
    STA SW_ROM_RAM1
    STA (INDEX),Y
    DEY
    TXA
    STA (INDEX),Y
    PHA
    EOR #$FF
    SEC
    ADC INDEX
    LDY INDEX+1
    BCS RES00
    DEY

;; FRETMP: INDEX set back to the start of the freed string; checks whether it sits at FRETOP.
RES00:
    STA INDEX
    STY INDEX+1
    TAX
    PLA
    CPY FRETOP+1
    BNE FRERTS
    CPX FRETOP
    BNE FRERTS
    PHA
    SEC
    ADC FRETOP
    STA FRETOP
    BCC RES00_ADD_ONE
    INC FRETOP+1
RES00_ADD_ONE:
    INC FRETOP
    BNE FREPLA
    INC FRETOP+1

;; Pulls the length into A and returns.
FREPLA:
    PLA
    RTS

;; Reads the descriptor at INDEX.
;; In: INDEX = descriptor address
;; Out: A = length, X/Y = string address, INDEX = string address
FRE02:
    LDY #0
    JSR INDIN1_RAM1
    PHA
    INY
    JSR INDIN1_RAM1
    TAX
    INY
    JSR INDIN1_RAM1
    TAY
    STX INDEX
    STY INDEX+1
    PLA
    RTS

;; If A/Y is the most recently allocated temporary descriptor (LASTPT), releases it by moving TEMPPT and LASTPT back.
;; In: A/Y = descriptor address
;; Out: zero = set (Y = 0) when released
FRETMS:
    CPY LASTPT+1
    BNE FRERTS
    CMP LASTPT
    BNE FRERTS
    STA TEMPPT
    SBC #STRSIZ
    STA LASTPT
    LDY #0

;; Shared RTS.
FRERTS:
    RTS

;; Advances TXTPTR, then reads a byte expression (GETBYT). On exit: As GETBYT.
GTBYTC:
    JSR CHRGET

;; Evaluates a numeric expression that must be 0-255 (ILLEGAL QUANTITY otherwise).
;; Out: X = value, A = character at TXTPTR with flags as CHRGOT
GETBYT:
    JSR FRMNUM

;; Converts FAC1 to a byte 0-255.
;; In: FAC1
;; Out: X = value, A = character at TXTPTR with flags as CHRGOT
CONINT:
    JSR POSINT
    LDX FACMO
    BNE GO_FCERR
    LDX FACLO
    JMP CHRGOT

;; Reads address,byte arguments as for POKE and WAIT.
;; Out: POKER = address, X = byte
GETNUM:
    JSR FRMNUM
    JSR GETADR

;; Checks for a comma, then reads a byte expression. On exit: As GETBYT.
COMBYT:
    JSR CHKCOM
    JMP GETBYT

;; Checks for a comma, then reads a 16-bit expression. On exit: As GETADR.
COMWRD:
    JSR CHKCOM

;; Evaluates a numeric expression as an unsigned 16-bit value. On exit: As GETADR.
GETWRD:
    JSR FRMNUM

;; Converts FAC1 to an unsigned 16-bit integer 0-65535 (ILLEGAL QUANTITY otherwise). Also reached through the JGETADR
;; jump-table entry.
;; In: FAC1
;; Out: A = high byte, Y = low byte, POKER = value
GETADR:
    LDA FACSGN
    BMI GO_FCERR

;; Converts FAC1 to a 16-bit value accepting -65535 to 65535; negative values come out in two's complement. Used for
;; graphics coordinates.
;; In: FAC1
;; Out: A = high byte, Y = low byte, POKER = value
GETSAD:
    LDA FACEXP
    CMP #145
    BCS GO_FCERR
    JSR QINT
    LDA FACMO
    LDY FACMO+1
    STY POKER
    STA POKER+1
    RTS

;; ILLEGAL QUANTITY exit for the integer readers.
GO_FCERR:
    JMP FCERR
