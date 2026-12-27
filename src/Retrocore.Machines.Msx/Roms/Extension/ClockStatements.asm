; retrocore: style=strict

;; `GET` and `SET` for the clock chip: the time and date, and what the machine starts with.

;; Runs `GET TIME`: a string variable gets the time or, with `,A`, the alarm's time.
;; In: HL = the text, B = 0 for `GET`
.proc GetTime
    DEC B
    LD BC,TimeFormat
    JR GetDate::HaveFormat
.endproc

;; Runs `GET DATE`: a string variable gets the date or, with `,A`, the alarm's day.
;; In: HL = the text, B = 0 for `GET`
.proc GetDate
    DEC B
    LD BC,DateFormat
    HaveFormat:
    JP P,IllegalFunctionCall            ; `PUT TIME` and `PUT DATE` don't exist
    RST $10
    PUSH BC
    CALL FindVariable                   ; FindVariable
    CALL CheckString
    DEC HL
    RST $10
    JR Z,GetText
    RST $08
    .byte ','
    RST $08
    .byte 'A'

    ; The alarm's format is after the clock's.
    EX [SP],HL
    LD BC,14
    ADD HL,BC
    EX [SP],HL
    GetText:
    POP BC
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,8
    CALL ReserveString

    ; The clock stands still while it is read. The format's first byte says from which block.
    LD HL,[NewDescriptor+1]
    POP DE
    PUSH HL
    LD A,[DE]
    RLCA
    AND 1
    LD B,A
    LD C,CLOCK_ALARM
    CALL StartClock::ChangeMode
    LD C,2
    NextNumber:
    LD B,2
    ;; Two bytes give a digit: its register, or $FF for a 0, and a number to add.
    NextDigit:
    LD A,[DE]
    INC A
    JR Z,AddConstant
    DEC A
    OUT [ClockSelect],A
    IN A,[ClockData]

    ; DE is at the register's number again after this.
    AddConstant:
    INC DE
    EX DE,HL
    ADD A,[HL]
    EX DE,HL
    DEC DE
    DAA
    AND $0F
    OR $30
    LD [HL],A
    INC DE
    INC DE
    INC HL
    DJNZ NextDigit

    ; C is 0 after the last number, which has no separator after it.
    INC C
    DEC C
    JR Z,HaveText
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DEC C
    JR NextNumber
    HaveText:
    .if MODEL < MODEL_FSA1WX
    CALL ArrangeDate
    .else
    CALL StartClock
    .endif
    POP DE

    ; Fill in the variable's descriptor.
    POP HL
    LD [HL],8
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    RET
.endproc

;; The registers and the numbers to add, for each digit of "HH:MM:SS", with the characters between. The alarm's follow;
;; it has no seconds. Bit 7 stands for block 1.
TimeFormat:
    .byte 5,0, 4,0, ':'
    .byte 3,0, 2,0, ':'
    .byte 1,0, 0,0

    .byte $80|5,0, $80|4,0, ':'
    .byte $80|3,0, $80|2,0, ':'
    .byte $80|1,0, $80|0,0

;; As <TimeFormat>, for "YY/MM/DD". The clock counts the years from 1980. The alarm has only a day.
DateFormat:
    .byte 12,8, 11,0, '/'
    .byte 10,0, 9,0, '/'
    .byte 8,0, 7,0

    .byte $FF,0, $FF,0, '/'
    .byte $FF,0, $FF,0, '/'
    .byte $80|8,0, $80|7,0

