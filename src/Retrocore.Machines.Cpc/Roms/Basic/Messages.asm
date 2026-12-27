; retrocore: style=strict

;; The errors' messages.

.scope Messages

.if MODEL != 464

;; Parts of the messages. A byte below 32 stands for another part, and the last byte of each has its highest bit set.
Words:
    .byte 'p', 'e'|$80                      ; 0: `pe`
    .byte 'i', 'n'|$80                      ; 1: `in`
    .byte 'e', 'r'|$80                      ; 2: `er`
    .byte 'e', 'x'|$80                      ; 3: `ex`
    .byte "io", 'n'|$80                     ; 4: `ion`
    .byte " f", 'u'|$80                     ; 5: ` fu`
    .byte "co", 'm'|$80                     ; 6: `com`
    .byte "ra", 'n'|$80                     ; 7: `ran`
    .byte "t ", 'o'|$80                     ; 8: `t o`
    .byte "me", 'n'|$80                     ; 9: `men`
    .byte "te", 'd'|$80                     ; 10: `ted`
    .byte "WEN", 'D'|$80                    ; 11: `WEND`
    .byte 'o', $00, 'n'|$80                 ; 12: `open`
    .byte "File", ' '|$80                   ; 13: `File `
    .byte "not", ' '|$80                    ; 14: `not `
    .byte "too", ' '|$80                    ; 15: `too `
    .byte " mi", 's'|$80                    ; 16: ` mis`
    .byte 'L', $01, 'e', ' '|$80            ; 17: `Line `
    .byte "NEX", 'T'|$80                    ; 18: `NEXT`
    .byte 's', $04, ' '|$80                 ; 19: `sion `
    .byte $05, 'l', 'l'|$80                 ; 20: ` full`
    .byte ' ', $02, "ro", 'r'|$80           ; 21: ` error`
    .byte "RESUM", 'E'|$80                  ; 22: `RESUME`
    .byte "Str", $01, 'g', ' '|$80          ; 23: `String `
    .byte ' ', $06, "man", 'd'|$80          ; 24: ` command`
    .byte $10, 's', $01, 'g'|$80            ; 25: ` missing`
    .byte "Unknow", 'n'|$80                 ; 26: `Unknown`
    .byte $0F, "lon", 'g'|$80               ; 27: `too long`
    .byte "already", ' '|$80                ; 28: `already `
    .byte "Un", $03, "pec", $0A, ' '|$80    ; 29: `Unexpected `
    .byte "irect", $18|$80                  ; 30: `irect command`

;; The errors' messages, in the same form as <Words>. The first one is for numbers that aren't errors of BASIC.
Messages:
    .byte $1A, $15|$80                      ; `Unknown error`
    .byte $1D, $12|$80                      ; `Unexpected NEXT`
    .byte "Syntax", $15|$80                 ; `Syntax error`
    .byte $1D, "RETUR", 'N'|$80             ; `Unexpected RETURN`
    .byte "DATA ", $03, "haus", $0A|$80     ; `DATA exhausted`
    .byte "Impro", $00, "r argu", $09, 't'|$80 ; `Improper argument`

OverflowMessage:
    .byte "Ov", $02, "flo", 'w'|$80         ; `Overflow`
    .byte "Memory", $14|$80                 ; `Memory full`
    .byte $11, "does ", $0E, $03, "is", 't'|$80 ; `Line does not exist`
    .byte "Subscrip", $08, 'u', $08, "f ", $07, 'g', 'e'|$80 ; `Subscript out of range`
    .byte "Array ", $1C, "di", $09, 's', $04, 'e', 'd'|$80 ; `Array already dimensioned`

