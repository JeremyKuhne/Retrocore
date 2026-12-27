; retrocore: style=strict

;; The C library: strings, and jumps out of functions.
;;
;; These are routines for C functions, with their arguments on the stack.

.scope CLibrary continued

;; Compares two strings with 0 at their ends.
;; In: SP = the stack, which after the return address has the addresses of the strings
;; Out: HL = 0 if they are the same, 1 if the first one is higher, or -1; zero = set for 0
.proc CompareStrings
    LD HL,2
    ADD HL,SP
    PUSH BC
    LD BC,$7FFF                         ; the most characters
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ; Falls into CompareUpTo.
.endproc

;; Compares two strings up to a number of characters.
;; In: DE, HL = the first and the second string; BC = the most characters; BC of the caller on the stack
;; Out: HL, F = as <CompareStrings>
.proc CompareUpTo
    LD A,B
    OR C
    JP Z,Same
    LD A,[DE]
    CP [HL]
    JP NZ,Different
    OR A
    JP Z,Same
    INC HL
    INC DE
    DEC BC
    JP CompareUpTo
    Same:
    POP BC
    LD HL,0
    RET
    Different:
    POP BC
    JP C,Lower
    LD HL,1
    LD A,L
    OR H
    RET
    Lower:
    LD HL,-1 & $FFFF
    LD A,L
    OR H
    RET
.endproc

;; Copies a string with 0 at its end.
;; In: SP = the stack, which after the return address has where it goes, the string
;; Out: HL = where it went
.proc CopyString
    LD HL,2
    ADD HL,SP
    PUSH BC
    LD BC,$7FFF                         ; the most characters
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ; Falls into CopyUpTo.
.endproc

;; Copies a string up to a number of characters.
;; In: DE = where it goes; HL = the string; BC = the most characters; the result and BC of the caller on the stack
;; Out: HL = the result
.proc CopyUpTo
    LD A,B
    OR C
    JP Z,EndCopy
    LD A,[HL]
    LD [DE],A
    OR A
    JP Z,EndCopy
    INC HL
    INC DE
    DEC BC
    JP CopyUpTo
.endproc

;; Ends <CopyUpTo>.
;; In: SP = the stack, with the result and BC of the caller
;; Out: HL = the result
.proc EndCopy
    POP HL
    POP BC
    RET
.endproc

;; Counts the characters of a string.
;; In: SP = the stack, which after the return address has the address of the string, with 0 at its end
;; Out: HL = the number; zero = set for 0
.proc GetLength
    LD HL,2
    ADD HL,SP
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD DE,0
    XOR A
    Next:
    CP [HL]
    JP Z,Done
    INC DE
    INC HL
    JP Next
    Done:
    EX DE,HL
    LD A,L
    OR H
    RET
.endproc

;; Compares two strings, but not more than a number of characters. Nothing calls it.
;; In: SP = the stack, which after the return address has the addresses of the strings, the number
;; Out: HL, F = as <CompareStrings>
.proc ComparePart
    LD HL,2
    ADD HL,SP
    PUSH BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    POP DE
    JP CompareUpTo
.endproc

;; Copies a string to the end of another one.
;; In: SP = the stack, which after the return address has the string to go on with, the string to copy
;; Out: HL = the first string
.proc AppendString
    PUSH BC
    LD BC,$7FFF                         ; the most characters
    LD HL,4
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    Next:
    LD A,B
    OR C
    JP Z,EndCopy
    LD A,[HL]
    OR A
    JP Z,Found
    INC HL
    DEC BC
    JP Next
    Found:
    EX DE,HL
    JP CopyUpTo
.endproc

;; Notes the place in the program and on the stack, for <JumpToPlace>: C's `setjmp`.
;; In: SP = the stack, which after the return address has the address of 4 bytes for it
;; Out: HL = 0; zero = set. After <JumpToPlace> it returns again, with another number.
.proc NotePlace
    POP DE                              ; DE = the return address
    POP HL
    PUSH HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    PUSH DE
    EX DE,HL
    LD HL,0
    ADD HL,SP
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    XOR A
    LD H,A
    LD L,A
    RET
.endproc

;; Goes back to where <NotePlace> was called: C's `longjmp`.
;; In: SP = the stack, which after the return address has the address of the 4 bytes, the number to give
;; Out: HL = the number; zero = set for 0
.proc JumpToPlace
    POP HL                              ; the return address, which isn't used
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    EX DE,HL                            ; HL = the stack then; DE = the return address then
    LD [HL],E
    INC HL
    LD [HL],D
    DEC HL
    POP DE                              ; the number
    LD SP,HL
    EX DE,HL
    LD A,H
    OR L
    RET
.endproc

.endscope
