; retrocore: style=strict

;; Makes text of numbers. D holds how, by the flags of <Format>.

.scope Formatting continued

;; Writes an integer without a sign.
;; In: HL = the integer
.proc ShowInteger
.if MODEL = 464
    CALL Values::SetInteger
.endif
    CALL IntegerToText
    JP Streams::ShowText
.endproc

;; Makes text of an integer without a sign.
;; In: HL = the integer; the 464 takes the value instead
;; Out: HL = the text, with a 0 after it
;; Keeps: BC, DE, IY
.proc IntegerToText
    PUSH DE
    PUSH BC
.if MODEL != 464
    CALL Values::SetInteger
.endif
    CALL Numbers::UnsignedToDecimal
    XOR A
    CALL FormatBinary
    INC HL                              ; no space for the sign
    POP BC
    POP DE
    RET
.endproc

;; Makes text of the value, without a space before it.
;; Out: HL = the text, with a 0 after it
;; Keeps: BC, DE
.proc ValueToText
    PUSH DE
    PUSH BC
    XOR A
    CALL FormatValue
    POP BC
    POP DE
    LD A,[HL]
    CP ' '
    RET NZ
    INC HL
    RET
.endproc

;; Makes text of the value for PRINT.
;; Out: HL = the text, with a 0 after it
.proc ValueForPrint
    LD A,Format::EXPONENT
    ; Falls into FormatValue.
.endproc

;; Makes text of the value.
;; In: A = <Format>; with <Format::FIXED> also H = the places before the point, and L = those after it with the point
;; Out: HL = the text, with a 0 after it
.proc FormatValue
    LD [Places],HL
    PUSH AF
    CALL Numbers::ToDecimal
    POP AF
    ; Falls into FormatBinary.
.endproc

;; Makes text of a whole number and a power of 10.
;; In: A = <Format>; HL, B, C and E as <Math::ToDecimal> gives them
;; Out: HL = the text, with a 0 after it
;; Keeps: IX, IY
.proc FormatBinary
    PUSH BC
    LD D,A
    PUSH DE
.if MODEL = 464
    EX DE,HL
    LD HL,TextEnd
    LD [HL],0
    LD [End],HL
.endif
    CALL ToDigits
    POP DE
    CALL PlacePoint
    CALL AddCommas
.if MODEL = 464
    LD E,B
    POP BC
    LD A,E
.else
    POP AF                              ; A = the sign
    LD E,A                              ; B = the digits before the point
    LD A,B
.endif
    OR A
    CALL Z,AddZero
    CALL AddCurrency
    CALL AddSign
    CALL Pad
    LD A,D
    RRA
    RET NC
    DEC HL                              ; the number has more places than there is room for
    LD [HL],'%'
    RET
.endproc

;; Puts the point and the exponent into the digits.
;; In: HL = the digits; C = how many; E = the exponent; D = <Format>
;; Out: HL = the text; B = the digits before the point
;; Keeps: IX, IY
.proc PlacePoint
    LD A,D
    ADD A,A
    JR NC,Free
    JP M,WithExponent
    LD A,E
    ADD A,C
.if MODEL = 464
    SUB 10
    JP M,Fixed
    LD D,Format::TOO_LONG
.else
    SUB 21
    JP M,Fixed
    LD A,D
    OR Format::EXPONENT|Format::TOO_LONG
    LD D,A
    JR WithExponent
.endif
    Scientific:
    LD B,C
    LD A,C
    OR A
    JR Z,AddExponent
    ADD A,E
    DEC A
    LD E,A
    CALL RemoveZeros                    ; zeros at the end go
    LD B,1
    LD A,C
    CP 7
    JR C,HasFew
    BIT Format::EXPONENT_BIT,D          ; PRINT rounds more than six digits to six
    JR NZ,IsLong
    HasFew:
    CP B
    CALL NZ,InsertPoint
    AddExponent:
    JP Formatting::AddExponent
    Free:
    LD A,E
    OR A
    JP M,IsFraction
    JR NZ,Scientific
    IsInteger:
    LD B,C
    RET
    IsFraction:
    LD B,E
    CALL RemoveZeros
    LD A,B
    OR A
    JR Z,IsInteger
    SUB E
    LD E,B
    LD B,A
    ADD A,C
    ADD A,E
    JP M,Scientific                     ; too small
    CALL AddLeadingZeros
    JP InsertPoint
    IsLong:
    LD A,6
    LD [Places],A
    JR WithExponent::Round
