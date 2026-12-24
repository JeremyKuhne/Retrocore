; retrocore: style=strict
;; Running programs, $A6A8-$A830: the R, G, X and U commands.

;; Runs the Monitor's R command (function $88): goes on with the program that a BRK stopped, at the address before the
;; command or at PC, with the saved registers. In ROM 00 and ROM 01 S is not one of them: the program keeps the stack it
;; had. In ROM 03 the widths of the registers are those of P: what `m` and `x` were set to does not count.
.proc Resume
.if ROM_VERSION = 3
    phx
    jsr ShowProgramScreen
    plx
    jsr PrepareRun
.else
    jsr PrepareRun
    .a16
    .i16
    lda a:SavedEmulation
    ror a

    ; What the interrupt pushed: the flags and the address, and the program bank in native mode.
    lda a:BreakStack
    inc a
    inc a
    inc a
    bcs StoreStack
    inc a

    ;; The program's stack.
    StoreStack:
    sta a:BreakStack
.endif
    bra Go::StartProgram
    .a8
    .i8
.endproc

;; Runs the Monitor's X command (function $8F): calls a program that returns with rtl. It rings the bell instead for a
;; program out of bank $00 when the saved mode is emulation.
.proc Execute
    clc
    lda TypedBank
    beq Go::SaveState
    lda SavedEmulation
    beq Go::SaveState
    jmp RingBell
.endproc

;; Runs the Monitor's G command (function $8E): calls a program that returns with rts, in bank $00. It rings the bell
;; instead for any other bank.
;;
;; The program starts with the saved registers and machine state. When its saved stack pointer is in page zero or one,
;; in main memory, and not below this routine's, it gets this routine's in its place.
;; Entry:
;;   SaveState = goes on for <Execute>, with the carry clear
;;   StartProgram = starts the program for <Resume>
.proc Go
    sec
    lda TypedBank
    beq SaveState
    jmp RingBell

    ;; Goes on for <Execute>, with the carry clear.
    ;; In: carry = set for a program that returns with rts, clear for rtl
    SaveState:
    phb
    lda StateRegister
    pha
    jsr PrepareRun
    .a16
    .i16
    ldx ShadowRegister
    phx
    tsx
    stx a:FirmwareStack
    php
    cmp #$0200
    bcs HaveStack
    cmp a:FirmwareStack
    bvs HaveStack
    bcc HaveStack
    lda a:FirmwareStack

    ;; A is the program's stack pointer. The data bank that X takes is not used.
    HaveStack:
    plp
    pha
    lda 6,s
    tax
    pla
    sep #%00110000
    .a8
    .i8
    bvc SetStack
    sta AuxZeroPageOn

    ;; Pushes what the program returns to.
    SetStack:
    tcs
    bcs PushStub

    ; For rtl: <ProgramReturn> itself.
    phk
    pea ProgramReturn - 1
    bcc StackReady

    ;; For rts: a stub on the stack, in bank $00, clc, xce and jml <ProgramReturn>, then the address before it.
    PushStub:
    phk
    pea ProgramReturn
    ldx #JML_OPCODE
    phx
    pea XCE_OPCODE << 8 | CLC_OPCODE
    rep #%00100000
    .a16
    tsc
    pha

    ;; Takes the stack pointer.
    StackReady:
.if ROM_VERSION = 3
    jsr KeepWidthFlags
.endif
    tsc

    ;; Starts the program for <Resume>.
    ;; In: A = the program's stack pointer, 16 bits, overflow = set for auxiliary page zero
    StartProgram:
    sep #%00110000
    .a8
    bvc SetProgramStack
    sta AuxZeroPageOn

    ;; Sets the stack pointer. ROM 00 and ROM 01 then put the saved registers where <RestoreProgram> takes them.
    SetProgramStack:
    tcs
.if ROM_VERSION = 3
    lda a:FirmwareStack
    sta EmulationStack
.else
    ldx #SAVED_COPIED - 1

    ;; A, X, Y, S, D, P and B.
    CopyByte:
    lda a:SavedAccumulator,x
    sta a:BreakAccumulator,x
    dex
    bpl CopyByte

    ; The state register, with L as the language card's bank.
    lda a:SavedMachine
    and #<~STATE_LANGUAGE_CARD_BANK
    pha
    lda a:SavedLanguageBank
    asl a
    asl a
    ora 1,s
    sta a:BreakState
    pla

    ; Q's bit 7 is the speed's fast bit, and the rest is the shadow register.
    lda SpeedRegister
    and #<~SPEED_FAST
    pha
    lda a:SavedQuagmire
    pha
    and #SPEED_FAST
    ora 2,s
    sta a:BreakSpeed
    pla
    and #<~SPEED_FAST
    sta a:BreakShadow
    pla
    lda a:SavedEmulation
    sta a:BreakEmulation

    ; m and x go into P's bits 5 and 4.
    lda a:SavedAccumulatorWidth
    asl a
    ora a:SavedIndexWidth
    asl a
    asl a
    asl a
    asl a
    pha
    lda a:BreakProcessor
    and #<~%00110000
    ora 1,s
    plx
    tax
.endif

    ; What the rti at the end pulls: the program bank in native mode, the address and the flags.
    ldy a:SavedEmulation
    bne PushAddress
    lda a:TypedBank
    pha

    ;; The address.
    PushAddress:
    rep #%00100000
    .a16
    lda a:SavedProgramCounter
    pha
.if ROM_VERSION = 3
    sep #%00110000
    .a8
    .i8
    lda SavedEmulation
    bne LeaveInEmulation
    jmp RunWholeCall::Leave

    ;; An rti in emulation mode, in bank 0.
    LeaveInEmulation:
    lda SavedProcessor
    pha
    jsr LoadProgramState
    jml InterruptReturn
