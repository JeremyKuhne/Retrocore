; retrocore: style=strict

;; The C library: characters, and what the compiler calls for whole numbers.
;;
;; The operators get their operands in DE and HL, and give the result in HL with the zero flag set for 0. Comparisons
;; give 1 for true and 0 for false.

.scope CLibrary continued

;; Makes a small letter a capital one.
;; In: SP = the stack, which after the return address has the character
;; Out: HL = the character
.proc ToUpperCase
    CALL Enter
    LD HL,8
    ADD HL,SP
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD D,B
    LD E,C
    LD HL,'a'
    CALL IsDeNotLower
    JR Z,Done
    LD D,B
    LD E,C
    LD HL,'z'
    CALL IsHlNotLower
    JR Z,Done
    LD H,B
    LD L,C
    LD DE,'a'-'A'
    CALL Xor
    RET
    Done:
    LD H,B
    LD L,C
    RET
.endproc

;; Makes a capital letter a small one.
;; In: SP = the stack, which after the return address has the character
;; Out: HL = the character
.proc ToLowerCase
    CALL Enter
    LD HL,8
    ADD HL,SP
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD D,B
    LD E,C
    LD HL,'A'
    CALL IsDeNotLower
    JR Z,Done
    LD D,B
    LD E,C
    LD HL,'Z'
    CALL IsHlNotLower
    JR Z,Done
    LD H,B
    LD L,C
    LD DE,'a'-'A'
    CALL Xor
    RET
    Done:
    LD H,B
    LD L,C
    RET
.endproc

;; Tells if a character is a blank, a tab or a line feed.
;; In: SP = the stack, which after the return address has the character
;; Out: HL = 1 if it is, or 0
.proc IsBlank
    CALL Enter
    LD HL,8
    ADD HL,SP
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD H,B
    LD L,C
    LD DE,' '
    CALL IsEqual
    JR NZ,Yes
    LD H,B
    LD L,C
    LD DE,Ascii::HT
    CALL IsEqual
    JR NZ,Yes
    LD H,B
    LD L,C
    LD DE,Ascii::LF
    CALL IsEqual
    JR NZ,Yes
    LD HL,0
    RET
    Yes:
    LD HL,1
    RET
.endproc

;; Combines the bits of two numbers with AND.
;; In: HL, DE = the numbers
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, DE
.proc And
    LD A,H
    AND D
    LD H,A
    LD A,L
    AND E
    LD L,A
    OR H
    RET
.endproc

;; Turns the bits of a number around.
;; In: HL = the number
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, DE
.proc Invert
    LD A,H
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    OR H
    RET
.endproc

;; Goes to the address in HL, for a CALL.
;; In: HL = the address
.proc CallHl
    JP [HL]
.endproc

;; Begins a C function with space for its variables: the word after the CALL is their size, negative. The rest of the
;; function runs as a routine, and what follows is its end.
;; Out: SP = the stack for the rest of the function: a return address, the old stack pointer, the variables, BC, the
;;   caller's return address and the arguments
;; Keeps: BC
.proc EnterWithLocals
    POP HL
    PUSH BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD B,H                              ; BC = the rest of the function
    LD C,L
    LD HL,0
    ADD HL,SP
    EX DE,HL                            ; DE = the stack; HL = the size
    ADD HL,SP
    LD SP,HL
    PUSH DE
    LD H,B
    LD L,C
    CALL CallHl
    EX DE,HL
    POP HL
    LD SP,HL
    POP BC
    EX DE,HL                            ; HL = the result
    LD A,H
    OR L
    RET
.endproc

;; Divides two numbers with signs.
;; In: DE = the dividend; HL = the divisor
;; Out: HL = the quotient; zero = set for 0
;; Keeps: BC
.proc Divide
    LD A,D
    XOR H
    LD [ResultSign],A
    CALL DivideSizes
    EX DE,HL
    LD A,[ResultSign]
    OR A
    JP M,Negate
    LD A,L
    OR H
    RET
.endproc

;; Divides two numbers without signs.
;; In: DE = the dividend; HL = the divisor
;; Out: HL = the quotient; zero = set for 0
;; Keeps: BC
.proc DivideUnsigned
    CALL DivideWords
    EX DE,HL
    LD A,L
    OR H
    RET
.endproc

;; Tells if two numbers are equal.
;; In: HL, DE = the numbers
;; Out: HL, DE = 1 or 0; zero = set for 0
;; Keeps: BC
.proc IsEqual
    AND A
    SBC HL,DE
    JR Z,GiveTrue
    ; Falls into GiveFalse.
.endproc

;; Gives 0 for false.
;; Out: HL, DE = 0; zero = set
;; Keeps: BC
.proc GiveFalse
    LD HL,0
    XOR A
    LD D,H
    LD E,L
    RET
.endproc

;; Tells if two numbers aren't equal.
;; In: HL, DE = the numbers
;; Out: HL, DE = 1 or 0; zero = set for 0
;; Keeps: BC
.proc IsNotEqual
    AND A
    SBC HL,DE
    JR Z,GiveFalse
    ; Falls into GiveTrue.