.endproc

;; Makes a number with an exponent for USING.
;; Keeps: IX, IY
.proc WithExponent
.if MODEL = 464
    LD B,$80
    CALL GetRoom
    JR NC,HasRoom
    CALL SetTooLong
.else
    CALL GetRoom
    JR NC,HasRoom
    SET Format::TOO_LONG_BIT,D
.endif
    XOR A
    HasRoom:
    LD B,A
    CALL Z,GetPlaces
    JR NZ,HasPlaces
.if MODEL != 464
    SET Format::TOO_LONG_BIT,D
.endif
    INC B
    LD A,[Places]
    OR A
    JR Z,HasPlaces
    DEC B
    INC A
    LD [Places],A
    HasPlaces:
.if MODEL != 464
    BIT Format::COMMAS_BIT,D
    JR Z,SetExponent                    ; without commas
    LD A,B
    INC B
    NextGroup:
    DEC B
    SUB 4
    JR NC,NextGroup
    SetExponent:
.endif
    LD A,C
    OR A
    JR Z,RoundToA
    ADD A,E
    SUB B
    LD E,A
    Round:
    LD A,B
    RoundToA:
    PUSH AF
    LD B,A
    CALL Fixed::RoundPlaces
    POP AF
    CP B                                ; is it 10 now?
    JR Z,AddExponent
    INC E
    INC HL
    DEC B
    PUSH HL
    LD A,[HL]
    CP '.'
    JR NZ,SetOne
    INC HL
    SetOne:
    LD [HL],'1'
    POP HL
    ; Falls into AddExponent.
.endproc

.if MODEL = 464

;; Adds the exponent to the text.
;; In: E = the exponent
;; Keeps: B, D, HL, IX, IY
.proc AddExponent
    LD A,'E'
    CALL Append
    LD A,E
    ADD A,A
    LD A,'+'
    JR NC,HasSign
    XOR A
    SUB E
    LD E,A
    LD A,'-'
    HasSign:
    CALL Append
    LD A,E
    LD C,'0'-1
    NextTen:
    INC C
    SUB 10
    JR NC,NextTen
    LD E,A
    LD A,C
    CALL Append
    LD A,E
    ADD A,'9'+1
    JP Append
.endproc

.else

;; Adds the exponent to the text.
;; In: E = the exponent
;; Keeps: BC, DE, IX, IY
.proc AddExponent
    LD A,4                              ; room for it
    CALL AddZeros
    PUSH HL
    LD HL,'+'<<8|'E'
    LD A,E
    OR A
    JP P,IsPositive
    XOR A
    SUB E
    LD H,'-'
    IsPositive:
    LD [ExponentText],HL
    LD L,'0'-1
    NextTen:
    INC L
    SUB 10
    JR NC,NextTen
    ADD A,'9'+1
    LD H,A
    LD [ExponentText+2],HL
    POP HL
    RET
.endproc

.endif

;; Rounds a number to its places after the point.
;; Keeps: DE, IX, IY
.proc Fixed
    CALL AddLeadingZeros
    RoundPlaces:
    CALL GetPlaces
    ADD A,B
    CP C
    JR NC,HasFewer
    CALL RoundAt
    JR PlacePointIfAny
    HasFewer:
.if MODEL != 464
    CP 21
    JR C,AddMissing
    LD A,20
    AddMissing:
.endif
    SUB C
    CALL NZ,AddZeros
    ; Falls into PlacePointIfAny.
.endproc

;; Puts the point in, if there are places after it.
;; Keeps: B, DE, IX, IY
.proc PlacePointIfAny
    LD A,[Places]
    OR A
    RET Z
    ; Falls into InsertPoint.
.endproc

;; In: HL = the digits; B = how many are before the point
;; Out: HL = the text
;; Keeps: B, DE, IX, IY
.proc InsertPoint
    LD C,'.'
    LD A,B
    ; Falls into Insert.
.endproc

;; Puts a character into the text. What is before it moves down.
;; In: HL = the text; A = how many characters are before it; C = the character
;; Out: HL = the text
;; Keeps: BC, DE, IX, IY
.proc Insert
    PUSH BC
    LD B,A
    INC B
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    Next:
    DEC HL
    LD A,C
    LD C,[HL]
    LD [HL],A
.if MODEL = 464
    DEC B
    JR NZ,Next
.else
    DJNZ Next