;; Runs `SET SCREEN`: the clock's memory keeps the screen's settings for the next start.
;; In: HL = the text at the word's token
.proc SetScreen
    RST $10
    PUSH HL
    CALL SelectSettingsBlock
    LD B,3
    LD A,[TextMode]
    LD C,A
    LD A,[VdpRegister8 + 1]             ; bit 3 is the interlace bit
    RRCA
    RRCA
    AND 2
    OR C
    CALL WriteNextClock
    LD A,[LineLength]
    CALL WriteNextClockByte
    LD A,[ForegroundColor]
    CALL WriteNextClock
    LD A,[BackgroundColor]
    CALL WriteNextClock
    LD A,[BorderColor]
    CALL WriteNextClock
    LD C,0
    LD A,[FunctionKeysShown]
    OR A
    JR Z,KeyClick
    SET 0,C
    KeyClick:
    LD A,[KeyClickEnabled]
    OR A
    JR Z,PrinterKind
    SET 1,C
    PrinterKind:
    LD A,[PlainPrinter]
    OR A
    JR Z,CassetteSpeed
    SET 2,C
    CassetteSpeed:
    LD A,[Baud1200]
    LD HL,CassetteZero
    CP [HL]
    JR Z,StoreFlags
    SET 3,C
    StoreFlags:
    LD A,C
    JP Beep::WriteAndReturn
.endproc

;; Runs `SET ADJUST(X,Y)`: moves the picture, and keeps the place for the next start.
;; In: HL = the text
.proc SetAdjust
    RST $08
    .byte '('
    CALL AdjustPicture::EvaluateOffset
    LD A,E
    PUSH AF
    RST $08
    .byte ','
    CALL AdjustPicture::EvaluateOffset
    RST $08
    .byte ')'
    POP AF
    AND $0F
    LD D,A
    CALL AdjustPicture
    CALL SelectSettingsBlock
    LD B,1
    LD A,D
    JP WriteNextClockByte
.endproc

;; Moves the picture.
;; In: D = the low four bits of X, E = Y
;; Out: D = what went to the video chip's register 18
.proc AdjustPicture
    LD A,E
    RLCA
    RLCA
    RLCA
    RLCA
    AND $F0
    OR D
    LD D,A
    LD [VdpRegister8 + 10],A
    DI
    OUT [VdpControl],A
    LD A,$80 | 18
    EI
    OUT [VdpControl],A
    RET
    ;; Evaluates a number from -7 to 8, and turns its sign around.
    ;; Out: DE = the number, HL = the text after it
    EvaluateOffset:
    CALL EvaluateInteger
    PUSH HL
    EX DE,HL
    CALL NegateHl
    EX DE,HL
    LD HL,7
    RST $20
    JR NC,InRange
    LD HL,-9 & $FFFF
    RST $20
    JP NC,IllegalFunctionCall
    InRange:
    POP HL
    RET
.endproc

;; Evaluates a string.
;; In: HL = the text
;; Out: A = its length, DE = its address, HL = the text after it
.proc EvaluateString
    CALL EvaluateExpression
    PUSH HL
    CALL FreeStringOperand
    LD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    RET
.endproc

;; Runs `SET`.
;; In: HL = the text at the word after `SET`, A = its first character
.proc SetStatement
    CP TOKEN_SCREEN
    JP Z,SetScreen
    CP TOKEN_TIME
    JP Z,SetTime
    CP TOKEN_BEEP
    JP Z,SetBeep
    LD DE,SetWords
    CALL FindWord
    JP C,SyntaxError
    DEC HL
    RST $10
    PUSH DE
    RET
.endproc

;; As <CallStatements>. `PASSWORD` has the token of `OR` in it.
SetWords:
    .asciiz "PAGE"
    .word SetPageStatement
    .if MODEL >= MODEL_FSA1WX
    .asciiz "SCROLL"
    .word SetScrollStatement
    .endif
    .asciiz "VIDEO"
    .word SetVideoStatement
    .asciiz "ADJUST"
    .word SetAdjust
    .asciiz "TITLE"
    .word SetTitle
    .byte "PASSW",TOKEN_OR,"D",0
    .word SetPassword
    .asciiz "PROMPT"
    .word SetPrompt
    .asciiz "DATE"
    .word SetDate
    .byte $FF

