; retrocore: style=strict

; The p-code of UCSD Pascal IV.0, SofTech's p-System, for the TI-99/4A's P-Code card: a macro for each instruction
; that the card's operating system uses [PSYSIA83]. A macro has the name of the instruction's long form, and
; assembles the short form where there is one and the value allows it, as the compiler does. The jumps have a macro
; for each length, because their operand is a label that comes later. The names that end with W are for a small
; number in two bytes: the compiler left room for a number that it didn't know yet, as that of a variable of its own.
; It does so for every constant of the segment.
;
; Under .cpu Pcode only. Apple's p-code is another version: Pascal/Pcode.asm.

.cpu Pcode

;; A number below 32768 in one byte or two: a first byte of 128 or more holds the upper seven bits.
;; Parameters:
;;   value = the number
.macro Big value
    .if (value) < 128
        .byte value
    .else
        .byte ((value) >> 8) | $80, (value) & $FF
    .endif
.endmacro

;; Loads a constant: SLDC0 to SLDC31, LDCB up to 255, or LDCI.
;; Parameters:
;;   value = the constant
.macro LDCI value
    .if (value) >= 0 .and (value) < 32
        .byte value
    .elseif (value) >= 0 .and (value) < 256
        .byte $80, value
    .else
        .byte $81, <(value), >(value)
    .endif
.endmacro

; Loading and storing. Offsets count words, and a procedure's or a unit's first variable is number 1.

;; Loads NIL, which is 0 on this machine.
.macro LDCN
    .byte $98
.endmacro

;; Loads a set constant.
;; Parameters:
;;   set = its label in the constant pool
;;   words = how many words it has
.macro LDC set, words
    .byte $83, 2, $80 | (set - ConstantPool) / 512, <((set - ConstantPool) / 2), words
.endmacro

;; Loads a constant's address, as a word offset in the segment, for what takes a constant of the segment.
;; Parameters:
;;   constant = its label in the constant pool
.macro LCO constant
    .byte $82, $80 | (constant - ConstantPool) / 512, <((constant - ConstantPool) / 2)
.endmacro

;; Loads a real constant.
;; Parameters:
;;   constant = its label in the constant pool
.macro LDCRL constant
    .byte $F2, $80 | (constant - ConstantPool) / 512, <((constant - ConstantPool) / 2)
.endmacro

;; Loads a local word: SLDL1 to SLDL16, or LDL.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro LDL offset
    .if (offset) <= 16
        .byte $1F + (offset)
    .else
        .byte $87
        Big offset
    .endif
.endmacro

;; Loads a local variable's address: SLLA1 to SLLA8, or LLA.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro LLA offset
    .if (offset) <= 8
        .byte $5F + (offset)
    .else
        .byte $84
        Big offset
    .endif
.endmacro

;; Stores a local word: SSTL1 to SSTL8, or STL.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro STL offset
    .if (offset) <= 8
        .byte $67 + (offset)
    .else
        .byte $A4
        Big offset
    .endif
.endmacro

;; Loads a word of the unit's global data: SLDO1 to SLDO16, or LDO.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro LDO offset
    .if (offset) <= 16
        .byte $2F + (offset)
    .else
        .byte $85
        Big offset
    .endif
.endmacro

;; Loads the address of a global variable.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro LAO offset
    .byte $86
    Big offset
.endmacro

;; Stores a global word.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro SRO offset
    .byte $A5
    Big offset
.endmacro

;; Loads an intermediate word: SLOD1, SLOD2 or LOD.
;; Parameters:
;;   level = how many procedures out it is
;;   offset = the variable's word offset, from 1
.macro LOD level, offset
    .if (level) <= 2
        .byte $AC + (level)
    .else
        .byte $89, level
    .endif
    Big offset
.endmacro

;; Loads the address of an intermediate variable.
;; Parameters:
;;   level = how many procedures out it is
;;   offset = the variable's word offset, from 1
.macro LDA level, offset
    .byte $88, level
    Big offset
.endmacro

;; Stores an intermediate word.
;; Parameters:
;;   level = how many procedures out it is
;;   offset = the variable's word offset, from 1
.macro STR level, offset
    .byte $A6, level
    Big offset
.endmacro

;; Loads a word of another segment's global data.
;; Parameters:
;;   segment = the segment's number in the unit's environment
;;   offset = the variable's word offset, from 1
.macro LDE segment, offset
    .byte $9A, segment
    Big offset
.endmacro

;; Loads the address of another segment's global variable.
;; Parameters:
;;   segment = the segment's number in the unit's environment
;;   offset = the variable's word offset, from 1
.macro LAE segment, offset
    .byte $9B, segment
    Big offset
.endmacro

;; Stores a word of another segment's global data.
;; Parameters:
;;   segment = the segment's number in the unit's environment
;;   offset = the variable's word offset, from 1
.macro STE segment, offset
    .byte $D9, segment
    Big offset