.endif
    POP BC
    RET
.endproc

;; Adds the zeros after the point of a number below 1.
;; In: HL = the digits; C = how many; E = the exponent
;; Out: B = the digits before the point; HL and C with the zeros
;; Keeps: DE, IX, IY
.proc AddLeadingZeros
    LD A,E
    ADD A,C
    LD B,A
    RET P
    CPL
    INC A
    LD B,20                             ; not more than these
    CP B
    JR NC,Next
    LD B,A
    Next:
    DEC HL
    LD [HL],'0'
    INC C
.if MODEL = 464
    DEC B
    JR NZ,Next
.else
    DJNZ Next
.endif
    RET
.endproc

;; Rounds the digits.
;; In: HL = the digits; A = how many stay
;; Out: HL = the digits; C = how many, but on the 464 changed if they are rounded up; B is one more if there is a new
;;   first digit
;; Keeps: DE, IX, IY
.proc RoundAt
.if MODEL = 464
    PUSH HL
.endif
    LD C,A
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
.if MODEL = 464
    LD A,[HL]
    LD [HL],0
    LD [End],HL
    CP '5'
    CALL NC,AddOne
    POP HL
    RET C
.else
    PUSH HL
    PUSH BC
    LD A,[HL]
    CP '5'
    CALL NC,AddOne
    POP BC
    JR C,IsRounded
.endif
    DEC HL
    LD [HL],'1'
    INC B
.if MODEL = 464
    RET
.else
    INC C
    IsRounded:
    POP HL
    DEC HL                              ; the digits move to the buffer's end
    JR MoveToEnd
.endif
.endproc

;; Adds 1 to a decimal number.
;; In: HL = the address after it; C = its digits
;; Out: carry = set if it fits; otherwise it is clear, with zero = set after all nines
;; Keeps: B, DE, IX, IY
.proc AddOne
    LD A,C
    OR A
    RET Z
    DEC HL
    DEC C
    LD A,[HL]
    INC [HL]
    CP '9'
    RET C
    LD [HL],'0'
    JR AddOne
.endproc

;; Adds zeros at the end; the text moves down.
;; In: HL = the text; C = its digits; A = how many zeros
;; Out: HL = the text
;; Keeps: BC, DE, IX, IY
.proc AddZeros
    PUSH DE
    PUSH BC
    EX DE,HL
    LD B,A
    LD A,E
    SUB B
    LD L,A
    SBC A,A
    ADD A,D
    LD H,A
    PUSH HL
.if MODEL = 464
    INC C
    JR Test
.endif
    Next:
    LD A,[DE]
    INC DE
    LD [HL],A
    INC HL
.if MODEL = 464
    Test:
    DEC C
    JR NZ,Next
.else
    OR A
    JR NZ,Next
    DEC HL
.endif
    NextZero:
    LD [HL],'0'
    INC HL
.if MODEL = 464
    DEC B
    JR NZ,NextZero
.else
    DJNZ NextZero
.endif
    POP HL
    POP BC
    POP DE
    RET
.endproc

;; Takes zeros off the end of the digits.
;; In: B = the exponent, or a count; C = the digits
;; Out: B = one higher for each zero, C = one lower; HL = the digits on the later models
;; Keeps: DE, IX, IY
.proc RemoveZeros
.if MODEL = 464
    PUSH HL
    LD HL,[End]
.else
    LD HL,TextEnd
.endif
    Next:
    DEC HL
    LD A,[HL]
.if MODEL = 464
    INC HL
    CP '0'
    JR NZ,SetEnd
    DEC HL
.else
    CP '0'
    JR NZ,MoveToEnd
.endif
    DEC C
    INC B
    JR NZ,Next
.if MODEL = 464
    SetEnd:
    LD [HL],0
    LD [End],HL
    POP HL
    RET
.else
    DEC HL
    ; Falls into MoveToEnd.
.endif
.endproc

.if MODEL != 464

;; Moves the digits to the end of the buffer.
;; In: HL = the last digit; C = how many
;; Out: HL = the digits
;; Keeps: BC, DE, IX, IY
.proc MoveToEnd
    PUSH DE
    PUSH BC
    LD DE,TextEnd-1
    LD B,0
    CALL Helpers::CopyDown
    EX DE,HL
    INC HL
    POP BC
    POP DE
    RET
.endproc

.endif

.if MODEL = 464