;; Runs `SET TIME`: sets the clock or, with `,A`, the alarm's time.
;; In: HL = the text at the word's token
.proc SetTime
    RST $10
    LD A,$3A
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Runs `SET DATE`: sets the clock's date or, with `,A`, the alarm's day.
;; In: HL = the text
.proc SetDate
    LD A,$2F
    PUSH AF
    CALL EvaluateString
    POP IX
    CP 8
    JP NZ,SyntaxError
    PUSH HL
    EX DE,HL

    .if MODEL < MODEL_FSA1WX
    ; The first number: the hours, or the month.
    CALL ReadNumber
    LD E,$24
    JR NZ,HaveLimit
    LD D,A
    LD E,$13
    HaveLimit:
    CP E
    JR NC,CheckLimit

    ; The second: the minutes, or the day.
    .else
    ; The first number: the hours, or the year, which may be any.
    CALL ReadNumber
    JR Z,HaveFirst
    CP $24
    JR NC,CheckLimit

    ; The second: the minutes, or the month.
    HaveFirst:
    .endif
    LD B,A
    CALL ReadNumberAfter
    .if MODEL < MODEL_FSA1WX
    LD E,$32
    JR Z,HaveLimit2
    LD E,$60
    HaveLimit2:
    CP E
    JR NC,CheckLimit

    ; The third: the seconds, or the year, which may be any.
    .else
    JR Z,Month
    CP $60
    JR CheckSecond
    Month:
    CP $13
    CheckSecond:
    JR NC,CheckLimit

    ; The third: the seconds, or the day.
    .endif
    LD C,A
    CALL ReadNumberAfter
    .if MODEL < MODEL_FSA1WX
    JR NZ,CheckSeconds
    LD B,A
    LD A,C
    LD C,D
    JR HaveNumbers
    CheckSeconds:
    CP $60
    .else
    JR Z,Day
    CP $60
    JR CheckLimit
    Day:
    CP $32
    .endif
    CheckLimit:
    JP NC,IllegalFunctionCall

    ; D = the seconds or day, C = the minutes or month, B = the hours or year.
    HaveNumbers:
    LD D,A
    POP HL
    PUSH IX
    DEC HL
    RST $10
    .if MODEL >= MODEL_FSA1WX
    POP IX
    .endif
    LD A,0
    JR Z,Write
    .if MODEL >= MODEL_FSA1WX
    PUSH IX
    .endif
    RST $08
    .byte ','
    RST $08
    .byte 'A'
    .if MODEL >= MODEL_FSA1WX
    POP IX
    .endif

    ; Zero stays clear for the alarm.
    OR 1
    Write:
    .if MODEL < MODEL_FSA1WX
    POP IX
    .endif
    PUSH HL
    PUSH AF
    PUSH BC
    PUSH DE
    JR NZ,Alarm

    ; The clock stops, and its fraction of a second starts again.
    LD BC,CLOCK_ALARM
    CALL StartClock::ChangeMode
    LD BC,(CLOCK_1_HZ_OFF|CLOCK_16_HZ_OFF|CLOCK_RESET_FRACTION) << 8
    JR Reset

    ; The alarm is off meanwhile. A new time resets all of its registers.
    Alarm:
    LD BC,1 << 8 | CLOCK_RUNS
    CALL StartClock::ChangeMode
    CALL ReadNumber::CheckKind
    JR Z,WriteNumbers
    LD BC,(CLOCK_1_HZ_OFF|CLOCK_16_HZ_OFF|CLOCK_RESET_ALARM) << 8
    Reset:
    LD A,CLOCK_RESET
    CALL StartClock::ChangeRegister
    WriteNumbers:
    POP DE
    LD B,0
    CALL ReadNumber::CheckKind
    JR NZ,WriteFirst
    LD B,7                              ; the day
    WriteFirst:
    LD A,D
    CALL WriteNextClockByte
    POP DE
    POP AF
    PUSH AF
    JR Z,WriteOthers
    CALL ReadNumber::CheckKind
    JR Z,Restart
    WriteOthers:
    LD A,E
    CALL WriteNextClockByte
    LD A,D
    CALL ReadNumber::CheckKind
    JR NZ,WriteLast

    ; The leap year counter in block 1 is the year's last two bits. Tens are 10, which leave 2.
    PUSH AF
    PUSH BC
    BIT 4,A                             ; in decimal digits, bit 4 is odd tens
    JR Z,HaveYear
    ADD A,2
    HaveYear:
    AND 3
    PUSH AF
    LD A,1
    CALL SelectSettingsBlock::SelectBlock
    POP AF
    LD B,11
    CALL WriteNextClock
    XOR A
    CALL SelectSettingsBlock::SelectBlock
    POP BC
    POP AF
    SUB $80                             ; the years from 1980
    DAA
    WriteLast:
    CALL WriteNextClockByte
    Restart:
    POP AF
    POP HL
    LD B,CLOCK_ALARM
    JR NZ,StartClock::WithBits
