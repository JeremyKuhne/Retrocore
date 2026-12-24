; retrocore: style=strict
;; The Monitor's registers, $A2A3-$A4E5: the T, S and "=" commands, and the registers shown after a BRK and by
;; Control-E.

.if ROM_VERSION != 0
;; Installs the Monitor's desk accessories again when they were, for code that starts the Desk Manager again. ROM 03
;; also does so when `SettingAccessories` is not 0.
.proc ReinstallAccessories
    php
    sep #%00110000
    lda AccessoryFlags
.if ROM_VERSION = 3
    tax
    lda SettingAccessories
    beq CheckWanted
    txa

    ;; Adds them.
    Install:
    and #<~ACCESSORIES_IN_LIST
    sta AccessoryFlags
    jsr InstallAccessories::Add
    plp
    rtl

    ;; Without the setting, only when the "#" command has asked for them.
    CheckWanted:
    txa
    bmi Install
.else
    bpl Done
    and #<~ACCESSORIES_IN_LIST
    sta AccessoryFlags
    jsr InstallAccessories
.endif

    ;; Returns far.
    Done:
    plp
    rtl
.endproc

;; Turns a digit into a hexadecimal character.
;; In: A = the digit in bits 0-3
;; Out: A = its character
;; Keeps: X, Y
.proc HexDigitCharacter
    and #%00001111
    ora #'0'
    cmp #'9' + 1
    bcc Done
    adc #'A' - '9' - 2

    ;; Returns the character.
    Done:
    rts
.endproc
.endif

.if ROM_VERSION = 3
.include "Stepping.asm"
.else
;; Runs the T command (function $86): a debugger's, through <TraceVector>, or else prints "Trace".
;; Entry:
;;   Message = prints message A when the carry is set
.proc Trace
    jsl TraceVector
    lda #MESSAGE_TRACE

    ;; Prints message A when the carry is set.
    ;; In: A = the message's number, carry = set to print it
    Message:
    bcc Done
    jsr PrintMessage

    ;; Returns.
    Done:
    rts
.endproc

;; Runs the S command (function $87): a debugger's, through <StepVector>, or else prints "Step".
.proc Step
    jsl StepVector
    lda #MESSAGE_STEP
    bra Trace::Message
.endproc
.endif

; What the "=" command makes of the registers' places in <CommandCharacters>.

;; The registers of 16 bits: A, X, Y, S and D, first in <CommandCharacters>.
WIDE_REGISTERS = 5

.if ROM_VERSION = 3
;; V, for the program's screen, in <CommandCharacters>.
COMMAND_SCREEN = 16

;; T, for the time, in <CommandCharacters>.
COMMAND_TIME = 17
.else
;; T, for the time, in <CommandCharacters>.
COMMAND_TIME = 15
.endif

;; The registers from this offset at <SavedAccumulator> up are flags, but for F.
FIRST_FLAG = SavedLanguageBank - SavedAccumulator

