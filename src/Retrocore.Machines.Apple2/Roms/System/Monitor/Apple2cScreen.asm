; retrocore: style=strict
;; The IIc Monitor's screen routines ($FC10-$FCA7): the cursor moves, clearing and scrolling, for 40 or 80 columns with
;; the firmware's help, and the search for the 65C02's own instructions that the disassembler uses.
;;
;; The documented addresses hold only branches where the space between them is too small for the IIc's routine, which is
;; then further on.

;; Moves the cursor left; at the window's left edge, to the end of the line above.
;;
;; At $FC10.
;; Also: BS (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc Backspace
    .assert * = $FC10, "Backspace must stay at $FC10."
    jsr CursorPosition::Left
    bpl AdvanceCursor::Done

    ; The window's last column, on the line above.
    lda WindowWidth
    jsr CursorPosition::LeftOfA
    ; Falls into CursorUp.
.endproc

;; Moves the cursor up a line unless it is on the window's top line.
;;
;; At $FC1A.
;; Also: UP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84), CURSUP (A2RM78)
.proc CursorUp
    .assert * = $FC1A, "CursorUp must stay at $FC1A."
    lda WindowTop
    cmp CV
    bcs AdvanceCursor::Done
    dec CV
    ; Falls into VerticalTab.
.endproc

