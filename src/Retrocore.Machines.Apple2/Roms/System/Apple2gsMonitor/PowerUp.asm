; retrocore: style=strict
;; Preparing the machine at power-up, and small printing and address routines after it ($F8F4-$F986).

;; Taking the machine from reset or power-up to a program: the reset handler, power-up and their data, and the older
;; reset sequence to the Monitor.
.scope Startup

;; Prepares the machine at power-up: clears memory, shows its name, and starts the hardware and the Toolbox. With the
;; Option key down it then shows the startup menu, and starts again when the menu is done.
;;
;; The ROM 03 machine ignores the Option key while bit 6 of `MicrocontrollerFlags` is set.
.proc PrepareMachine
    jsr ClearMemory
    .if ROM_VERSION = 3
    jsr Home
    ldy #FIRMWARE_SHOW_COPYRIGHT
    jsr CallFirmware
    .else
    jsr ShowTitle
    .endif
    ldy #FIRMWARE_POWER_UP
    jsr CallFirmware
    jsr RestoreSlotsAndSpeed

    ; The Option key, as the firmware found it.
    lda OptionKeyAtPowerUp
    bmi Menu

    ;; Returns, to look for a startup device.
    Done:
    rts

    ;; Shows the startup menu, then resets the machine again.
    Menu:
    .if ROM_VERSION = 3
    lda MicrocontrollerFlags
    asl a
    bmi Done
    .endif
    clc
    xce
    jsl ShowStartupMenu
    sec
    xce
    jmp Reset
.endproc
.if ROM_VERSION = 0

;; The machine's name, which <Startup::ShowTitle> shows in ROM 00.
Title:
    .byte "Apple IIgs"

;; The length of <Startup::Title>.
TITLE_LENGTH = * - Title

;; The screen column of the title's first character.
TITLE_COLUMN = 15
.endif
.if ROM_VERSION = 3

;; Starts the machine from the AppleTalk network, on the port that the Control Panel gave it, or shows that there is no
;; startup device.
.proc StartNetwork
    lda NetworkPort
    beq NoNetwork
    cmp #2
    bne PrinterPort
    jmp StartFromNetwork2

    ;; The printer port, slot 1.
    PrinterPort:
    jmp StartFromNetwork1

    ;; No port has the network.
    NoNetwork:
    jmp NoDevice
.endproc
    ; Unused.
    .res 7, $00
.endif

.endscope
.if ROM_VERSION != 3

;; Gets an instruction's length from its opcode, for a 65C816 with the carry clear or a 6502 with it set: the end of
;; <GetInstructionLength>.
;; In: A = the opcode, carry = the processor
;; Out: OperandLength = the bytes after the opcode, Y = as the caller had it
;; Entry:
;;   CallKeepingY = runs the firmware function in Y, then pulls the caller's Y
.proc InstructionLength
    phy
    ldy #FIRMWARE_INSTRUCTION_LENGTH
    bcc CallKeepingY
    ldy #FIRMWARE_INSTRUCTION_LENGTH_6502

    ;; Runs the firmware function in Y, then pulls the caller's Y. <Commands::Arithmetic> comes here.
    ;; In: Y = the function's number, the caller's Y pushed
    CallKeepingY:
    jsr CallFirmware
    ply
    rts
.endproc

;; Finds whether the character just printed became the cursor (Control-^), and forgets it.
;;
;; <LineInput::Echo> calls it, so that such a character stays out of the line.
;; Out: carry = set when it did, OutputState = 0 when it did
;; Keeps: A, X, Y
.proc CheckCursorTaken
    xba
    lda OutputState
    lsr a
    bcc Done
    bne Done

    ; It was 1, so A is 0 and the carry set.
    sta OutputState
    Done:
    xba
    rts
.endproc
.endif
.if ROM_VERSION = 1

;; The initials and name of the firmware's author, which nothing reads.
AuthorName:
    .byte "F. Bachman"
.endif

;; Reads the state of annunciator 3, for AppleSoft, which has double lo-res only while it is off.
;;
;; At $F93A, which AppleSoft calls.
;; Out: A = bit 7 set when the annunciator is on
;; Keeps: X, Y
.proc ReadAnnunciator3
    .assert * = $F93A, "ReadAnnunciator3 must stay at $F93A, where AppleSoft calls it."
    ; Bit 5 to bit 7.
    lda MegaInterruptFlags
    asl a
    asl a
    rts
.endproc