.endproc

;; Lets the clock run. The block that is selected stays.
;; Keeps: DE, HL
.proc StartClock
    LD B,CLOCK_RUNS
    WithBits:
    LD C,$0F
    ;; Changes the clock's mode register.
    ;; In: C = the bits that stay, B = the ones to set
    ChangeMode:
    LD A,CLOCK_MODE
    ;; Changes a register of the clock.
    ;; In: A = the register, C = the bits that stay, B = the ones to set
    ChangeRegister:
    OUT [ClockSelect],A
    IN A,[ClockData]
    AND C
    OR B
    OUT [ClockData],A
    RET
.endproc

;; Reads the character between the numbers, and the number after it.
;; In: IX = the character, in the high byte, HL = the text
;; Out: A = the number, and the rest as <ReadNumber>
.proc ReadNumberAfter
    PUSH IX
    POP AF
    CP [HL]
    INC HL
    JP NZ,SyntaxError
.endproc

;; Reads two digits.
;; In: IX = the character between the numbers, in the high byte, HL = the text
;; Out: A = the number in decimal digits, zero = set for a date, HL = the text after the number
.proc ReadNumber
    CALL ReadDigit
    RLCA
    RLCA
    RLCA
    RLCA
    AND $F0
    LD E,A
    CALL ReadDigit
    OR E
    ;; Tells the date from the time.
    ;; In: IX = the character between the numbers, in the high byte
    ;; Out: zero = set for a date
    ;; Keeps: A, BC, DE, HL
    CheckKind:
    PUSH BC
    PUSH IX
    POP BC
    BIT 4,B
    POP BC
    RET
.endproc

;; Reads a digit.
;; In: HL = the text
;; Out: A = the digit, HL = the text after it
;; Errors: it isn't one: illegal function call
.proc ReadDigit
    LD A,[HL]
    INC HL
    SUB $30
    JR C,Illegal
    CP $0A
    RET C
    Illegal:
    JP IllegalFunctionCall
.endproc

;; Runs `SET TITLE`: the start's screen shows a text, in a color combination of its own.
;; In: HL = the text, A = the character there
.proc SetTitle
    CP ','
    JR Z,GetColors
    XOR A
    CALL SetPrompt::StoreText
    DEC HL
    RST $10
    RET Z
    GetColors:
    RST $08
    .byte ','
    RST $28
    RET NZ
    DEC A
    CP 4
    JR NC,ReadDigit::Illegal
    PUSH AF
    CALL SelectSettingsBlock
    LD B,11
    CALL ReadNextClock

    ; The high bits are others' settings.
    AND $0C
    LD C,A
    POP AF
    OR C
    DEC B
    JP WriteNextClock
.endproc