.endproc

;; Gives 1 for true.
;; Out: HL, DE = 1; zero = clear
;; Keeps: BC
.proc GiveTrue
    LD HL,1
    LD A,L
    OR H
    LD D,H
    LD E,L
    RET
.endproc

;; Tells if DE isn't lower than HL, as numbers with signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC
.proc IsDeNotLower
    EX DE,HL
    ; Falls into IsHlNotLower.
.endproc

;; Tells if HL isn't lower than DE, as numbers with signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC, DE
.proc IsHlNotLower
    LD A,H
    XOR D
    JP M,Signs
    XOR A
    SBC HL,DE
    LD H,A
    CCF
    ADC A,0
    LD L,A
    RET
    Signs:
    LD A,D                              ; the signs are different: DE is the lower one if it is negative
    RLCA
    AND 1
    LD L,A
    LD H,0
    RET
.endproc

;; Tells if DE is lower than HL, as numbers with signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC
.proc IsDeLower
    EX DE,HL
    ; Falls into IsHlLower.
.endproc

;; Tells if HL is lower than DE, as numbers with signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC, DE
.proc IsHlLower
    LD A,H
    XOR D
    JP M,Signs
    XOR A
    SBC HL,DE
    LD H,A
    ADC A,0
    LD L,A
    RET
    Signs:
    LD A,H                              ; the signs are different: HL is the lower one if it is negative
    RLCA
    AND 1
    LD L,A
    LD H,0
    RET
.endproc

;; Gives the rest of a division of two numbers with signs. It has the sign of the dividend.
;; In: DE = the dividend; HL = the divisor
;; Out: HL = the rest; zero = set for 0
;; Keeps: BC
.proc Remainder
    LD A,D
    LD [ResultSign],A
    CALL DivideSizes
    LD A,[ResultSign]
    OR A
    JP M,Negate
    LD A,H
    OR L
    RET
.endproc

;; Divides the sizes of two numbers with signs.
;; In: DE = the dividend; HL = the divisor
;; Out: DE = the quotient; HL = the rest; both without a sign
;; Keeps: BC
.proc DivideSizes
    LD A,H
    OR A
    JP P,TestDividend
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    INC HL
    TestDividend:
    LD A,D
    OR A
    JP P,DivideWords
    CPL
    LD D,A
    LD A,E
    CPL
    LD E,A
    INC DE
    JP DivideWords
.endproc

;; Divides two numbers without signs.
;; In: DE = the dividend; HL = the divisor
;; Out: DE = the quotient; HL = the rest; zero = set if the rest is 0
;; Keeps: BC
.proc DivideWords
    PUSH BC
    LD B,H
    LD C,L
    LD HL,0
    LD A,16
    Next:
    ADD HL,HL
    EX DE,HL
    ADD HL,HL
    EX DE,HL
    JP NC,Test
    INC HL
    Test:
    AND A
    SBC HL,BC
    JP NC,Fits
    ADD HL,BC
    DEC A
    JP NZ,Next
    POP BC
    LD A,L
    OR H
    RET
    Fits:
    INC DE
    DEC A
    JP NZ,Next
    POP BC
    LD A,L
    OR H
    RET
.endproc

;; Multiplies two numbers.
;; In: HL, DE = the numbers
;; Out: HL = the low 16 bits of the product; zero = set for 0
;; Keeps: BC
.proc Multiply
    PUSH BC
    LD B,H
    LD C,L
    LD HL,0
    LD A,16
    Next:
    ADD HL,HL
    EX DE,HL
    ADD HL,HL
    EX DE,HL
    JP NC,Count
    ADD HL,BC
    Count:
    DEC A
    JP NZ,Next
    POP BC
    LD A,L
    OR H
    RET
.endproc

;; Changes the sign of a number.
;; In: HL = the number
;; Out: HL = the opposite number; zero = set for 0
;; Keeps: BC, DE
.proc Negate
    LD A,L
    CPL
    LD L,A
    LD A,H
    CPL
    LD H,A
    INC HL
    LD A,L
    OR H
    RET
.endproc

;; Tells if a number is 0: C's `!`.
;; In: HL = the number
;; Out: HL, DE = 1 or 0; zero = set for 0
;; Keeps: BC
.proc IsZero
    LD A,H
    OR L
    JP Z,GiveTrue
    JP GiveFalse
.endproc

;; Combines the bits of two numbers with OR.
;; In: HL, DE = the numbers
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, DE
.proc Or
    LD A,H
    OR D
    LD H,A
    LD A,L
    OR E
    LD L,A
    OR H
    RET
.endproc

;; Shifts a number with a sign to the right.
;; In: DE = the number; HL = how far, of which 5 bits count
;; Out: HL = the result; zero = set for 0
;; Keeps: BC
.proc ShiftRight
    EX DE,HL
    LD A,E
    AND 31
    LD E,A
    JP Z,ShiftLeft::Test                ; only the flags
    LD A,H
    OR H
    JP P,ShiftRightBy
    Next:
    LD A,H
    SCF                                 ; the sign stays 1
    RRA
    LD H,A
    LD A,L
    RRA
    LD L,A
    DEC E
    JP NZ,Next
    OR H
    RET