;; Runs the "=" command (function $89): sets the register the character after it names, shows or sets the time (T), or
;; converts the number before it (a return) or after it to decimal or hexadecimal.
;;
;; The number for a register is <Address2>, and its high word <NumberHigh>.
;; Entry:
;;   Leave = takes the function's and <Apple2gsMonitor:CallFirmware>'s returns off the stack, and goes back to the
;;     Monitor's command line
.proc SetValue
    ldy CommandPosition

    ;; Skips blanks.
    SkipBlank:
    lda InputBuffer,y
    cmp #' '
    bne Found
    iny
    bne SkipBlank

    ;; The character after "=": a register's name, T or a return.
    Found:
    iny
    sty CommandPosition
    ldx #COMMAND_CHARACTERS - 1

    ;; Looks for it in <CommandCharacters>.
    CompareName:
    cmp l:FIRMWARE_BANK + CommandCharacters,x
    beq Named
    dex
    bpl CompareName

    ; Not a name: a decimal number, to convert to hexadecimal.
    dey

    ;; Skips blanks.
    SkipNumberBlank:
    lda InputBuffer,y
    cmp #' '
    bne Sign
    iny
    bra SkipNumberBlank

    ;; A sign makes it a signed number: V clear.
    Sign:
    sep #%01000000
    cmp #'+'
    beq Signed
    cmp #'-'
    bne Convert

    ;; With a sign.
    Signed:
    clv

    ;; Converts the decimal number at Y with the Toolbox, and prints it.
    Convert:
    jsr PushZeros
    sep #%00110000

    ; The number's address in page two, and its length: up to the first character that is no digit.
    lda #>InputBuffer
    pha
    phy
    ldx #0

    ;; Counts a character.
    CountDigit:
    inx
    iny
    lda InputBuffer,y
    cmp #KEY_RETURN | $80
    beq CallTool
    eor #'0'
    cmp #10
    bcc CountDigit

    ;; Pushes the length and whether it is signed.
    CallTool:
    rep #%00110000
    .a16
    .i16
    phx
    bvc PushSigned
    pea 0
    bra ReadDecimal

    ;; It is signed.
    PushSigned:
    pea 1

    ;; Calls the Toolbox, and prints the four bytes it leaves.
    ReadDecimal:
    ldx #TOOL_DEC_TO_LONG
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    lda #MESSAGE_HEX
    jsr PrintMessage
    lda 3,s
    tax
    lda 4,s
    jsr PrintHexYX::AX
    plx
    pla
    jsr PrintHexYX::AX
    pla
    pla

    ;; Ends the line, and goes to the Monitor.
    EndLine:
.if ROM_VERSION = 3
    jsr EndListLine
.else
    jsr PrintReturnBlank
.endif

    ;; Takes the function's and <Apple2gsMonitor:CallFirmware>'s returns off the stack, and goes back to the Monitor's
    ;; command line.
    Leave:
    ldx #STACKED_BY_CALL

    ;; Takes one byte.
    DropByte:
    pla
    dex
    bne DropByte
    jmp GoToCommandLine

    ;; A name: X is its place.
    Named:
    cpx #WIDE_REGISTERS
    bcc Wide
.if ROM_VERSION = 3
    cpx #COMMAND_SCREEN
    beq SetScreenState
    cpx #COMMAND_TIME
.else
    cpx #COMMAND_TIME
.endif
    bcs NotRegister
    txa
    adc #WIDE_REGISTERS
    tax
    bra Store

.if ROM_VERSION = 3

    ;; V sets the screen that the program goes on with.
    SetScreenState:
    lda Address2
    sta ProgramScreen
    rts
.endif

    ;; T sets the time, and a return converts the number before the command to decimal.
    NotRegister:
    bne ToDecimal
    jmp SetTime

    ;; Prints the number before "=" in decimal, unsigned and signed.
    ToDecimal:
    lda #MESSAGE_DECIMAL
    jsr PrintMessage
    clv
    jsr PrintDecimal
    jsr PrintBlank
    lda #'{'
    jsr CallCharacterOut
    sep #%01000000
    jsr PrintDecimal
    jsr PrintClosingBrace
    bra EndLine

    ;; A 16-bit register.
    Wide:
    txa
    asl a
    tax
    rep #%00100000
    .a16

    ;; Stores the number: 16 bits for A, X, Y, S and D, or 8, or for a flag its bit 0.
    Store:
    lda Address2
    cpx #FIRST_FLAG
    bcc StoreRegister
    cpx #TextFilter - SavedAccumulator
    beq StoreRegister
    .a8
    and #%00000001

    ;; Stores it, and gives the machine the speed of the Q register.
    StoreRegister:
    sta SavedAccumulator,x
    sep #%00110000
    lda STACKED_SPEED,s
    and #<~SPEED_FAST
    pha
    lda SavedQuagmire
    and #SPEED_FAST
    sta ProgramSpeed
    ora 1,s
    plx
    sta STACKED_SPEED,s
    rts
.endproc

;; Where a function finds the speed that <Apple2gsMonitor:CallFirmware> pushed: under the return to
;; <ReturnFromFunction>, the ROM's state and the far return address.
STACKED_SPEED = 7

