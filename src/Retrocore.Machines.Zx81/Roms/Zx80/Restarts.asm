; retrocore: style=strict

;; The restarts, which a program calls with a byte, and the interrupt that ends a line of the picture.

;; Starts the computer when it is switched on.
;; See: <TestRam>
.proc Start
    LD HL,TOP_OF_MEMORY                 ; where to look for the end of RAM from
    LD A,ROM_END                        ; the high byte of the address to stop at
    JP TestRam
.endproc

;; Keeps an error's code, which follows the `RST $08`, and returns to what called the routine that has the restart.
;;
;; Nothing stops at once: <NewLineKey::RunLine> looks at <ErrorNumber> after each statement. The first error of a
;; statement stays.
.proc Restart08
    POP HL
    LD L,[HL]
    BIT NO_ERROR,[IY]                   ; the first one
    JR StoreError
.endproc

;; Prints a character.
;; In: A = the character
;; Out: carry = set if there was room for it
;; See: <PrintCharacter::Print>
.proc Restart10
    JP PrintCharacter::Print
.endproc

;; Stores an error's code if there is none yet.
;; In: L = the code; zero = clear if there is none
.proc StoreError
    RET Z
    LD [IY],L
    RET
.endproc

;; Goes to BASIC's next character, going past the cursor only.
;; Out: A = the character; HL = <TextPointer>, its address
.proc Restart18
    JR AdvanceText
.endproc

;; Gets BASIC's current character, going past the cursor and spaces.
;; Out: A = the character; HL = <TextPointer>, its address
.proc GetCharacter
    LD HL,[TextPointer]
    LD A,[HL]
    Test:
    AND A
    RET NZ                              ; it is no space
.endproc

;; Goes to BASIC's next character, going past the cursor and spaces.
;; Out: A = the character; HL = <TextPointer>, its address
.proc Restart20
    CALL AdvanceText
    JR GetCharacter::Test
.endproc

;; Reads the expression that follows a character.
;; In: HL = the character's address
;; Out: Flags = <IS_NUMBER> is set for a number; Value = the value, if the program runs; A = 0; HL = the address of the
;; character after it
.proc EvaluateAfter
    CALL AdvanceText::SkipCursor
.endproc

;; Reads the expression at <TextPointer>.
;; Out: Flags = <IS_NUMBER> is set for a number; Value = the value, if the program runs; A = 0; HL = the address of the
;; character after it
.proc Restart28
    CALL GetCharacter
    LD B,0                              ; the lowest priority, which ends the expression
    JP Evaluate
.endproc

;; Makes room at the end of the workspace.
;; In: BC = the count of bytes
;; Out: carry = set if there was room; DE = the first of them; HL = the last; BC = the count
;; Errors: Out of memory
.proc Restart30
    CALL TestRoom
    RET NC
    PUSH BC
    JP MakeWorkspace
.endproc

;; The interrupt, at the end of each line of the picture's dots.
;;
;; The Z80 runs the copy of <DisplayFile> from $C000, and the hardware shows it, a <NEWLINE> being a `HALT`. Bit 6 of
;; its refresh address, once it is 0, interrupts. C counts the 8 lines of a character and B the lines of text.
;; In: B = the lines of text left; C = the lines of dots left in this one; HL = the line's text; A = the refresh address
;; that a line starts with; the return address = the text after the <NEWLINE>
.proc Interrupt
    DEC C
    JP NZ,SameText                      ; the same text again
    POP HL                              ; the return address is the next line of text
    DEC B
    RET Z                               ; the picture is done
    SET 3,C                             ; C = 8 again, as it is 0
    Show:
    LD R,A                              ; R counts up from A to the next interrupt
    EI
    JP [HL]
    SameText:
    POP DE                              ; drops the next line's address, as HL still has this one's
    RET Z                               ; it isn't 0 here: this only takes the time that `RET Z` would
    JR Show
.endproc

;; Reads an expression in brackets.
;; In: HL = the opening bracket
;; Out: A = the character after the closing one; HL = its address; <Value> = the value, if the program runs
;; Errors: Nonsense
.proc EvaluateInBrackets
    CALL EvaluateAfter
    LD A,[HL]
    ;; Goes past a closing bracket.
    ;; In: A = the character that has to be one; HL = its address
    ;; Errors: Nonsense
    CloseBracket:
    CP Token::CLOSE_BRACKET
    JP NZ,GetNumber::Nonsense
.endproc

;; Goes to the next character, going past the cursor only.
;; Out: A = the character; HL = <TextPointer>, its address
;; Keeps: BC, DE
.proc AdvanceText
    LD HL,[TextPointer]
    ;; Goes to the character after HL, the same way.
    SkipCursor:
    INC HL
    LD [TextPointer],HL
    LD A,[HL]
    CP CURSOR_CODE
    RET NZ
    LD [Cursor],HL                      ; the editor finds the cursor by this
    BIT KEYWORD_PLACE,[IY+InputFlags-ErrorNumber] ; no keyword can start here
    JR Z,SkipCursor
    SET KEYWORD_MODE,[IY+Flags-ErrorNumber]
    JR SkipCursor
.endproc