.else
    phx
    tsc
    sta a:BreakStack
    phx
    sep #%00110000
    .a8
    lda a:FirmwareStack
    sta EmulationStack
    lda l:ExpansionRomSlot
    sta a:BreakSlot
    inc a:InterruptDepth
    jmp RestoreProgram
.endif
.endproc

;; Where a program that <Go> or <Execute> called returns: native mode, page zero in main memory, and the speed, shadow
;; register, stack and state of before.
.proc ProgramReturn
    cld
    clc
    xce
    sep #%00110000
    sta AuxZeroPageOff
    rep #%00110000
    .a16
    .i16
    jsr SetFirmwareDataBank
    lda a:FirmwareStack
    tcs
    pla
    sta ShadowRegister
    sep #%00110000
    .a8
    .i8
.if ROM_VERSION = 3
    jsr ShadowTextPage2
.endif
    pea 0
    pld
    pla
    jsr RestoreState
    plb
    rts
.endproc

;; Gets ready to run a program: takes the address before the command as its PC, if there is one, for <Resume> and <Go>.
;; Out: A = the saved stack pointer, overflow = set when the program has page zero in auxiliary memory, 16-bit
;;   registers, the data bank $E1
;; Keeps: carry
;; Entry:
;;   Done = only returns
.proc PrepareRun
    sei
    jsr SetPcFromA1
    jsr SetFirmwareDataBank
    sep #%01000000
    lda a:SavedMachine
    bmi CopyAddress
    clv

    ;; Keeps the address in the firmware's memory.
    CopyAddress:
    rep #%00110000
    .a16
    lda ProgramCounter
    sta a:SavedProgramCounter
    lda a:SavedStack

    ;; Only returns.
    Done:
    rts
    .a8
.endproc
.if ROM_VERSION = 3

;; Runs the Monitor's Control-T command (function $AA): shows the text screen, or the program's when that is not on.
.proc ToggleScreen
    lda ShownScreen
    eor #%10000000
    sta ShownScreen
    bmi ShowProgramScreen
    ; Falls into ShowTextScreen.
.endproc

;; Shows text page one, all of the screen, for the Monitor's text command (function $A9).
.proc ShowTextScreen
    stz WindowTop
    lda #VIDEO_SUPER_HI_RES
    trb VideoMode
    lda TextOn
    lda MixedOff
    lda Page2Off
    rts
.endproc

;; Shows the screen that <ProgramScreen> has. It leaves 8-bit registers.
;; Entry:
;;   Done = only returns
.proc ShowProgramScreen
    phb
    jsr SetFirmwareDataBank
    sep #%00110000
    lda a:ProgramScreen
    pha
    .assert SCREEN_STATE_SUPER_HI_RES = VIDEO_SUPER_HI_RES, "The bit goes to the register as it is."
    and #SCREEN_STATE_SUPER_HI_RES
    ora VideoMode
    sta VideoMode
    pla
    asl a
    bpl Graphics
    sta TextOn
    bra SetMixed

    ;; No text.
    Graphics:
    sta TextOff

    ;; Four lines of text or none.
    SetMixed:
    asl a
    bpl FullScreen
    sta MixedOn
    bra SetHiRes

    ;; None.
    FullScreen:
    sta MixedOff

    ;; Hi-res or lo-res.
    SetHiRes:
    asl a
    bpl LowRes
    sta HiResOn
    bra SetPage

    ;; Lo-res.
    LowRes:
    sta HiResOff

    ;; Page two or one.
    SetPage:
    asl a
    bpl Page1
    sta Page2On
    bra Restore

    ;; Page one.
    Page1:
    sta Page2Off

    ;; Puts the data bank back.
    Restore:
    plb

    ;; Only returns.
    Done:
    rts
.endproc
.endif

;; The first error a Toolbox function itself reports: the dispatcher's, below, leave the parameters on the stack.
FIRST_TOOL_ERROR = $0010

;; Runs the Monitor's U command (function $90): calls a Toolbox function with the bytes typed, and prints the error and
;; the bytes the function leaves.
;;
;; The Monitor's number reader has put the bytes in <InputBuffer> from its second byte on: how many bytes to push, how
;; many the function leaves, the bytes to push, and the function's and its tool set's numbers.
.proc CallTool
    rep #%00110000
    .a16
    lda InputBuffer + 1
    sta ToolParameterBytes
    sep #%00110000
    .a8
    tay
    iny
    iny
    ldx #0

    ;; Pushes a byte, then the function and the tool set.
    PushByte:
    lda InputBuffer + 3,x
    pha
    inx
    dey
    bne PushByte
    rep #%00110000
    .a16
    .i16
    plx
    jsl ToolDispatcher
    pha
    pha
    sep #%00110000
    .a8
    .i8
    jsr CallReturn
    lda #MESSAGE_TOOL_ERROR
    jsr PrintMessage
    plx
    ply
    jsr PrintHexYX
    jsr CallReturn

    ; The bytes left are the results, or the parameters when the dispatcher found no such function.
    rep #%00110000
    .a16
    pla
    beq Results
    cmp #FIRST_TOOL_ERROR
    bcs Results
    lda ToolParameterBytes
    bra HaveCount

    ;; The results.
    Results:
    lda ToolResultBytes

    ;; Prints as many bytes as they are.
    HaveCount:
    sep #%00110000
    .a8
    tay

    ;; Prints a byte and a blank.
    NextByte:
.if ROM_VERSION = 3
    beq ShowProgramScreen::Done
.else
    beq PrepareRun::Done
.endif
    dey
    pla
    phy
    jsr CallHexByte
    jsr PrintBlank
    ply
    bra NextByte
.endproc
