; retrocore: style=strict

;; The functions. Each gets its argument in HL, and returns its value there.

;; The functions' names, and after each the address of its routine. A 0 ends them.
Functions:
    FunctionName "PEEK", NUMBER_ARGUMENT
    .word PeekFunction
    FunctionName "CHR$", NUMBER_ARGUMENT
    .word ChrFunction
    FunctionName "CODE", 0
    .word PeekFunction
    FunctionName "RND", NUMBER_ARGUMENT
    .word RandomFunction
    FunctionName "TL$", 0
    .word TailFunction
    FunctionName "USR", NUMBER_ARGUMENT
    .word LoadPrintPlace::GoToHl
    FunctionName "STR$", NUMBER_ARGUMENT
    .word StrFunction
    FunctionName "ABS", NUMBER_ARGUMENT
    .word TakeSigns::TakeSign
    .byte 0

;; The function RND: a number from 1 to its argument.
;;
;; The seed goes to seed*77 mod 65537, and the value is 1 more than its part of 65536 times the argument, without the
;; fraction. A seed of 0 stands for 65536, but the next one is 1 too low then.
;; In: HL = the argument
;; Out: HL = the number
.proc RandomFunction
    PUSH HL
    LD HL,[RandomSeed]
    LD DE,77
    LD A,H
    OR L
    JR Z,Zero                           ; 65536 is -1 mod 65537, so it is -77, without the 1 of the `INC` below
    CALL MultiplyUnsigned               ; BC and HL = the product
    AND A
    SBC HL,BC                           ; 65536 is -1: the low word less the high one
    JR NC,Store
    INC HL                              ; 65537 more, in 16 bits
    JR Store
    Zero:
    SBC HL,DE
    Store:
    LD [RandomSeed],HL
    POP DE                              ; the argument
    CALL MultiplyUnsigned
    LD H,B                              ; the high word
    LD L,C
    INC HL
    RET
.endproc

;; The function STR$: a number as a string.
;; In: HL = the number
;; Out: HL = the string, in the workspace
;; Errors: Out of memory
.proc StrFunction
    EXX

    ; BC is the column for printing too, which leaves room for all of them.
    LD BC,7                             ; 6 characters and the end
    RST $30
    JR NC,ChrFunction::Empty
    PUSH DE
    EXX                                 ; the other DE = where it goes
    LD B,H
    LD C,L
    CALL PrintNumber
    EXX
    LD A,END_OF_STRING
    LD [DE],A
    Drop:
    POP HL
    RET
.endproc

;; The functions PEEK, and CODE, for a string's first character. An empty string gives 1.
;; In: HL = the address
;; Out: HL = the byte
.proc PeekFunction
    LD L,[HL]
    LD H,0
    RET
.endproc

;; The function CHR$: a string of one character.
;; In: L = its code
;; Out: HL = the string, in the workspace
;; Errors: Out of memory
.proc ChrFunction
    LD BC,2
    LD A,L
    RST $30
    JR NC,Empty
    StoreEnd:
    LD [HL],END_OF_STRING
    DEC HL
    LD [HL],A
    RET
    Empty:
    LD HL,ChrFunction::StoreEnd+1       ; the instruction's <END_OF_STRING>, as an empty string
    RET
.endproc

;; The function TL$: a string without its first character.
;; In: HL = the string
;; Out: HL = the rest, in the same place
.proc TailFunction
    LD A,[HL]
    DEC A
    RET Z                               ; it is empty
    INC HL
    RET
.endproc