;; Finds how many digits can be before the point.
;; In: B = the sign; D = <Format>
;; Out: A = how many; carry set if it is negative, and zero set for 0
;; Keeps: C, DE, HL, IX, IY
.proc GetRoom
    CALL GetSign
    SBC A,A
    INC A
    LD B,A
    LD A,D
    AND Format::CURRENCY
    JR Z,HasCurrency
    INC B
    HasCurrency:
    LD A,[Width]
    SUB B
    RET
.endproc

.else

;; Finds how many digits can be before the point.
;; In: E = the sign; D = <Format>
;; Out: A = how many; carry set if it is negative, and zero set for 0
;; Keeps: BC, DE, HL, IX, IY
.proc GetRoom
    PUSH BC
    LD A,D
    AND Format::CURRENCY
    RRA
    RRA
    LD B,A
    BIT Format::SIGN_AFTER_BIT,D
    JR NZ,HasSign
    LD A,D
    ADD A,A
    OR E
    JP P,HasSign
    INC B
    HasSign:
    LD A,[Width]
    SUB B
    POP BC
    RET
.endproc

.endif

;; Finds how many digits have to be after the point.
;; Out: A = how many; zero set for none
;; Keeps: BC, DE, HL, IX, IY
.proc GetPlaces
    LD A,[Places]
    OR A
    RET Z
    DEC A
    RET
.endproc

;; Puts the commas into the digits before the point.
;; In: HL = the text; B = the digits before the point; D = <Format>
;; Out: HL = the text; B with the commas
;; Keeps: DE, IX, IY
.proc AddCommas
.if MODEL = 464
    LD A,D
    AND Format::COMMAS
.else
    BIT Format::COMMAS_BIT,D
.endif
    RET Z
    LD A,B
    Next:
    SUB 3
    RET C
    RET Z
    PUSH AF
    LD C,','
    CALL Insert
    INC B
    POP AF
    JR Next
.endproc

.if MODEL = 464

;; Puts a zero before the point if there is room for it.
;; Keeps: BC, D, IX, IY
.proc AddZero
    LD A,D
    ADD A,A
    JR NC,HasRoom
    PUSH BC
    CALL GetRoom
    POP BC
    RET C
    RET Z
    HasRoom:
    LD A,'0'
    JR Prepend
.endproc

.else

;; Puts a zero before the point if there is room for it. A number that has only zeros loses its sign.
;; In: HL = the text; E = the sign; D = <Format>
;; Keeps: C, D, IX, IY
.proc AddZero
    PUSH HL
    Next:
    LD A,[HL]
    INC HL
    DEC A
    CP '0'                              ; a zero, and the point
    JR C,Next
    INC A
    JR NZ,IsKnown
    LD E,A
    IsKnown:
    POP HL
    LD A,D
    XOR Format::FIXED
    CALL P,GetRoom
    RET C
    RET Z
    LD A,'0'
    JR Prepend
.endproc

.endif

;; Puts the sign of a currency before the number.
;; Keeps: C, D, IX, IY
.proc AddCurrency
.if MODEL = 464
    LD A,D
    AND Format::CURRENCY
    RET Z
    LD A,'$'
.else
    BIT Format::CURRENCY_BIT,D
    RET Z
    LD A,[Currency]
.endif
    ; Falls into Prepend.
.endproc

;; Puts a character before the text.
;; In: HL = the text; A = the character
;; Out: HL = the text
;; Keeps: A, C, D, IX, IY
.proc Prepend
.if MODEL = 464
    INC E
.else
    INC B
.endif
    DEC HL
    LD [HL],A
    RET
.endproc

.if MODEL = 464

;; Puts the sign before the number, or after it.
;; Keeps: C, D, IX, IY
.proc AddSign
    CALL GetSign
    RET Z
    JR NC,Prepend
    ; Falls into Append.
.endproc

.else

;; Puts the sign before the number, or after it.
;; Keeps: C, DE, IX, IY
.proc AddSign
    LD A,E
    ADD A,A
    LD A,'-'
    JR C,HasSign
    LD A,D
    AND Format::FIXED|Format::SIGN|Format::SIGN_AFTER
    XOR Format::FIXED
    RET Z
    AND Format::SIGN
    LD A,'+'
    JR NZ,HasSign
    LD A,' '
    HasSign:
    BIT Format::SIGN_AFTER_BIT,D
    JR Z,Prepend
    LD [TextEnd],A
    XOR A
    LD [TextEnd+1],A
    RET