.endmacro

;; Loads a register of the task: its number is on the stack.
.macro LPR
    .byte $9D
.endmacro

;; Stores a register of the task.
.macro SPR
    .byte $D1
.endmacro

;; <LDL> with a number of two bytes.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro LDLW offset
    .byte $87, $80 | (offset) >> 8, <(offset)
.endmacro

;; <LLA> with a number of two bytes.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro LLAW offset
    .byte $84, $80 | (offset) >> 8, <(offset)
.endmacro

;; <STL> with a number of two bytes.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro STLW offset
    .byte $A4, $80 | (offset) >> 8, <(offset)
.endmacro

;; <LAO> with a number of two bytes.
;; Parameters:
;;   offset = the variable's word offset, from 1
.macro LAOW offset
    .byte $86, $80 | (offset) >> 8, <(offset)
.endmacro

;; <LDA> with a number of two bytes.
;; Parameters:
;;   level = how many procedures out it is
;;   offset = the variable's word offset, from 1
.macro LDAW level, offset
    .byte $88, level, $80 | (offset) >> 8, <(offset)
.endmacro

;; <LAE> with a number of two bytes.
;; Parameters:
;;   segment = the segment's number in the unit's environment
;;   offset = the variable's word offset, from 1
.macro LAEW segment, offset
    .byte $9B, segment, $80 | (offset) >> 8, <(offset)
.endmacro

; Through addresses.

;; <IND> with a number of two bytes.
;; Parameters:
;;   words = how many
.macro INDW words
    .byte $E6, $80 | (words) >> 8, <(words)
.endmacro

;; <INC> with a number of two bytes.
;; Parameters:
;;   words = how many
.macro INCW words
    .byte $E7, $80 | (words) >> 8, <(words)
.endmacro

;; Loads the word at an offset from the address on the stack: SIND0 to SIND7, or IND.
;; Parameters:
;;   offset = how many words from the address
.macro IND offset
    .if (offset) <= 7
        .byte $78 + (offset)
    .else
        .byte $E6
        Big offset
    .endif
.endmacro

;; Stores a word at an address.
.macro STO
    .byte $C4
.endmacro

;; Loads some words from the address on the stack.
;; Parameters:
;;   words = how many
.macro LDM words
    .byte $D0, words
.endmacro

;; Stores some words at an address.
;; Parameters:
;;   words = how many
.macro STM words
    .byte $8E, words
.endmacro

;; Copies some words.
;; Parameters:
;;   kind = 0 for a source in the memory, 1 for a constant
;;   words = how many
.macro MOV kind, words
    .byte $C5, kind
    Big words
.endmacro

;; Loads a byte: its place and the array's address are on the stack.
.macro LDB
    .byte $A7
.endmacro

;; Stores a byte.
.macro STB
    .byte $C8
.endmacro

;; Loads a packed field: its lowest bit, its width and its word's address are on the stack.
.macro LDP
    .byte $C9
.endmacro

;; Stores a packed field.
.macro STP
    .byte $CA
.endmacro

;; Adds a number of words to an address.
;; Parameters:
;;   words = how many
.macro INC words
    .byte $E7
    Big words
.endmacro

;; The address of an array's element.
;; Parameters:
;;   words = an element's size
.macro IXA words
    .byte $D7
    Big words
.endmacro

;; The address, the width and the lowest bit of a packed array's element.
;; Parameters:
;;   elements = how many a word holds
;;   bits = an element's width
.macro IXP elements, bits
    .byte $D8, elements, bits
.endmacro

;; Loads a real from an address.
.macro LDRL
    .byte $F3
.endmacro

;; Stores a real.
.macro STRL
    .byte $F4
.endmacro

;; Copies a parameter by value.
;; Parameters:
;;   words = its size
.macro CAP words
    .byte $AB
    Big words
.endmacro

;; Copies a string parameter by value.
;; Parameters:
;;   characters = its greatest length
.macro CSP characters
    .byte $AC, characters
.endmacro

; Integers, logic and jumps.

;; Adds integers.
.macro ADI
    .byte $A2
.endmacro

;; Subtracts integers.
.macro SBI
    .byte $A3
.endmacro

;; Multiplies integers.
.macro MPI
    .byte $8C
.endmacro

;; Divides integers.
.macro DVI
    .byte $8D
.endmacro

;; The remainder of a division.
.macro MODI
    .byte $8F
.endmacro

;; An integer's absolute value.
.macro ABI
    .byte $E0
.endmacro

;; Negates an integer.
.macro NGI
    .byte $E1
.endmacro

;; Adds 1.
.macro INCI
    .byte $ED
.endmacro

;; Subtracts 1.
.macro DECI
    .byte $EE
.endmacro

