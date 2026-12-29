; retrocore: style=strict

;; Printing characters.

;; Goes on with <Restart08>.
;; In: A = the character; zero = clear if it goes to the line that is typed
.proc PrintCharacter
    JR Z,ToOutput
    CALL InsertOrEnd
    EXX
    RET
    ToOutput:
    LD B,A
    LD HL,[OutputRoutine]
    LD A,H
    OR L
    LD A,B
    JR Z,ToScreen
    JP [HL]                             ; the program's own routine for it
    ;; Prints a character on the screen, in its place at <PrintAddress>.
    ;; In: A = the character, or a <RETURN> for a new line
    ToScreen:
    LD HL,[PrintAddress]
    LD DE,[InputBuffer]
    EX DE,HL
    SCF
    SBC HL,DE                           ; the row above the typed line is full
    EX DE,HL
    CALL C,ScrollUp
    CP RETURN
    JR Z,NextColumn
    LD [HL],A
    INC HL
    JR Done
    NextColumn:
    INC HL
    LD A,L
    AND SCREEN_COLUMNS-1
    JR NZ,NextColumn
    Done:
    LD [PrintAddress],HL
    EXX
    RET
.endproc

;; Moves what is printed a row up.
;; Out: A = the same as before
.proc ScrollUp
    PUSH AF
    LD HL,PrintAddress
    CALL MovePointerUp
    POP AF
    LD HL,[InputBuffer]
    LD DE,Screen+SCREEN_COLUMNS
    ;; Moves rows of the screen one up, and clears the last.
    ;; In: DE = the start; HL = the end
    MoveRowsUp:
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    LD HL,$10000-SCREEN_COLUMNS
    ADD HL,DE
    EX DE,HL
    LDIR
    LD B,SCREEN_COLUMNS
    ClearRow:
    DEC HL
    LD [HL],' '
    DJNZ ClearRow
    RET
.endproc

;; Takes a row off an address.
;; In: HL = where the address is
;; Out: HL = after it
;; Keeps: BC, DE
.proc MovePointerUp
    LD A,[HL]
    SUB SCREEN_COLUMNS
    LD [HL],A
    INC HL
    JR NC,Done
    DEC [HL]
    Done:
    INC HL
    RET
.endproc