DivisionByZeroMessage:
    .byte "Divi", $13, "by z", $02, 'o'|$80 ; `Division by zero`
    .byte "Invalid d", $1E|$80              ; `Invalid direct command`
    .byte "Ty", $00, $10, "matc", 'h'|$80   ; `Type mismatch`
    .byte $17, "space", $14|$80             ; `String space full`
    .byte $17, $1B|$80                      ; `String too long`
    .byte $17, $03, "pres", $13, $0F, $06, "pl", $03|$80 ; `String expression too complex`
    .byte "Can", $0E, "CONT", $01, 'u', 'e'|$80 ; `Cannot CONTinue`
    .byte $1A, " us", $02, $05, "nct", $04|$80 ; `Unknown user function`
    .byte $16, $19|$80                      ; `RESUME missing`
    .byte $1D, $16|$80                      ; `Unexpected RESUME`
    .byte 'D', $1E, " foun", 'd'|$80        ; `Direct command found`
    .byte 'O', $00, $07, 'd', $19|$80       ; `Operand missing`
    .byte $11, $1B|$80                      ; `Line too long`
    .byte "EOF me", 't'|$80                 ; `EOF met`
    .byte $0D, "ty", $00, $15|$80           ; `File type error`
    .byte $12, $19|$80                      ; `NEXT missing`
    .byte $0D, $1C, $0C|$80                 ; `File already open`
    .byte $1A, $18|$80                      ; `Unknown command`
    .byte $0B, $19|$80                      ; `WEND missing`
    .byte $1D, $0B|$80                      ; `Unexpected WEND`
    .byte $0D, $0E, $0C|$80                 ; `File not open`
    .byte "Broken ", $01|$80                ; `Broken in`

;; Writes one of <Words>.
;; In: A = its number
;; Keeps: BC
.proc ShowPart
    LD DE,Words
    CALL SkipParts
    ; Falls into Show.
.endproc

;; Writes a message, or a part of one.
;; In: DE = the message
;; Keeps: BC
.proc Show
    PUSH DE
    LD A,[DE]
    AND $7F
    CP ' '                              ; a part has a number below 32
    CALL NC,Streams::WriteCharacter
    CALL C,ShowPart
    POP DE
    LD A,[DE]
    INC DE
    RLA
    JR NC,Show
    RET
.endproc

.endif

.if MODEL = 464

;; Finds an error's message.
;; In: A = the error
;; Out: DE = the message
;; Keeps: C, HL, IX, IY
.proc Find
    LD DE,Messages
    CP 31
    RET NC
    OR A
    RET Z
    LD B,A
    Next:
    LD A,[DE]
    INC DE
    OR A
    JR NZ,Next
    DEC B
    JR NZ,Next
    LD A,[DE]
    OR A
    JR Z,Find
    RET
.endproc

.else

;; Finds an error's message.
;; In: A = the error
;; Out: DE = the message
;; Keeps: BC, HL, IX, IY
.proc Find
    LD DE,Messages
    CP 33
    RET NC
    ; Falls into SkipParts.
.endproc

.endif

.if MODEL = 464

;; The errors' messages. The first one is for numbers that aren't errors of BASIC.
Messages:
    .byte "Unknown error", 0
    .byte "Unexpected NEXT", 0
    .byte "Syntax error", 0
    .byte "Unexpected RETURN", 0
    .byte "DATA exhausted", 0
    .byte "Improper argument", 0

OverflowMessage:
    .byte "Overflow", 0
    .byte "Memory full", 0
    .byte "Line does not exist", 0
    .byte "Subscript out of range", 0
    .byte "Array already dimensioned", 0

DivisionByZeroMessage:
    .byte "Division by zero", 0
    .byte "Invalid direct command", 0
    .byte "Type mismatch", 0
    .byte "String space full", 0
    .byte "String too long", 0
    .byte "String expression too complex", 0
    .byte "Cannot CONTinue", 0
    .byte "Unknown user function", 0
    .byte "RESUME missing", 0
    .byte "Unexpected RESUME", 0
    .byte "Direct command found", 0
    .byte "Operand missing", 0
    .byte "Line too long", 0
    .byte "EOF met", 0
    .byte "File type error", 0
    .byte "NEXT missing", 0
    .byte "File already open", 0
    .byte "Unknown command", 0
    .byte "WEND missing", 0
    .byte "Unexpected WEND", 0

.endif

.if MODEL != 464

;; Skips messages or words.
;; In: DE = the first one; A = how many
;; Out: DE = the one after them
;; Keeps: BC, HL, IX, IY
.proc SkipParts
    OR A
    RET Z
    PUSH BC
    LD B,A
    Next:
    LD A,[DE]
    INC DE
    RLA
    JR NC,Next
    DJNZ Next
    POP BC
    RET
.endproc

.endif

.if MODEL = 664

    .res 25, $C7                        ; not used

.elseif MODEL = 6128

    .byte $D3                           ; not used
    .res 24, $C7                        ; not used

.endif

.endscope
