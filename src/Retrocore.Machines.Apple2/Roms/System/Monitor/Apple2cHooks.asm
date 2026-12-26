; retrocore: style=strict
;; The IIc Monitor's hook for slot 0 and the video firmware's switching off ($FEC2-$FEF5), the cursor's column, and the
;; opcodes of <FindNewOpcode>, among the Monitor's commands where the older ones have their cassette routines.

;; <EightyColumns::FirmwareOff> with the video firmware off: bit 7. The same bits go into <EightyColumns::Mode>, whose
;; bit 3 they leave.
VIDEO_OFF = $F7

;; Slot 0's output: turns the video firmware off, goes back to 40 columns, and sets the hook to <ScreenOut>.
;; In: A = 0, X = <OutputHook>, Y = the low byte of <ScreenOut>
;; Also: OPRT0 (IICREF84)
.proc SetScreenHook
    ; The cursor's character, $FF: the firmware blinks it at the cursor, in place of the character there in inverse.
    dec a
    sta EightyColumns::CursorCharacter

    ; Bit 7 for the firmware off, bit 3 clear so that TurnVideoFirmwareOff keeps the escape setting.
    lda #VIDEO_OFF
    bra TurnVideoFirmwareOff
.endproc

; Commands: the Control-Y handler, inside the hook routine's code.
.scope Commands continued

;; Control-Y: runs the user's routine, through the jump a program puts at <UserJump>.
;; Also: USR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc User
    jmp UserJump
.endproc

.endscope

;; Does nothing: what is left of the W command, as the IIc has no cassette port.
;;
;; At $FECD.
;; Also: WRITE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc WriteCassette
    .assert * = $FECD, "WriteCassette must stay at $FECD."
    rts
.endproc

;; Turns the video firmware off: the flags, the older character set, and 40 columns.
;; In: A = <VIDEO_OFF>
;; Keeps: X, Y
;; Entry:
;;   Default = ends with the page of the Monitor's keyboard and screen routines
;; Also: DOPR0 (IICREF84)
.proc TurnVideoFirmwareOff
    sta EightyColumns::FirmwareOff
    sta AlternateCharactersOff
    tsb EightyColumns::Mode
    phx
    phy
    jsr LeaveEightyColumns
    ply
    plx

    ;; Slot 0: the page of the Monitor's keyboard and screen routines.
    ;; Also: IOPRT1 (A2RM78, A2RM79, IIEROM82, IICREF84)
    Default:
    lda #>ScreenOut
    bra SetHook::Store
.endproc

;; Moving the cursor along its line, in 40 or 80 columns.
;;
;; Every way returns with A and the flags of the new column.
.scope CursorPosition

;; Moves the cursor a column left.
;; Out: A = the new column, negative = set when it was at column 0
;; Keeps: X, Y
;; Also: DECCH (IICREF84)
.proc Left
    phy
    jsr GetCursorColumn
    dey
    bra SetToA::SetToPushedY
.endproc

;; Moves the cursor to column 0.
;; Out: A = 0
;; Keeps: X, Y
;; Also: CLRCH (IICREF84)
.proc Start
    lda #1
    ; Falls into LeftOfA.
.endproc

;; Moves the cursor to the column before A: with A = the window's width, to its last column.
;; In: A = the column after it
;; Out: A = the new column
;; Keeps: X, Y
;; Also: WDTHCH (IICREF84)
.proc LeftOfA
    dec a
    ; Falls into SetToA.
.endproc

;; Moves the cursor to column A.
;; In: A = the column
;; Out: A = the column again, as the firmware keeps it
;; Keeps: X, Y
;; Entry:
;;   SetToPushedY = moves it to column Y, with the caller's Y pushed
;; Also: SETCUR (IICREF84)
.proc SetToA
    .assert * = $FEEC, "CursorPosition::SetToA must stay at $FEEC, where the firmware calls it."
    phy
    tay

    ;; Moves it to column Y, with the caller's Y pushed.
    ;; Also: SETCUR1 (IICREF84)
    SetToPushedY:
    jsr SetCursorColumnToY
    ply
    lda EightyColumns::CursorColumn
    rts
.endproc

.endscope

; Commands: the Return handler, after the cursor's column.
.scope Commands continued

;; A carriage return: ends the command line, after examining the next line when it was alone, and prompts again.
;;
;; It drops the return address of the command line's call to <Commands::RunCommand>, and its high byte, $FF, makes the
;; branch always taken.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: CRMON (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc Return
    jsr ExamineNextOrBlank
    pla
    pla
    bne CommandLine
.endproc

.endscope

;; Does nothing: what is left of the R command, as the IIc has no cassette port.
;;
;; At $FEFD.
;; Also: READ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc ReadCassette
    .assert * = $FEFD, "ReadCassette must stay at $FEFD."
    rts
.endproc

;; The 65C02's opcodes that <FindNewOpcode> looks for, each with its mnemonic's slot in <NewOpcodeSlots>:
;; <Disassembler::Decode>'s hash would give all but $34, $3C and $7C the mnemonic of another instruction.
;;
;; The new opcodes that are not here have a slot of their own in the hash's table, which the 6502's do not use.
;; Also: OPTBL (IICREF84)
NewOpcodes:
    ; ORA (zp), TRB zp, INC A, TRB abs, AND (zp), BIT zp,X, DEC A, BIT abs,X.
    .byte $12, $14, $1A, $1C, $32, $34, $3A, $3C

    ; EOR (zp), PHY, STZ zp, ADC (zp), STZ zp,X, PLY, JMP (abs,X), BIT #.
    .byte $52, $5A, $64, $72, $74, $7A, $7C, $89

    ; STA (zp), STZ abs, STZ abs,X, LDA (zp), CMP (zp), SBC (zp), and an invalid one.
    .byte $92, $9C, $9E, $B2, $D2, $F2, Disassembler::INVALID_OPCODE
.assert * - NewOpcodes = NEW_OPCODE_COUNT, "NEW_OPCODE_COUNT opcodes."

;; The slot of each of <NewOpcodes> in <MnemonicsLeft> and <MnemonicsRight>, those from <FIRST_NEW_SLOT> on for the
;; mnemonics the 6502 does not have.
;; Also: INDX (IICREF84)
NewOpcodeSlots:
    ; ORA, TRB, INC, TRB, AND, BIT, DEC, BIT.
    .byte $38, FIRST_NEW_SLOT + 3, $37, FIRST_NEW_SLOT + 3, $39, $21, $36, $21

    ; EOR, PHY, STZ, ADC, STZ, PLY, JMP, BIT.
    .byte $3A, FIRST_NEW_SLOT, FIRST_NEW_SLOT + 2, $3B, FIRST_NEW_SLOT + 2, FIRST_NEW_SLOT + 1, $22, $21

    ; STA, STZ, STZ, LDA, CMP, SBC, and "???".
    .byte $3C, FIRST_NEW_SLOT + 2, FIRST_NEW_SLOT + 2, $3D, $3E, $3F, FIRST_NEW_SLOT + 4
.assert * - NewOpcodeSlots = NEW_OPCODE_COUNT, "A slot for each opcode."

    ; Unused.
    .byte $00
