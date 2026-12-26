; retrocore: style=strict

;; What the 128 and the later machines add to the 48K's ROM, in the bytes that it doesn't use. On the 48K they are $FF.
;;
;; This ROM is paged in for 48 BASIC and for most of what 128 BASIC does too. <IN_128_BASIC> of <Flags> tells the two
;; apart. In 128 BASIC, the routines here go on in the other ROM where a report ends, a statement ends and the next one
;; starts, and the 128's two new words are printed.

.if MODEL = MODEL_48K

;; The bytes from here to the font aren't used.
Unused:
    .res $3D00 - *, $FF

    .else

.if MODEL = MODEL_PLUS3

;; What the interrupt does: reads the keyboard, and in +3 BASIC sees to the disk drives' motor.
;; Keeps: IX
.proc InterruptWork
    PUSH IX
    CALL ReadKeyboard
    BIT IN_128_BASIC,[IY+Flags-ErrorNumber]
    JR Z,Done
    CALL TimeMotor
    Done:
    POP IX
    RET
.endproc

;; Counts <MotorTimer> down at every second interrupt, and stops the drives' motor when it comes to 0.
;;
;; The timer is in page 7, which comes to $C000 for this. <BankSwitch> isn't changed, as interrupts are off.
.proc TimeMotor
    LD BC,BankPort
    LD A,[BankSwitch]
    OR BANK_PAGE
    OUT [C],A
    LD A,[MotorTimer]
    OR A
    JR Z,Done                           ; it doesn't run
    LD A,[FrameCounter]
    BIT 0,A
    JR NZ,Done
    LD A,[MotorTimer]
    DEC A
    LD [MotorTimer],A
    JR NZ,Done
    LD BC,PlusPort
    LD A,[PlusSwitch]
    AND ~MOTOR_ON & $FF
    LD [PlusSwitch],A
    OUT [C],A
    Done:
    LD BC,BankPort
    LD A,[BankSwitch]
    OUT [C],A
    RET
.endproc

    .res $3A00 - *                      ; not used

;; Reads a byte from the RS232 port, for the printer's channel, whose addresses <PrinterChannelInput> and
;; <PrinterChannelOutput> are. ROM 1 does both.
;; Out: carry = set if there is a character in A
.proc PrinterChannelInput
    LD HL,SyntaxRomInput
    JR CallSyntaxRom
.endproc

;; Prints a character on the printer or sends it through the RS232 port, as the printer's channel does.
;; In: A = the character
.proc PrinterChannelOutput
    LD HL,SyntaxRomOutput
    ; Falls into CallSyntaxRom.
.endproc

;; Calls a routine of ROM 1.
;; In: AF = what it takes; HL = its address
;; Out: AF = what it gives
.proc CallSyntaxRom
    EX AF,AF'
    LD BC,PlusPort
    LD A,[PlusSwitch]
    PUSH AF
    AND ~ROM_HIGH & $FF                 ; ROM 1 for ROM 3
    DI
    LD [PlusSwitch],A
    OUT [C],A
    JP SyntaxRomEntry
    ;; Where ROM 1 comes back to, with this ROM in place again.
    Back:
    EX AF,AF'
    POP AF
    LD BC,PlusPort
    DI
    LD [PlusSwitch],A
    OUT [C],A
    EI
    EX AF,AF'
    RET
.endproc

    .else

;; What the interrupt does: in 128 BASIC reads the keypad, and then the keyboard.
;; Keeps: IX
.proc InterruptWork
    PUSH IX
    BIT IN_128_BASIC,[IY+Flags-ErrorNumber]
    JR Z,Keyboard
    CALL ReadKeypad
    Keyboard:
    CALL ReadKeyboard
    POP IX
    RET
.endproc

.include "Keypad.asm"

.endif

;; Ends a report, after its text. In 128 BASIC the editor's ROM does.
;; Out: in 48 BASIC, A = 0 and DE = <ReportComma>
.proc FinishReport
    BIT IN_128_BASIC,[IY+Flags-ErrorNumber]
    JR NZ,InOtherRom
    XOR A
    LD DE,ReportComma
    RET
    InOtherRom:
    LD HL,OtherReportEnd
    ;; Goes on at HL in the other ROM, and doesn't return.
    GoToOtherRom:
    EX [SP],HL
    JP SwapRom
