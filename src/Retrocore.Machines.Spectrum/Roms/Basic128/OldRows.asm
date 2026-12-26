; retrocore: style=strict

;; Routines that nothing calls. They print <OldRows>, a screen's text with control characters for the colors, on the
;; screen, and may be from an older editor.

;; Goes back to the editor.
.proc ReturnToEditor
    LD HL,EditorStack
    LD [OtherStack],HL
    CALL UseEditorStack
    JP ContinueEditor
.endproc

;; Gets how far it is from DE to HL.
;; In: DE, HL = two addresses
;; Out: BC = HL less DE; DE, HL = exchanged
.proc GetDistance
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    ADD HL,DE
    EX DE,HL
    RET
.endproc

;; Makes room for a byte, if the stack isn't in the way.
;; In: HL = the byte that the room goes before
;; Errors: Out of memory
.proc MakeOneSpace128
    LD BC,1
    PUSH HL
    PUSH DE
    CALL TestRoom128
    POP DE
    POP HL
    CallBasic Basic48::MakeRoom
    RET
.endproc

;; Tests whether there is room.
;; In: BC = how many bytes
;; Errors: Out of memory
.proc TestRoom128
    LD HL,[CalculatorTop]
    ADD HL,BC
    JR C,NoRoom
    EX DE,HL
    LD HL,130                           ; for the stack
    ADD HL,DE
    JR C,NoRoom
    SBC HL,SP
    RET C
    NoRoom:
    LD [IY],ErrorCode::OUT_OF_MEMORY
    JP Report
.endproc

;; Multiplies by 32, the columns of a row.
;; In: A = the number, up to 63
;; Out: HL = the product
.proc MultiplyBy32
    ADD A,A
    ADD A,A
    ;; Multiplies by 8, the bytes of a character.
    By8:
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    RET
.endproc

;; Finds how many bytes are free.
;; Out: HL = the bytes from the calculator's stack to the machine's
.proc GetFreeBytes
    LD HL,Reset
    ADD HL,SP
    LD DE,[CalculatorTop]
    OR A
    SBC HL,DE
    RET
.endproc

;; Prints one row.
;; In: A = its number
.proc PrintOldRow
    RES 0,[IY+KeySlots+1-ErrorNumber]   ; not inverse
    CALL MultiplyBy32
    PUSH HL
    LD DE,[OldRows]
    ADD HL,DE
    LD D,H
    LD E,L
    EX [SP],HL
    PUSH HL
    PUSH DE
    LD DE,Colors
    ADD HL,DE
    EX DE,HL
    POP HL
    LD BC,COLUMNS
    LD A,[TemporaryColors]
    CALL ColorOldRows::WithA
    POP HL
    LD A,H
    LD H,0
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,>Screen
    LD D,A
    LD E,H
    ADD HL,DE
    EX DE,HL
    POP HL
    LD B,COLUMNS
    JP PrintOldRows::NextCharacter
.endproc

;; Fills rows with $FF, for no character.
;; In: A = the first one; BC = how many bytes
.proc FillOldRows
    LD D,$FF
    CALL MultiplyBy32
    LD A,D
    LD DE,[OldRows]
    ADD HL,DE
    LD E,L
    LD D,H
    INC DE
    LD [HL],A
    DEC BC
    LDIR
    RET
.endproc

;; Prints the upper 22 rows.
.proc PrintOldRows
    CALL ColorOldRows
    LD DE,Screen
    LD HL,[OldRows]
    LD B,E                              ; 256 characters
    CALL NextCharacter
    LD D,>Screen+8
    CALL NextCharacter
    LD D,>Screen+16
    LD B,6*COLUMNS
    ;; Prints characters.
    ;; In: HL = the characters; DE = their place on the screen; B = how many
    NextCharacter:
    LD A,[HL]
    PUSH HL
    PUSH DE
    CP $FE
    JR C,NotCursor                      ; it isn't one of the two cursors
    SUB $FE
    JR Special
    NotCursor:
    CP ' '
    JR NC,NotControl
    LD HL,OldCursor                     ; control characters
    AND A
    EX AF,AF'
    JR HaveDots
    NotControl:
    CP FIRST_BLOCK
    JR NC,NotInFont
    CALL MultiplyBy32::By8
    LD DE,[FontBase]
    ADD HL,DE
    POP DE
    CALL OldDotsInRam                   ; the font is in the other ROM
    JR Printed
    NotInFont:
    CP FIRST_USER_GRAPHIC
    JR NC,UserGraphic
    SUB FIRST_BLOCK-1
    JR Special
    UserGraphic:
    SUB FIRST_USER_GRAPHIC
    CALL MultiplyBy32::By8
    POP DE
    CALL UseBasicStack                  ; for page 0
    PUSH DE
    LD DE,[UserGraphics]
    SCF
    JR AddBase
    Special:
    LD DE,OldMarker
    CALL MultiplyBy32::By8
    AND A
    AddBase:
    EX AF,AF'
    ADD HL,DE
    HaveDots:
    POP DE
    CopyDots:
    LD C,D
    LD A,[HL]
    LD [DE],A
    INC HL
    INC D
    LD A,[HL]
    LD [DE],A
    INC HL
    INC D
    LD A,[HL]
    LD [DE],A
    INC HL
    INC D
    LD A,[HL]
    LD [DE],A
    INC HL
    INC D
    LD A,[HL]
    LD [DE],A
    INC HL
    INC D
    LD A,[HL]
    LD [DE],A
    INC HL
    INC D
    LD A,[HL]
    LD [DE],A
    INC HL
    INC D
    LD A,[HL]
    LD [DE],A
    LD D,C
    DotsCopied:
    EX AF,AF'
    CALL C,UseEditorStack               ; for page 7 again
    Printed:
    POP HL
    INC HL
    INC DE
    DJNZ NextCharacter
    RET