.endproc

;; Shifts a number to the left.
;; In: DE = the number; HL = how far, of which 5 bits count
;; Out: HL = the result; zero = set for 0
;; Keeps: BC
.proc ShiftLeft
    EX DE,HL
    LD A,E
    AND 31
    LD E,A
    JP Z,Test
    Next:
    ADD HL,HL
    DEC E
    JP NZ,Next
    Test:
    LD A,L
    OR H
    RET
.endproc

; retrocore: ignore=keeps:A -- the AND A leaves it as it is
;; Subtracts a number from another one.
;; In: DE = the number; HL = what is subtracted
;; Out: HL = the difference; zero = set for 0
;; Keeps: A, BC
.proc Subtract
    EX DE,HL
    AND A
    SBC HL,DE
    RET
.endproc

;; Goes to one of several addresses by a number: C's `switch`. The table follows the CALL: the count of numbers, each
;; number with its address, and an address for all others.
;; In: HL = the number
;; Keeps: BC
.proc Switch
    EX DE,HL
    POP HL
    PUSH BC
    LD B,D                              ; BC = the number
    LD C,E
    LD E,[HL]
    INC HL
    LD D,[HL]                           ; DE = the count
    Next:
    DEC DE
    LD A,D
    OR A
    JP M,Go                             ; none of them
    INC HL
    LD A,C
    CP [HL]
    JP Z,TestHigh
    INC HL
    Skip:
    INC HL
    INC HL
    JP Next
    TestHigh:
    INC HL
    LD A,B
    CP [HL]
    JP NZ,Skip
    Go:
    INC HL                              ; HL = the place of the address to go to
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    POP BC
    JP [HL]
.endproc

;; Tells if DE isn't lower than HL, as numbers without signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC
.proc IsDeNotBelow
    EX DE,HL
    ; Falls into IsHlNotBelow.
.endproc

;; Tells if HL isn't lower than DE, as numbers without signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC, DE
.proc IsHlNotBelow
    XOR A
    SBC HL,DE
    LD H,A
    CCF
    ADC A,0
    LD L,A
    RET
.endproc

;; Tells if DE is lower than HL, as numbers without signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC
.proc IsDeBelow
    EX DE,HL
    ; Falls into IsHlBelow.
.endproc

;; Tells if HL is lower than DE, as numbers without signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC, DE
.proc IsHlBelow
    XOR A
    SBC HL,DE
    LD H,A
    ADC A,0
    LD L,A
    RET
.endproc

;; Shifts a number without a sign to the right.
;; In: DE = the number; HL = how far, of which 5 bits count
;; Out: HL = the result; zero = set for 0
;; Keeps: BC
.proc ShiftRightUnsigned
    EX DE,HL
    LD A,E
    AND 31
    LD E,A
    JP Z,ShiftLeft::Test
    ; Falls into ShiftRightBy.
.endproc

;; Shifts a number to the right, with zeros from the left.
;; In: HL = the number; E = how far, not 0
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, D
.proc ShiftRightBy
    LD A,H
    OR A
    RRA
    LD H,A
    LD A,L
    RRA
    LD L,A
    DEC E
    JP NZ,ShiftRightBy
    OR H
    RET
.endproc

;; Combines the bits of two numbers with exclusive-or.
;; In: HL, DE = the numbers
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, DE
.proc Xor
    LD A,H
    XOR D
    LD H,A
    LD A,L
    XOR E
    LD L,A
    OR H
    RET
.endproc

;; Begins a routine with three arguments: copies them to <Arguments>, and lets the routine return to <TestResult>.
;; In: SP = the stack, with the return addresses of this routine and of its caller, and the arguments
;; Out: SP = the stack, with the address of <TestResult> and BC of the caller
.proc TakeArguments
    POP DE
    LD HL,2
    ADD HL,SP
    PUSH BC
    PUSH DE
    LD DE,Arguments
    LD BC,3*2
    LDIR
    LD HL,TestResult
    EX [SP],HL                          ; HL = the rest of the routine
    JP [HL]
.endproc

;; Ends a routine that began with <TakeArguments>.
;; In: SP = the stack, with BC of the caller
;; Out: zero = set if HL is 0
.proc TestResult
    POP BC
    LD A,H
    OR L
    RET
.endproc

;; Gets the word after the first one of a structure.
;; In: HL = the structure's address
;; Out: HL = the word; zero = set for 0
;; Keeps: BC, DE
.proc GetSecondWord
    INC HL
    INC HL
    ; Falls into GetWord.
.endproc

;; Gets a word.
;; In: HL = its address
;; Out: HL = the word; zero = set for 0
;; Keeps: BC, DE
.proc GetWord
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    RET
.endproc

.endscope