;; Prints Y and X as four hexadecimal digits, Y first.
;;
;; At $F940.
;; In: Y = the high byte, X = the low byte
;; Keeps: X, Y
;; Entry:
;;   AX = prints A and X as four hexadecimal digits
;;   X = prints X as two hexadecimal digits
;; Also: PRNTYX (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc PrintYX
    .assert * = $F940, "PrintYX must stay at $F940."
    tya

    ;; Prints A and X as four hexadecimal digits, A first.
    ;;
    ;; At $F941.
    ;; In: A = the high byte, X = the low byte
    ;; Keeps: X, Y
    ;; Also: PRNTAX (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
    AX:
    .assert * = $F941, "PrintYX::AX must stay at $F941."
    jsr PrintHexByte

    ;; Prints X as two hexadecimal digits.
    ;;
    ;; At $F944.
    ;; In: X = the byte
    ;; Keeps: X, Y
    ;; Also: PRNTX (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
    X:
    .assert * = $F944, "PrintYX::X must stay at $F944."
    txa
    jmp PrintHexByte
.endproc

;; Prints three blanks.
;;
;; At $F948.
;; Out: X = 0, A = a blank
;; Keeps: Y
;; Entry:
;;   XBlanks = prints X blanks
;; Also: PRBLNK (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc PrintThreeBlanks
    .assert * = $F948, "PrintThreeBlanks must stay at $F948."
    ldx #3

    ;; Prints X blanks, 256 for 0.
    ;;
    ;; At $F94A.
    ;; In: X = the count
    ;; Out: X = 0, A = a blank
    ;; Keeps: Y
    ;; Also: PRBL2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
    XBlanks:
    .assert * = $F94A, "PrintThreeBlanks::XBlanks must stay at $F94A."
    lda #' '

    ;; Prints A, then blanks for the rest of X's count.
    ;; In: A = the character, with its high bit set, X = the count, 0 for 256
    ;; Out: X = 0
    ;; Also: PRBL3 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Print:
    jsr CharacterOut
    dex
    bne XBlanks
    rts
.endproc

;; Computes the address after the instruction at <ProgramCounter>/<ProgramCounterHigh>, without changing it.
;;
;; At $F953.
;; In: OperandLength = the bytes after the opcode
;; Out: A = the address's low byte, Y = its high byte
;; Uses: X
;; Entry:
;;   AddLength = adds <OperandLength> and the carry
;;   AddA = adds A, a signed byte, and the carry
;; Also: PCADJ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc NextInstruction
    .assert * = $F953, "NextInstruction must stay at $F953."
    sec

    ;; Adds <OperandLength> and the carry to the address in PC.
    ;; Also: PCADJ2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    AddLength:
    lda OperandLength

    ;; Adds A, a signed byte, and the carry to the address in PC.
    ;; Also: PCADJ3 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    AddA:
    ldy ProgramCounterHigh
    tax
    bpl Add
    dey

    ;; Also: PCADJ4 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Add:
    adc ProgramCounter
    bcc Done
    iny

    ;; Also: RTS2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Done:
    rts
.endproc

;; Turns the copying of text page two to the screen's memory on, or off when it is on.
;;
;; At $F962. The Mega II shows text page two from bank $E0, and the hardware copies what is written to page one there,
;; but not to page two. The firmware's heartbeat task copies page two at every vertical blanking interrupt instead. The
;; interrupts stay on when the copying is turned off. In ROM 03 the firmware's function does it, and on a machine whose
;; hardware can copy page two too, it turns that on or off instead.
;; Uses: A, X, Y
;; Also: TEXT2COPY (IIGSFR87)
.proc ToggleTextPage2Copy
    .assert * = $F962, "ToggleTextPage2Copy must stay at $F962."
    .if ROM_VERSION = 3
    ldy #FIRMWARE_TOGGLE_TEXT_PAGE_2_COPY
    jmp CallFirmware
    .else
    ; Overflow set asks to add the task; when that fails, the task is there already, and the second time round
    ; removes it.
    sep #%01000000
    .if ROM_VERSION = 0

    ;; Adds or removes the task.
    Change:
    .endif
    clc
    xce
    php
    rep #$30
    .a16
    .i16
    .if ROM_VERSION = 1
    ; The opcode of BVC, which is not taken: its displacement is the clv.
    .byte $50

    ;; Removes the task instead.
    Remove:
    clv
    .endif

    ; The address of the task, for either tool.
    pea TEXT_PAGE_2_TASK_BANK
    pea TEXT_PAGE_2_TASK_OFFSET
    ldx #TOOL_SET_HEARTBEAT
    bvs Call
    ldx #TOOL_DELETE_HEARTBEAT

    ;; Calls the Toolbox.
    Call:
    jsl ToolDispatcher
    .if ROM_VERSION = 0
    bcs Remove
    plp
    .a8
    .i8

    ; The interrupts, when the task was added.
    bvc Done
    .else
    bcs Remove
    plp
    .a8
    .i8
    .endif

    ; The interrupts, for the heartbeat.
    lda #VERTICAL_BLANK_INTERRUPT
    tsb MegaInterruptEnable
    .if ROM_VERSION = 0

    ;; Back to emulation mode: plp left the carry set, as the first xce did.
    Done:
    .endif
    xce
    rts
    .if ROM_VERSION = 0

    ;; Removes the task instead.
    Remove:
    plp
    clv
    bra Change
    .endif
    .endif
.endproc
.if ROM_VERSION = 3

;; Shadows text page two with the hardware, as <ToggleTextPage2Copy> left it.
;;
;; At $F967.
;; Uses: A, X, Y
.proc UpdateTextPage2Shadow
    ldy #FIRMWARE_SET_TEXT_PAGE_2_SHADOW
    jmp CallFirmware
.endproc

;; Gets an instruction's length from its opcode, for a 65C816 with the carry clear or a 6502 with it set: the end of
;; <GetInstructionLength>.
;; In: A = the opcode, carry = the processor
;; Out: OperandLength = the bytes after the opcode, Y = as the caller had it
;; Entry:
;;   CallKeepingY = runs the firmware function in Y, then pulls the caller's Y
.proc InstructionLength
    phy
    ldy #FIRMWARE_INSTRUCTION_LENGTH
    bcc CallKeepingY
    ldy #FIRMWARE_INSTRUCTION_LENGTH_6502

    ;; Runs the firmware function in Y, then pulls the caller's Y. <Commands::Arithmetic> comes here.
    ;; In: Y = the function's number, the caller's Y pushed
    CallKeepingY:
    jsr CallFirmware
    ply
    rts
.endproc

;; Finds whether the character just printed became the cursor (Control-^), and forgets it.
;;
;; <LineInput::Echo> calls it, so that such a character stays out of the line.
;; Out: carry = set when it did, OutputState = 0 when it did
;; Keeps: A, X, Y
.proc CheckCursorTaken
    xba
    lda OutputState
    lsr a
    bcc Done
    bne Done

    ; It was 1, so A is 0 and the carry set.
    sta OutputState
    Done:
    xba
    rts
.endproc
.endif
