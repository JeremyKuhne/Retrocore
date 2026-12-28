; retrocore: style=strict

;; Listing the program: LIST, LLIST, and the listing above the edited line.

;; The statement LLIST: lists the program on the printer.
;; Also: LLIST (ZX81ROM)
.proc LlistStatement
    SET TO_PRINTER,[IY+Flags-ErrorNumber]
    ;; The statement LIST: lists the program, from a line or from the start.
    ;; Also: LIST (ZX81ROM)
    ListStatement:
    CALL GetWord
    LD A,B
    AND $3F                             ; no higher than 16383
    LD H,A
    LD L,C
    LD [EditedLine],HL
    CALL FindLine
    ;; Lists the program from the line at HL. When the screen is full, the error Out of screen ends it.
    ;; Also: LIST_PROG (ZX81ROM)
    List:
    LD E,0                              ; the current line is still to come
    ;; Also: UNTIL_END (ZX81ROM)
    NextLine:
    CALL ListLine
    JR NextLine
.endproc

;; Lists a line. At the program's end it returns to what called the routine that called this one.
;; In: HL = the line; E = 1 if the lines before it were before the current one
;; Out: HL = the next line; E = 0 if the line is after the current one, 1 if it is before it
;; Also: OUT_LINE (ZX81ROM)
.proc ListLine
    LD BC,[EditedLine]
    CALL CompareLineNumber
    LD D,'>'|INVERSE
    JR Z,HaveMarker
    LD DE,0
    RL E
    ;; Also: TEST_END (ZX81ROM)
    HaveMarker:
    LD [IY+LoopCounter-ErrorNumber],E
    LD A,[HL]
    CP $40
    POP BC
    RET NC                              ; the program's end
    PUSH BC
    CALL PrintLineNumber::PrintAtHl
    INC HL
    LD A,D
    RST $10
    INC HL
    INC HL
    ;; Lists a line's text at HL, for the edited line too.
    ;; Also: COPY_LINE (ZX81ROM)
    Text:
    LD [TextPointer],HL
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    ;; Also: MORE_LINE (ZX81ROM)
    NextCharacter:
    LD BC,[ErrorPosition]
    LD HL,[TextPointer]
    AND A
    SBC HL,BC
    JR NZ,AfterError                    ; the error isn't here
    LD A,'S'|INVERSE
    RST $10
    ;; Also: TEST_NUM (ZX81ROM)
    AfterError:
    LD HL,[TextPointer]
    LD A,[HL]
    INC HL
    CALL SkipNumber
    LD [TextPointer],HL
    JR Z,NextCharacter                  ; it was a number's hidden form
    CP CURSOR_CODE
    JR Z,Cursor
    CP NEWLINE
    JR Z,PrintDigit::Print
    BIT 6,A                             ; no word
    JR Z,Print
    CALL PrintToken
    JR NextCharacter
    ;; Also: NOT_TOKEN (ZX81ROM)
    Print:
    RST $10
    JR NextCharacter
    ;; Prints the cursor: K or L, or F or G in those modes.
    ;; Also: OUT_CURS (ZX81ROM)
    Cursor:
    LD A,[CursorMode]
    LD B,'F'|INVERSE
    AND A
    JR NZ,AddMode                       ; bit 2 is set for G
    LD A,[Flags]
    LD B,'K'|INVERSE                    ; bit 2 is <LETTER_MODE>
    ;; Also: FLAGS_2 (ZX81ROM)
    AddMode:
    RRA
    RRA
    AND 1
    ADD A,B
    CALL PrintCharacter::Space
    JR NextCharacter
.endproc

;; Goes past a number's hidden form.
;; In: HL = the byte after the character; A = the character
;; Out: HL = the one after the number, if A was <NUMBER_FOLLOWS>; zero = set if it was
;; Keeps: A, BC, DE
;; Also: NUMBER (ZX81ROM)
.proc SkipNumber
    CP NUMBER_FOLLOWS
    RET NZ
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    RET
.endproc