;; The bytes of the stack from a function's return to the caller of <Apple2gsMonitor:CallFirmware>'s: what
;; <STACKED_SPEED> counts, the speed, A, and the return address.
STACKED_BY_CALL = 10

; What <PrintDecimal> converts into.

;; The characters of the decimal number, at the start of <InputBuffer>.
DECIMAL_LENGTH = 16

;; Prints the number at <Address2> and <NumberHigh> in decimal, with the Toolbox's <Long2Dec>, over the input line.
;; In: overflow = clear for an unsigned number, set for a signed one, which prints its sign
.proc PrintDecimal
    php
    rep #%00110000
    .a16
    .i16
    lda NumberHigh
    pha
    lda Address2
    pha
    pea .bankbyte(InputBuffer)
    pea InputBuffer
    pea DECIMAL_LENGTH
    lda #1
    bvs PushSigned
    dec a

    ;; Whether it is signed.
    PushSigned:
    pha
    ldx #TOOL_LONG_TO_DEC
    jsl ToolDispatcher
    plp
    .a8
    .i8

    ; The number is at the right of its field, after blanks with bit 7 clear.
    ldx #$FF

    ;; Skips blanks.
    SkipBlank:
    inx
    cpx #DECIMAL_LENGTH
    bcs Done
    lda InputBuffer,x
    cmp #Ascii::SP
    beq SkipBlank
    bvc PrintDigit
    cmp #'-' & $7F
    beq PrintDigit
    lda #'+'
    phx
    jsr CallCharacterOut
    plx

    ;; Prints the digits, and the "-" before them.
    NextDigit:
    lda InputBuffer,x

    ;; Prints one.
    PrintDigit:
    ora #$80
    phx
    jsr CallCharacterOut
    plx
    inx
    cpx #DECIMAL_LENGTH
    bcc NextDigit

    ;; Returns.
    Done:
    rts
.endproc

;; Shows where a BRK stopped a program and its registers (function $93), for <Apple2gsMonitor:ShowBreak>.
;;
;; It takes the screen back from Pascal, copies what the interrupt handler saved into the Monitor's registers, prints
;; the instruction, and goes on in <ShowRegisters>.
.proc ShowBreak
    ; Pascal's 80 columns: the firmware starts again for BASIC, with the text saved around it after ROM 00.
    lda EightyColumns::Mode
    bpl CopyRegisters
    cmp #MODE_INACTIVE
    beq CopyRegisters
    bit Columns80State
    bpl Turn80Off
.if ROM_VERSION != 0
    rep #%00110000
    .a16
    .i16
    ldx #TOOL_SAVE_SCREEN
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
.endif
    lda #KEY_RETURN | $80
    jsr CallSlot3
.if ROM_VERSION != 0
    jsr SaveScreenHoles
    rep #%00110000
    .a16
    .i16
    ldx #TOOL_RESTORE_SCREEN
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    jsr RestoreScreenHoles
.endif
    bra CopyRegisters

    ;; Pascal's 40 columns: the firmware goes off.
    Turn80Off:
    jsr QuitWithoutCheck

    ;; Copies the registers the interrupt handler saved. The BRK is two bytes before the address it saved.
    CopyRegisters:
    rep #%00110000
    .a16
    .i16
    lda BreakProgramCounter
    pha
    dec a
    dec a
    sta ProgramCounter
    sep #%00110000
    .a8
    .i8
    phb
    jsr SetFirmwareDataBank
    ldx #SAVED_COPIED - 1

    ;; A, X, Y, S, D, P and B.
    CopyByte:
    lda a:BreakAccumulator,x
    sta a:SavedAccumulator,x
    dex
    bpl CopyByte
    stx a:ShowingBreak

    ; M and L: the state register, with the language card's bank in bit 2.
    lda a:BreakState
    sta a:SavedMachine
    and #STATE_LANGUAGE_CARD_BANK
    lsr a
    lsr a
    sta a:SavedLanguageBank

    ; Q: the speed's fast bit and the shadow register.
    lda a:BreakSpeed
    and #SPEED_FAST
    pha
    lda a:BreakShadow
    ora 1,s
    sta a:SavedQuagmire
    pla
    lda a:BreakProgramBank
    sta a:SavedProgramBank
    sta a:TypedBank

    ; m and x, from P's bits 5 and 4, and e.
    lda a:SavedProcessor
    and #%00110000
    lsr a
    jsr HighNibble
    sta a:SavedAccumulatorWidth
    lda #0
    rol a
    sta a:SavedIndexWidth
    lda a:BreakEmulation
    and #%00000001
    sta a:SavedEmulation