.endproc

.endif

.if MODEL = 464

;; Puts a character after the text.
;; In: A = the character
;; Keeps: A, BC, DE, HL, IX, IY
.proc Append
    PUSH HL
    LD HL,[End]
    LD [HL],A
    INC HL
    LD [HL],0
    LD [End],HL
    POP HL
    RET
.endproc

.endif

;; Fills the field before the number up.
;; In: HL = the text; B = its length before the point, on the 464 E
;; Out: HL = the text; <Format::TOO_LONG> in D if the number doesn't fit
;; Keeps: C, E, IX, IY
.proc Pad
    LD A,D
    OR A
    RET P
    LD A,[Width]
.if MODEL = 464
    SUB E
.else
    SUB B
.endif
    RET Z
    JR C,SetTooLong
    LD B,A
.if MODEL = 464
    LD A,D
    AND Format::ASTERISKS
.else
    BIT Format::ASTERISKS_BIT,D
.endif
    LD A,'*'
    JR NZ,Next
    LD A,' '
    Next:
    DEC HL
    LD [HL],A
.if MODEL = 464
    DEC B
    JR NZ,Next
.else
    DJNZ Next
.endif
    RET
.endproc

.proc SetTooLong
.if MODEL = 464
    LD A,D
    OR Format::TOO_LONG
    LD D,A
.else
    SET Format::TOO_LONG_BIT,D
.endif
    RET
.endproc

.if MODEL = 464

;; Finds the sign that goes to the text.
;; In: B = the sign; D = <Format>
;; Out: A = the character; carry set if it goes after the number or there is none, and zero set if there is none
;; Keeps: C, DE, HL, IX, IY
.proc GetSign
    LD A,B
    LD B,'-'
    ADD A,A
    JR C,HasSign
    LD A,D
    AND Format::FIXED|Format::SIGN|Format::SIGN_AFTER
    XOR Format::FIXED
    SCF
    RET Z
    LD B,'+'
    AND Format::SIGN
    JR NZ,HasSign
    LD B,' '
    HasSign:
    LD A,D
    OR <~Format::SIGN_AFTER
    ADD A,Format::SIGN_AFTER            ; carry set with <Format::SIGN_AFTER>
    LD A,B
    RET
.endproc

;; Makes decimal digits of a whole number.
;; In: DE = its highest byte; C = its bytes; HL = the end of the text
;; Out: HL = the digits; C = how many
;; Keeps: IX, IY
.proc ToDigits
    PUSH HL
    EX DE,HL
    CALL ToPacked
    POP HL
    LD A,B
    ADD A,A
    LD C,A
    RET Z
    NextTwo:
    LD A,[DE]
    AND $0F
    ADD A,'0'
    DEC HL
    LD [HL],A
    LD A,[DE]
    AND $F0
    RRA
    RRA
    RRA
    RRA
    ADD A,'0'
    DEC HL
    LD [HL],A
    INC DE
    DEC B
    JR NZ,NextTwo
    CP '0'                              ; no zero at the start
    RET NZ
    DEC C
    INC HL
    RET
.endproc

.else

;; Makes decimal digits of a whole number.
;; In: HL = its highest byte; C = its bytes
;; Out: HL = the digits, with a 0 after them; C = how many
;; Keeps: IX, IY
.proc ToDigits
    LD DE,Reading::Digits
    XOR A
    LD B,A
    NextZero:
    OR [HL]
    DEC HL
    JR NZ,HasBit
    DEC C
    JR NZ,NextZero
    JR ToText
    HasBit:
    SCF                                 ; the bit that marks the end of the byte
    NextBit:
    ADC A,A                             ; the first 1
    JR NC,NextBit
    EX DE,HL
    PUSH DE
    LD D,A
    JR AddByte
    NextByte:
    LD A,[DE]
    DEC DE
    PUSH DE
    SCF
    ADC A,A
    HasByte:
    LD D,A
    LD E,B
    Double:
    LD A,[HL]                           ; two digits, times 2 and the next bit
    ADC A,A
    DAA
    LD [HL],A
    INC HL
    DEC E
    JR NZ,Double
    JR NC,IsDoubled
    AddByte:
    INC B
    LD [HL],1
    IsDoubled:
    LD HL,Reading::Digits
    LD A,D
    ADD A,A
    JR NZ,HasByte
    POP DE
    DEC C
    JR NZ,NextByte
    ToText:
    EX DE,HL                            ; DE = the digits, two in a byte
    LD HL,TextEnd
    LD [HL],0
    LD A,B
    ADD A,A
    LD C,A
    RET Z
    LD A,'0'
    EX DE,HL
    NextTwo:
    RRD
    DEC DE
    LD [DE],A
    RRD
    DEC DE
    LD [DE],A
    INC HL
    DJNZ NextTwo
    EX DE,HL
    CP '0'                              ; no zero at the start
    RET NZ
    DEC C
    INC HL
    RET