.endproc

;; Puts the other ROM in place, for its font. With <CopyDots> and the end of this it is copied to <OldDotsInRam>.
.proc SwapForDots
    PUSH BC
    DI
    LD BC,BankPort
    LD A,[BankSwitch]
    XOR ROM_LOW
    OUT [C],A
    EI
    EX AF,AF'
    End:
    EX AF,AF'
    DI
    LD C,<BankPort
    XOR ROM_LOW
    OUT [C],A
    EI
    POP BC
    RET
.endproc

;; Makes the routine at <OldDotsInRam>.
.proc CopyDotsToRam
    LD HL,SwapForDots
    LD DE,OldDotsInRam
    LD BC,SwapForDots::End - SwapForDots
    LDIR
    PUSH HL
    LD HL,PrintOldRows::CopyDots
    LD C,PrintOldRows::DotsCopied - PrintOldRows::CopyDots ; up to `LD D,C`
    LDIR
    POP HL
    LD C,CopyDotsToRam - SwapForDots::End
    LDIR
    RET
.endproc

;; Sets the colors of the upper 22 rows.
.proc ColorOldRows
    RES 0,[IY+KeySlots+1-ErrorNumber]
    LD DE,Colors
    LD BC,22*COLUMNS
    LD HL,[OldRows]
    LD A,[PermanentColors]
    LD [TemporaryColors],A
    WithA:
    EX AF,AF'
    ;; Goes through the rows' characters, with the colors in A'. A control character for a color has its operand after
    ;; it.
    Next:
    PUSH BC
    LD A,[HL]
    CP $FF
    JR NZ,NotEmpty
    LD A,[PermanentColors]
    LD [DE],A
    INC HL
    INC DE
    JR Done
    NotEmpty:
    EX AF,AF'
    LD [DE],A
    INC DE
    EX AF,AF'
    INC HL
    CP Control::OVER
    JR NC,Done
    CP Control::INK
    JR C,Done
    DEC HL
    JR NZ,NotInk                        ; `DEC HL` keeps zero from the comparison with INK
    INC HL
    LD A,[HL]
    LD C,A
    EX AF,AF'
    AND ~INK_BITS & $FF
    JR Change
    NotInk:
    CP Control::PAPER
    JR NZ,NotPaper
    INC HL
    LD A,[HL]
    ADD A,A
    ADD A,A
    ADD A,A
    LD C,A
    EX AF,AF'
    AND ~PAPER_BITS & $FF
    JR Change
    NotPaper:
    CP Control::FLASH
    JR NZ,NotFlash
    INC HL
    LD A,[HL]
    RRCA
    LD C,A
    EX AF,AF'
    AND ~FLASH_BIT & $FF
    JR Change
    NotFlash:
    CP Control::BRIGHT
    JR NZ,NotBright
    INC HL
    LD A,[HL]
    RRCA
    RRCA
    LD C,A
    EX AF,AF'
    AND ~BRIGHT_BIT & $FF
    JR Change
    NotBright:
    CP Control::INVERSE
    INC HL
    JR NZ,Done
    LD C,[HL]
    LD A,[KeySlots+1]
    XOR C
    RRA
    JR NC,Done                          ; it is so already
    LD A,1
    XOR [IY+KeySlots+1-ErrorNumber]
    LD [KeySlots+1],A
    EX AF,AF'
    CALL ExchangeInkAndPaper
    Change:
    OR C
    EX AF,AF'
    Done:
    POP BC
    DEC BC
    LD A,B
    OR C
    JP NZ,Next
    EX AF,AF'
    LD [TemporaryColors],A
    RET
.endproc

;; Exchanges the ink and the paper.
;; In: A = the colors
;; Out: A = the new ones
.proc ExchangeInkAndPaper
    LD B,A
    AND BRIGHT_BIT|FLASH_BIT
    LD C,A
    LD A,B
    ADD A,A
    ADD A,A
    ADD A,A
    AND PAPER_BITS
    OR C
    LD C,A
    LD A,B
    RRA
    RRA
    RRA
    AND INK_BITS
    OR C
    RET
.endproc

;; The dots of control characters, and of the cursor.
OldCursor:
    .byte %00000000
    .byte %00111100
    .byte %01100010
    .byte %01100000
    .byte %01101110
    .byte %01100010
    .byte %00111110
    .byte %00000000

;; The dots of the second cursor.
OldMarker:
    .byte %00000000
    .byte %01101100
    .byte %00010000
    .byte %01010100
    .byte %10111010
    .byte %00111000
    .byte %01010100
    .byte %10000010