;; Reports an execution error if a value is out of its range.
.macro CHK
    .byte $CB
.endmacro

;; Copies the word on the stack.
.macro DUP1
    .byte $E2
.endmacro

;; Exchanges the two words on the stack.
.macro SWAP
    .byte $BD
.endmacro

;; AND of two words.
.macro LAND
    .byte $A1
.endmacro

;; OR of two words.
.macro LOR
    .byte $A0
.endmacro

;; All bits inverted.
.macro LNOT
    .byte $E5
.endmacro

;; NOT of a Boolean.
.macro BNOT
    .byte $9F
.endmacro

;; Integers: equal.
.macro EQUI
    .byte $B0
.endmacro

;; Integers: not equal.
.macro NEQI
    .byte $B1
.endmacro

;; Integers: less or equal.
.macro LEQI
    .byte $B2
.endmacro

;; Integers: greater or equal.
.macro GEQI
    .byte $B3
.endmacro

;; Words without a sign: less or equal.
.macro LEUSW
    .byte $B4
.endmacro

;; Words without a sign: greater or equal.
.macro GEUSW
    .byte $B5
.endmacro

;; Jumps, up to 127 bytes away.
;; Parameters:
;;   target = the label
.macro UJP target
    .assert target - * - 2 <= 127 .and target - * - 2 >= -128
    .byte $8A, <(target - * - 1)
.endmacro

;; Jumps anywhere in the segment.
;; Parameters:
;;   target = the label
.macro UJPL target
    .byte $8B, <(target - * - 2), >(target - * - 1)
.endmacro

;; Jumps for false, up to 127 bytes away.
;; Parameters:
;;   target = the label
.macro FJP target
    .assert target - * - 2 <= 127 .and target - * - 2 >= -128
    .byte $D4, <(target - * - 1)
.endmacro

;; Jumps for false, anywhere in the segment.
;; Parameters:
;;   target = the label
.macro FJPL target
    .byte $D5, <(target - * - 2), >(target - * - 1)
.endmacro

;; Jumps for true, up to 127 bytes away.
;; Parameters:
;;   target = the label
.macro TJP target
    .assert target - * - 2 <= 127 .and target - * - 2 >= -128
    .byte $F1, <(target - * - 1)
.endmacro

;; Compares integers, and jumps if they are not equal.
;; Parameters:
;;   target = the label
.macro EFJ target
    .assert target - * - 2 <= 127 .and target - * - 2 >= -128
    .byte $D2, <(target - * - 1)
.endmacro

;; Compares integers, and jumps if they are equal.
;; Parameters:
;;   target = the label
.macro NFJ target
    .assert target - * - 2 <= 127 .and target - * - 2 >= -128
    .byte $D3, <(target - * - 1)
.endmacro

;; CASE: jumps by a table, or goes on for a value that isn't in it.
;; Parameters:
;;   table = its label in the constant pool
.macro XJP table
    .byte $D6, $80 | (table - ConstantPool) / 512, <((table - ConstantPool) / 2)
.endmacro

; Reals.

;; Makes the integer on the stack a real.
.macro FLT
    .byte $CC
.endmacro

;; Makes a real an integer by leaving out its fraction.
.macro TNC
    .byte $BE
.endmacro

;; RND in SofTech's guide: makes a real an integer by rounding.
.macro ROUND
    .byte $BF
.endmacro

;; Adds reals.
.macro ADR
    .byte $C0
.endmacro

;; Subtracts reals.
.macro SBR
    .byte $C1
.endmacro

;; Multiplies reals.
.macro MPR
    .byte $C2
.endmacro

;; Divides reals.
.macro DVR
    .byte $C3
.endmacro

;; Copies the real on the stack.
.macro DUPR
    .byte $C6
.endmacro

;; A real's absolute value.
.macro ABR
    .byte $E3
.endmacro

;; Negates a real.
.macro NGR
    .byte $E4
.endmacro

;; Reals: equal.
.macro EQREAL
    .byte $CD
.endmacro

;; Reals: less or equal.
.macro LEREAL
    .byte $CE
.endmacro

;; Reals: greater or equal.
.macro GEREAL
    .byte $CF
.endmacro

; Sets, strings and byte arrays.

;; Gives the set on the stack a size, and takes its length away.
;; Parameters:
;;   words = how many
.macro ADJ words
    .byte $C7, words
.endmacro

;; Makes a set of a range.
.macro SRS
    .byte $BC
.endmacro

;; Whether an integer is in a set.
.macro INN
    .byte $DA
.endmacro

;; Union of two sets.
.macro UNI
    .byte $DB
.endmacro

;; Intersection of two sets.
.macro INT
    .byte $DC
.endmacro

;; Difference of two sets.
.macro DIF
    .byte $DD
.endmacro

;; Sets: equal.
.macro EQPWR
    .byte $B6
.endmacro