.endproc

.endif

.if MODEL = 464

;; Makes decimal digits of a whole number, two in a byte.
;; In: HL = its highest byte; C = its bytes
;; Out: DE = the digits, the lowest first; B = how many bytes
;; Keeps: IX, IY
.proc ToPacked
    LD DE,Reading::Digits
    XOR A
    LD B,A
    NextZero:
    OR [HL]
    DEC HL
    JR NZ,HasBit
    DEC C
    JR NZ,NextZero
    RET
    HasBit:
    SCF                                 ; the bit that marks the end of the byte
    NextBit:
    ADC A,A                             ; the first 1
    JR NC,NextBit
    EX DE,HL
    PUSH DE
    LD D,A
    JR AddByte
    NextByte:
    LD A,[DE]
    DEC DE
    PUSH DE
    SCF
    ADC A,A
    HasByte:
    LD D,A
    LD E,B
    Double:
    LD A,[HL]                           ; two digits, times 2 and the next bit
    ADC A,A
    DAA
    LD [HL],A
    INC HL
    DEC E
    JR NZ,Double
    JR NC,IsDoubled
    AddByte:
    INC B
    LD [HL],1
    IsDoubled:
    LD HL,Reading::Digits
    LD A,D
    ADD A,A
    JR NZ,HasByte
    POP DE
    DEC C
    JR NZ,NextByte
    EX DE,HL                            ; DE = the digits, two in a byte
    RET
.endproc

;; Makes binary digits of an integer.
;; Keeps: IY
.proc ToBinary
    LD DE,1<<8|1
    JR ToHexadecimal::ToBase
.endproc

;; Makes hexadecimal digits of an integer.
;; In: HL = the integer's place; C = its type; B = the least number of digits, or 0
;; Out: DE = the digits, with a 0 after them
;; Keeps: IY
.proc ToHexadecimal
    LD DE,4<<8|$0F
    ToBase:
    PUSH DE
    LD A,C
    CALL Values::Load
    EX [SP],HL
    PUSH HL
    PUSH BC
    CALL Values::GetAddress
    LD DE,Reading::Binary+4
    XOR A
    LD [DE],A
    POP AF
    POP BC
    Next:
    SUB 1
    ADC A,0
    PUSH AF
    LD A,L
    AND C
    OR $F0                              ; 0 to 15 become `0` to `9` and `A` to `F`
    DAA
    ADD A,$A0
    ADC A,$40
    DEC DE
    LD [DE],A
    LD A,L
    OR C
    XOR C
    LD L,A
    OR H
    JR Z,HasNoMore
    PUSH BC
    Shift:
    LD A,H
    RRA
    LD H,A
    LD A,L
    RRA
    LD L,A
    DEC B
    JR NZ,Shift
    POP BC
    POP AF
    JR Next
    HasNoMore:
    POP AF
    JR NZ,Next
    POP HL
    RET
.endproc

.endif

.if MODEL != 464

;; Makes binary or hexadecimal digits of an integer.
;; In: HL = the integer; B = the bits of a digit; C = a digit's mask; A = the least number of digits, or 0
;; Out: HL = the digits, with a 0 after them
;; Keeps: BC, DE, IX, IY
.proc ToBase
    PUSH DE
    EX DE,HL
    LD HL,Reading::Binary+4
    LD [HL],0
    DEC A
    Next:
    PUSH AF
    LD A,E
    AND C
    OR $F0                              ; 0 to 15 become `0` to `9` and `A` to `F`
    DAA
    ADD A,$A0
    ADC A,$40
    DEC HL
    LD [HL],A
    LD A,B
    Shift:
    SRL D
    RR E
    DJNZ Shift
    LD B,A
    POP AF
    DEC A
    JP P,Next
    LD A,D
    OR E
    LD A,0                              ; no more digits are needed
    JR NZ,Next
    POP DE
    RET
.endproc

.endif

.endscope