.if ROM_VERSION = 3

    ; The program's stack pointer from before the BRK pushed the address and the flags, and in native mode the bank.
    ror a
    rep #%00110000
    .a16
    lda a:SavedStack
    inc a
    inc a
    inc a
    bcs KeepStack
    inc a

    ;; Keeps it.
    KeepStack:
    sta a:SavedStack
    sep #%00110000
    .a8

    ; The program's screen, for when it goes on, and the text screen for the Monitor.
    stz a:ShownScreen
    stz a:ProgramScreen
    lda #0
    ldx Page2State
    bpl CheckHiRes
    ora #SCREEN_STATE_PAGE_2

    ;; Hi-res.
    CheckHiRes:
    ldx HiResState
    bpl CheckMixed
    ora #SCREEN_STATE_HI_RES

    ;; Four lines of text.
    CheckMixed:
    ldx MixedState
    bpl CheckText
    ora #SCREEN_STATE_MIXED

    ;; Text.
    CheckText:
    ldx TextState
    bpl CheckSuperHiRes
    ora #SCREEN_STATE_TEXT

    ;; Super Hi-Res.
    CheckSuperHiRes:
    ldx VideoMode
    bpl KeepScreen
    ora #SCREEN_STATE_SUPER_HI_RES

    ;; Keeps them.
    KeepScreen:
    sta a:ProgramScreen
    jsr ShowTextScreen
.endif
    plb

    ; The instruction, read while <ShowingBreak> has the memory that the program had.
    jsr PrintInstruction
    lda #0
    sta ShowingBreak
    pla
    sta ProgramCounter
    pla
    sta ProgramCounterHigh
    ; Falls into ShowRegisters.
.endproc

; How <ShowRegisters> prints the registers.

;; The registers shown: those of <CommandCharacters> up to e. F is not, nor is ROM 03's d.
REGISTERS_SHOWN = 14

;; The first register shown as one digit: L, then the flags.
FIRST_DIGIT_REGISTER = 10

;; Shows the saved registers (function $A5, or $92 in ROM 00), for <Apple2gsMonitor:ShowRegisters>: each one's name, "="
;; and value, on a new line.
.proc ShowRegisters
    jsr CallReturn
    ldx #0

    ;; A blank, the name and "=".
    NextRegister:
    phx
    jsr PrintBlank
    lda l:FIRMWARE_BANK + CommandCharacters,x
    jsr CallCharacterOut
    lda #'='
    jsr CallCharacterOut
    plx
    phx
    cpx #FIRST_DIGIT_REGISTER
    bcs OneDigit
    cpx #WIDE_REGISTERS
    bcs OneByte

    ; Two bytes, the high one first.
    txa
    asl a
    tax
    lda SavedAccumulator + 1,x
    jsr CallHexByte
    lda SavedAccumulator,x
    bra PrintByte

    ;; One byte.
    OneByte:
    lda SavedAccumulator + WIDE_REGISTERS,x

    ;; Prints it.
    PrintByte:
    jsr CallHexByte

    ;; Goes to the next register.
    Next:
    plx
    inx
    cpx #REGISTERS_SHOWN
    bcc NextRegister
    rts

    ;; One digit: L, m, x and e.
    OneDigit:
    lda SavedAccumulator + WIDE_REGISTERS,x
    jsr CallHexDigit
    bra Next
.endproc