;; Sets: the first is in the second.
.macro LEPWR
    .byte $B7
.endmacro

;; Sets: the second is in the first.
.macro GEPWR
    .byte $B8
.endmacro

;; Assigns a string.
;; Parameters:
;;   kind = 0 if it is in the memory, 1 for a constant
;;   characters = the variable's greatest length
.macro ASTR kind, characters
    .byte $EB, kind, characters
.endmacro

;; Checks an index into a string.
.macro CSTR
    .byte $EC
.endmacro

;; Strings: equal.
;; Parameters:
;;   first = 1 if the upper operand is a constant, 0 if it is in the memory
;;   second = the same for the lower one
.macro EQSTR first, second
    .byte $E8, first, second
.endmacro

;; Strings: less or equal.
;; Parameters:
;;   first = 1 if the upper operand is a constant, 0 if it is in the memory
;;   second = the same for the lower one
.macro LESTR first, second
    .byte $E9, first, second
.endmacro

;; Strings: greater or equal.
;; Parameters:
;;   first = 1 if the upper operand is a constant, 0 if it is in the memory
;;   second = the same for the lower one
.macro GESTR first, second
    .byte $EA, first, second
.endmacro

;; Byte arrays: equal.
;; Parameters:
;;   first = 1 if the upper operand is a constant, 0 if it is in the memory
;;   second = the same for the lower one
;;   bytes = how many
.macro EQBYT first, second, bytes
    .byte $B9, first, second
    Big bytes
.endmacro

;; Byte arrays: less or equal.
;; Parameters:
;;   first = 1 if the upper operand is a constant, 0 if it is in the memory
;;   second = the same for the lower one
;;   bytes = how many
.macro LEBYT first, second, bytes
    .byte $BA, first, second
    Big bytes
.endmacro

;; Byte arrays: greater or equal.
;; Parameters:
;;   first = 1 if the upper operand is a constant, 0 if it is in the memory
;;   second = the same for the lower one
;;   bytes = how many
.macro GEBYT first, second, bytes
    .byte $BB, first, second
    Big bytes
.endmacro

; Procedures and tasks.

;; Calls a procedure inside this one.
;; Parameters:
;;   procedure = its number
.macro CLP procedure
    .byte $90, procedure
.endmacro

;; Calls a global procedure of this segment.
;; Parameters:
;;   procedure = its number
.macro CGP procedure
    .byte $91, procedure
.endmacro

;; Calls a procedure of the segment that is some levels up: SCIP1, SCIP2 or CIP.
;; Parameters:
;;   level = how many procedures out it is
;;   procedure = its number
.macro CIP level, procedure
    .if (level) <= 2
        .byte $EE + (level), procedure
    .else
        .byte $92, level, procedure
    .endif
.endmacro

;; Calls a procedure inside this one, in another segment.
;; Parameters:
;;   segment = the segment's number in the unit's environment
;;   procedure = its number
.macro CXL segment, procedure
    .byte $93, segment, procedure
.endmacro

;; Calls a global procedure of another segment: SCXG1 to SCXG8, or CXG.
;; Parameters:
;;   segment = the segment's number in the unit's environment
;;   procedure = its number
.macro CXG segment, procedure
    .if (segment) <= 8
        .byte $6F + (segment), procedure
    .else
        .byte $94, segment, procedure
    .endif
.endmacro

;; <CXG> in its long form, which several units use where the short one would do.
;; Parameters:
;;   segment = the segment's number in the unit's environment
;;   procedure = its number
.macro CXGL segment, procedure
    .byte $94, segment, procedure
.endmacro

;; Calls a procedure of another segment that is some levels up.
;; Parameters:
;;   segment = the segment's number in the unit's environment
;;   level = how many procedures out it is
;;   procedure = its number
.macro CXI segment, level, procedure
    .byte $95, segment, level, procedure
.endmacro

;; Calls a formal procedure.
.macro CFP
    .byte $97
.endmacro

;; Returns.
;; Parameters:
;;   words = how many words of data and parameters go
.macro RPU words
    .byte $96
    Big words
.endmacro

;; <RPU> with a number of two bytes.
;; Parameters:
;;   words = how many words of data and parameters go
.macro RPUW words
    .byte $96, $80 | (words) >> 8, <(words)
.endmacro

;; Loads the static link of a procedure some levels up.
;; Parameters:
;;   levels = how many
.macro LSL levels
    .byte $99, levels
.endmacro

;; Signals a semaphore.
.macro SIGNAL
    .byte $DE
.endmacro

;; Waits for a semaphore.
.macro WAIT
    .byte $DF
.endmacro

;; A breakpoint.
.macro BPT
    .byte $9E
.endmacro

;; Does nothing.
.macro NOP
    .byte $9C
.endmacro

;; Machine code follows.
.macro NAT
    .byte $A8
.endmacro