;; Runs `SET BEEP`: the tone and the volume of `BEEP`.
;; In: HL = the text at `BEEP`
.proc SetBeep
    CALL SelectSettingsBlock
    LD B,10
    CALL ReadNextClock
    PUSH AF
    RST $10
    CP ','
    JR Z,GetVolume
    RST $28
    DEC A
    CP 4
    JR NC,CheckRange
    RLCA
    RLCA
    AND $0C
    LD B,A
    POP AF
    AND 3
    OR B
    PUSH AF
    DEC HL
    RST $10
    JR Z,Store
    GetVolume:
    RST $08
    .byte ','
    RST $28
    DEC A
    CP 4
    CheckRange:
    JP NC,IllegalFunctionCall
    LD B,A
    POP AF
    AND $0C
    OR B
    PUSH AF
    Store:
    LD B,10
    POP AF
    JP WriteNextClock
.endproc

;; Runs `SET PASSWORD`: the machine asks for it at the start.
;; In: HL = the text
.proc SetPassword
    LD A,CLOCK_TEXT_PASSWORD
    JR SetPrompt::StoreAndCheckEnd
.endproc

;; Runs `SET PROMPT`: a text that BASIC shows for "Ok".
;; In: HL = the text
.proc SetPrompt
    LD A,CLOCK_TEXT_PROMPT
    StoreAndCheckEnd:
    CALL StoreText
    DEC HL
    RST $10
    JP NZ,SyntaxError
    RET
    ;; Evaluates a string and keeps it in the clock's block 3. All but a password are at most 6 characters.
    ;; In: A = what the text is for, HL = the text
    StoreText:
    PUSH AF
    CALL EvaluateString
    LD C,A
    CALL SelectTextBlock
    LD B,12                             ; register 0 stays to the last
    XOR A
    NextRegister:
    CALL WriteNextClock
    DEC B
    DJNZ NextRegister
    POP AF
    CALL WriteNextClock
    PUSH HL
    EX DE,HL
    DEC A
    JR Z,Password
    LD E,6
    NextCharacter:
    DEC C
    INC C
    JR Z,Finish
    LD A,[HL]
    INC HL
    CALL WriteNextClockByte
    DEC C
    DEC E
    JR NZ,NextCharacter
    Finish:
    POP HL
    RET

    ; The registers 1, 2 and 3 mark a password with 1, 2 and 3. Then come its checksum, and the key cartridge.
    Password:
    LD A,$21
    CALL WriteNextClockByte
    LD A,3
    CALL WriteNextClock
    LD A,C
    PUSH AF
    CALL GetChecksum
    LD B,4
    LD A,E
    CALL WriteNextClockByte
    LD A,D
    CALL WriteNextClockByte
    POP AF
    LD C,A
    XOR A

    ; A key cartridge answers $AA, and then the number of its key.
    OUT [KeyCartridge],A
    IN A,[KeyCartridge]
    CP KEY_CARTRIDGE_HERE
    JR NZ,Finish
    LD A,C
    OR A
    LD A,KEY_ONLY
    JR Z,StoreKey                       ; an empty password: the key alone
    INC A                               ; <KEY_OR_PASSWORD>
    StoreKey:
    CALL WriteNextClock
    PUSH BC
    CALL ReadKeyCartridge
    POP BC
    LD A,E
    CALL WriteNextClockByte
    LD A,D
    POP HL
.endproc

;; Writes a byte to two registers of the clock, its low half first.
;; In: A = the byte, B = the first register
;; Out: B = the register after them, A = the byte with its halves exchanged
;; Keeps: C, DE, HL
.proc WriteNextClockByte
    PUSH AF
    CALL WriteNextClock
    POP AF
    RRCA
    RRCA
    RRCA
    RRCA
.endproc

;; Writes a register of the clock.
;; In: A = the value, in its low four bits, B = the register
;; Out: B = the next register
;; Keeps: AF, C, DE, HL
.proc WriteNextClock
    PUSH AF
    LD A,B
    OUT [ClockSelect],A
    INC B
    POP AF
    OUT [ClockData],A
    RET
.endproc