;; Sets <TextBase>/<TextBaseHigh> for the cursor's line, <CV>.
;;
;; At $FC22.
;; Also: VTAB (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc VerticalTab
    .assert * = $FC22, "VerticalTab must stay at $FC22."
    bra SetCursorLine
.endproc

;; Sets <TextBase>/<TextBaseHigh> for a line, offset by the window's left edge.
;;
;; At $FC24. In 80 columns each byte of the address is two columns, so half the left edge is added.
;; In: A = the line
;; Out: TextBase/TextBaseHigh = the line's address plus the window's left edge, A = its low byte
;; Keeps: X, Y
;; Also: VTABZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc SetLineBase
    .assert * = $FC24, "SetLineBase must stay at $FC24."
    ; BaseAddress returns with the carry clear.
    jsr BaseAddress
    lda WindowLeft
    bit Columns80State
    bpl Add
    lsr a
    clc

    ;; Adds the left edge.
    ;; Also: VTAB40 (IICREF84)
    Add:
    adc TextBase
    sta TextBase
    rts
.endproc

;; Finds an opcode among the 65C02's own (<NewOpcodes>), most of which the disassembler's hash would give a wrong
;; mnemonic: <Disassembler::Decode> calls it before the hash.
;; In: Y = the opcode
;; Out: zero = set when found, A = the slot of its mnemonic when found, otherwise the opcode, Y = 0 when found,
;;   otherwise the opcode
;; Uses: X
;; Also: NEWOPS (IICREF84)
.proc FindNewOpcode
    tya
    ldx #NEW_OPCODE_COUNT - 1

    ;; Compares the opcode with one of <NewOpcodes>, from the last.
    ;; Also: NEWOP1 (IICREF84)
    Next:
    cmp NewOpcodes,x
    beq LoadNewOpcodeSlot
    dex
    bpl Next
    rts

    ; Unused.
    .if ROM_VERSION = 5
    .byte $00
    .else
    .byte $FF
    .endif
.endproc

;; Clears from the cursor to the end of the window, a line at a time, then sets <TextBase>/<TextBaseHigh> for the
;; cursor's line again.
;;
;; At $FC42.
;; Keeps: X
;; Entry:
;;   FromColumn = clears the cursor's line from column Y, then the lines below it
;; Also: CLREOP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc ClearToEndOfWindow
    .assert * = $FC42, "ClearToEndOfWindow must stay at $FC42."
    bra ClearFromCursor

    ;; Clears the cursor's line from column Y, then the lines below it.
    ;; In: Y = the column
    ;; Also: CLREOP2 (IICREF84)
    FromColumn:
    lda CV

    ;; Clears line A from column Y, then the lines below it from column 0.
    ;; In: A = the line, Y = the column
    ;; Also: CLEOP1 (A2RM78, A2RM79, IICREF84)
    NextLine:
    pha
    jsr SetLineBase
    jsr ClearLineFrom
    ldy #0
    pla
    inc a
    cmp WindowBottom
    bcc NextLine
    bcs VerticalTab

    ; Unused.
    .if ROM_VERSION = 5
    .byte $00
    .else
    .byte $FF
    .endif
.endproc

;; Clears the window and puts the cursor at its top left.
;;
;; At $FC58.
;; Keeps: X
;; Also: HOME (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc Home
    .assert * = $FC58, "Home must stay at $FC58."
    jsr HomeCursor
    bra ClearToEndOfWindow::FromColumn
.endproc

;; Loads the cursor's column, then clears from it: the start of <ClearToEndOfWindow>.
;; Also: CLREOP1 (IICREF84)
.proc ClearFromCursor
    jsr GetCursorColumn
    bra ClearToEndOfWindow::FromColumn
.endproc

;; Moves the cursor to the start of the next line.
;;
;; At $FC62.
;; Also: CR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc CarriageReturn
    .assert * = $FC62, "CarriageReturn must stay at $FC62."
    bra StartNewLine

    ; Unused.
    .if ROM_VERSION = $FF
    .byte $FA, $FA
    .elseif ROM_VERSION = 5
    .byte $00, $00
    .else
    .byte $FF, $FF
    .endif
.endproc

;; Moves the cursor down a line, scrolling the window at its bottom.
;;
;; At $FC66.
;; Also: LF (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc LineFeed
    .assert * = $FC66, "LineFeed must stay at $FC66."
    inc CV
    lda CV
    cmp WindowBottom
    bcc SetCursorLine::ToA

    ; The bottom line: the cursor stays on it.
    dec CV
    ; Falls into Scroll.
.endproc

;; Scrolls the text window up one line and clears the bottom line, through the firmware.
;;
;; At $FC70.
;; Also: SCROLL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc Scroll
    .assert * = $FC70, "Scroll must stay at $FC70."
    jmp ScrollWindowUp
.endproc

;; Moves the cursor to the start of the line, and with the firmware in `BASIC`'s mode down to the next.
;;
;; In Pascal's mode a carriage return does not feed a line.
;; Also: NEWCR (IICREF84)
.proc StartNewLine
    jsr CursorPosition::Start
    bit EightyColumns::Mode
    bpl LoadNewOpcodeSlot::Done
    jsr EndEscapes
    bra LineFeed
.endproc

;; Loads the mnemonic's slot of an opcode <FindNewOpcode> found.
;; In: X = its index in <NewOpcodes>
;; Out: A = its slot, Y = 0, zero = set
;; Entry:
;;   Done = the return, which <StartNewLine> shares
;; Also: GETINDX (IICREF84)
.proc LoadNewOpcodeSlot
    lda NewOpcodeSlots,x
    ldy #0

    ;; The return, which <StartNewLine> shares.
    ;; Also: CRRTS (IICREF84)
    Done:
    rts
.endproc

;; Sets <TextBase>/<TextBaseHigh> for the cursor's line, and the firmware's copy of the line: <VerticalTab>'s work.
;; Entry:
;;   ToA = does it for line A
;; Also: NEWVTAB (IICREF84)
.proc SetCursorLine
    lda CV

    ;; Does it for line A.
    ;; In: A = the line
    ;; Also: NEWVTABZ (IICREF84)
    ToA:
    sta EightyColumns::CursorLine
    bra SetLineBase
.endproc

;; Clears the cursor's line from the cursor to the window's right edge: <ClearToEndOfLine>'s work.
;; Entry:
;;   FromColumn = clears it from column Y
;; Also: NEWCLREOL (IICREF84)
.proc ClearLine
    jsr GetCursorColumn

    ;; Clears it from column Y. With the video firmware on the blanks are inverse in inverse text; off, they are normal.
    ;; In: Y = the column
    ;; Also: NEWCLEOLZ (IICREF84)
    FromColumn:
    lda #' '
    bit EightyColumns::FirmwareOff
    bmi Clear
    and InverseMask

    ;; Clears with the blank in A.
    ;; Also: NEWC1 (IICREF84)
    Clear:
    jmp ClearLineWith
.endproc

;; Clears from the cursor to the end of the line.
;;
;; At $FC9C.
;; Also: CLREOL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc ClearToEndOfLine
    .assert * = $FC9C, "ClearToEndOfLine must stay at $FC9C."
    bra ClearLine
.endproc

;; Clears a line from a column to the window's right edge.
;;
;; At $FC9E.
;; In: Y = the column, TextBase/TextBaseHigh = the line
;; Entry:
;;   Whole = clears the whole line; the firmware calls it
;; Also: CLREOLZ (IIEROM82, IIETRM85), CLEOLZ (A2RM78, A2RM79, IICREF84)
.proc ClearLineFrom
    .assert * = $FC9E, "ClearLineFrom must stay at $FC9E."
    bra ClearLine::FromColumn

    ;; Clears the whole line; the firmware calls it.
    ;; Also: CLRLIN (IICREF84)
    Whole:
    .assert * = $FCA0, "ClearLineFrom::Whole must stay at $FCA0, where the firmware calls it."
    ldy #0
    bra ClearLine::FromColumn
.endproc

;; Runs the firmware's routine for a control character or escape sequence, for the firmware, which calls it here.
;;
;; It is in the Monitor because the firmware's page has no room for it.
;; In: X = twice the routine's index in <ControlRoutines>
;; Also: CTLDO (IICREF84)
.proc RunControl
    .assert * = $FCA4, "RunControl must stay at $FCA4, where the firmware calls it."
    jmp (ControlRoutines,x)

    ; Unused.
    .if ROM_VERSION = $FF
    .byte $FF
    .else
    .byte $EA
    .endif
.endproc