.endproc

;; Ends a statement: looks whether there is a jump. In 128 BASIC the other ROM does.
;; Out: in 48 BASIC, zero = clear if there is no jump
.proc FinishStatement
    BIT IN_128_BASIC,[IY+Flags-ErrorNumber]
    JR NZ,InOtherRom
    BIT NO_JUMP,[IY+NewStatement-ErrorNumber]
    RET
    InOtherRom:
    LD HL,OtherStatementEnd
    JR FinishReport::GoToOtherRom
.endproc

;; Goes on after a statement's operands. In 128 BASIC the other ROM does.
;; Out: in 48 BASIC, A = the character; zero = set if it is the line's end
.proc GoToNextStatement
    BIT IN_128_BASIC,[IY+Flags-ErrorNumber]
    JR NZ,InOtherRom
    RST $18
    CP Control::ENTER
    RET
    InOtherRom:
    LD HL,OtherNextStatement
    JR FinishReport::GoToOtherRom
.endproc

;; INKEY$'s reading of the key that is down. On the 128 and +2 in 128 BASIC, a key of the keypad counts too.
.proc ReadInkey
    CALL ScanKeys
    LD C,0                              ; an empty string
    JR NZ,NoKey
    CALL GetKeyCharacter
    JR NC,NoKey
    DEC D                               ; D = $FF: as in L mode
    LD E,A
    CALL DecodeKey
    JP Inkey::Character
    NoKey:
    BIT IN_128_BASIC,[IY+Flags-ErrorNumber]
    JP Z,Inkey::Push
    DI
    .if MODEL = MODEL_PLUS3
    EI
    JR Empty                            ; this model has no keypad
    .else
    CALL ScanKeypad
    EI
    JR NZ,Empty
    CALL CheckKeypadKey
    JR NZ,Empty
    CALL GetKeypadCharacter
    LD A,E
    JP Inkey::Character
    .endif
    Empty:
    LD C,0
    JP Inkey::Push
.endproc

;; Prints a character from $90 on: a user's graphic, or a word. In 128 BASIC the first two of the words are
;; <Token::SPECTRUM> and <Token::PLAY>, which are graphics in 48 BASIC.
;; In: A = the character
.proc PrintNewToken
    CP Token::SPECTRUM
    JR Z,New
    CP Token::PLAY
    JR Z,New
    Old:
    SUB Token::RND
    JP NC,PrintTokenOrUser::Token
    JP PrintTokenOrUser::User
    New:
    BIT IN_128_BASIC,[IY+Flags-ErrorNumber]
    JR Z,Old
    LD DE,AfterWord
    PUSH DE
    SUB Token::SPECTRUM
    LD DE,SpectrumWord
    JR Z,Print
    LD DE,PlayWord
    Print:
    LD A,4                              ; any but the first three words' numbers, for a space after it
    PUSH AF
    JP PrintToken::Found

    ;; Goes back to where the character came from, or gets the place on the screen again.
    AfterWord:
    SCF
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    RET NZ
    JP GetPlace
.endproc

;; <Token::SPECTRUM>'s word.
SpectrumWord:
    Word "SPECTRUM"

;; <Token::PLAY>'s word.
PlayWord:
    Word "PLAY"

.if MODEL = MODEL_PLUS3

    JP TestText                         ; nothing comes here
    .res $3BFF - *                      ; not used
    .byte $FF,$FF                       ; not used

;; The text of the 128's test picture, for 1987. The routine that showed it isn't in this ROM, so nothing uses it.
TestText:
    .byte Control::BRIGHT,0,"19"
    .byte Control::BRIGHT,1,"87"
    .res $3D00 - *                      ; not used
    .else

    JP KeypadEntry                      ; nothing comes here
    .res $3BFF - *                      ; not used
    .byte $FF,$FF                       ; not used

;; Goes to <ScanKeypad>: the first of a table of jumps, whose others go to <ShowTestPicture>.
KeypadEntry:
    JP ScanKeypad
    JP ShowTestPicture
    JP ShowTestPicture
    JP ShowTestPicture
    JP ShowTestPicture

.include "TestPicture.asm"

.endif

.endif
