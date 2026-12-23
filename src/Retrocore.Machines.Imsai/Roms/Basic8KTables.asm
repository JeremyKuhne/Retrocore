; retrocore: style=strict
;; 8K BASIC's tables: its functions, constants, texts and words, for Basic8K.asm.

;; A function: its name, its routine, and its kind with its arguments.
;; Parameters:
;;   name = the name
;;   routine = the routine
;;   kind = <NUMBER_FUNCTION> or <TEXT_FUNCTION>
;;   arguments = how many arguments it has
.macro Function name, routine, kind, arguments
    .asciiz name
    .word routine
    .byte kind | (arguments * ONE_ARGUMENT)
.endmacro

;; A statement's word and its routine. A 0 between them ends the word.
;; Parameters:
;;   word = the word
;;   routine = the routine
.macro Verb word, routine
    .asciiz word
    .word routine
.endmacro

;; The functions. A 0 ends them.
;; Also: FUNCT (IMSB8K)
FunctionTable:
    Function "ABS", Functions::Absolute, NUMBER_FUNCTION, 1
    Function "SQR", Functions::SquareRoot, NUMBER_FUNCTION, 1
    Function "INT", Functions::Integer, NUMBER_FUNCTION, 1
    Function "SGN", Functions::Sign, NUMBER_FUNCTION, 1

;; RND, which also comes without an argument.
;; Also: RNDLI (IMSB8K)
RandomWord:
    Function "RND", Functions::Random, NUMBER_FUNCTION, 1
    Function "SIN", Functions::Sine, NUMBER_FUNCTION, 1
    Function "COS", Functions::Cosine, NUMBER_FUNCTION, 1
    Function "TAN", Functions::Tangent, NUMBER_FUNCTION, 1
    Function "ATN", Functions::Arctangent, NUMBER_FUNCTION, 1
    Function "INP", Functions::Input, NUMBER_FUNCTION, 1
    Function "LN", Functions::NaturalLogarithm, NUMBER_FUNCTION, 1
    Function "LOG", Functions::Logarithm, NUMBER_FUNCTION, 1
    Function "EXP", Functions::Exponential, NUMBER_FUNCTION, 1
    Function "POS", Functions::Position, NUMBER_FUNCTION, 1
    Function "LEN", Texts::Length, NUMBER_FUNCTION, 1
    Function "CHR$", Texts::Character, TEXT_FUNCTION, 1
    Function "ASCII", Texts::Code, NUMBER_FUNCTION, 1
    Function "NUM$", Texts::FromNumber, TEXT_FUNCTION, 1
    Function "VAL", Texts::ToNumber, NUMBER_FUNCTION, 1
    Function "SPACE$", Texts::Spaces, TEXT_FUNCTION, 1
    Function "STRING$", Texts::Repeat, TEXT_FUNCTION, 2
    Function "LEFT$", Texts::Left, TEXT_FUNCTION, 2
    Function "RIGHT$", Texts::Right, TEXT_FUNCTION, 2
    Function "MID$", Texts::Middle, TEXT_FUNCTION, 3
    Function "INSTR", Texts::Find, NUMBER_FUNCTION, 3
    Function "PEEK", MemoryAccess::Peek, NUMBER_FUNCTION, 1
.if LARGE
    ; Room for one more function.
    .byte 0, 0, 0, 0, 0, 0, 0, 0
.endif
    .byte 0

;; Stops the paper tape.
;; Also: PCHOF (IMSB8K)
TapeOffText:
    .byte READER_OFF, PUNCH_OFF, 0

;; What <Functions::Random> keeps its three words below.
;; Also: RNDP (IMSB8K)
RandomModuli:
    .dbyt 16381, 16363, 16349

;; What <RandomNumbers> start from.
;; Also: NRNDX (IMSB8K)
FirstRandomNumbers:
    .dbyt $1BEC, $33D3, $1A85, $2B1E

;; Shown for a command that isn't a statement.
;; Also: WHATL (IMSB8K)
WhatText:
    .asciiz "WHAT"

;; The version.
;; Also: VERS (IMSB8K)
VersionText:
.if LARGE
    .asciiz "9K VERS 1.4"

;; Takes a character off the screen.
;; Also: RBOUT (IMSB8K)
EraseText:
    .byte BACKSPACE, " ", BACKSPACE, END_OPEN
.else
    .asciiz "8K VERS 1.4"
.endif

;; LINE, after INPUT.
;; Also: LLINE (IMSB8K)
LineWord:
    .asciiz "LINE"

;; TAB, in PRINT.
;; Also: TABLI (IMSB8K)
TabWord:
    .asciiz "TAB"

;; `STEP`.
;; Also: STEPL (IMSB8K)
StepWord:
    .asciiz "STEP"

;; THEN.
;; Also: THENL (IMSB8K)
ThenWord:
    .asciiz "THEN"

;; PI.
;; Also: PILIT (IMSB8K)
PiWord:
    .asciiz "PI"

;; The numbers that the functions use. <Functions::AddSeries> goes back through the coefficients of a series from its
;; last, and stops at a number whose first byte is 1. So each series is right after such a number.
;;
;; The decimals here are the ones that are meant. The bytes of some are up to 15 units in the 24th bit off.
.scope Constants

;; 2.
;; Also: TWO (IMSB8K)
Two:
    .byte $02, $80, $00, $00

;; 10.
;; Also: TEN (IMSB8K)
Ten:
    .byte $04, $A0, $00, $00

;; The circle's ratio, 3.141593.
;; Also: PI (IMSB8K)
Pi:
    .byte $02, $C9, $0F, $D7

;; A quarter of <Pi>, 0.7853982.
;; Also: QTRPI (IMSB8K)
QuarterPi:
    .byte $00, $C9, $0F, $D7

;; The number just above -1, -0.9999999.
;; Also: NEGON (IMSB8K)
AlmostMinusOne:
    .byte $80, $FF, $FF, $FF

;; The natural logarithm of 2, 0.6931472.
;; Also: LN2C (IMSB8K)
LogarithmOfTwo:
    .byte $00, $B1, $72, $16

;; The factor of SQR's first guess, 0.59016206.
;; Also: SQC1 (IMSB8K)
RootFactor:
    .byte $00, $97, $14, $EB

;; The term of SQR's first guess, 0.41730759.
;; Also: SQC2 (IMSB8K)
RootTerm:
    .byte $7F, $D5, $A9, $56

;; The square root of 2, 1.41421356, and then ATN's coefficients.
;; Also: SQC3 (IMSB8K)
RootOfTwo:
    .byte $01, $B5, $04, $F3
    .byte $FF, $AA, $95, $BC ; -0.3331738
    .byte $7E, $CA, $D5, $20 ; 0.1980787
    .byte $FE, $87, $82, $D6 ; -0.1323351
    .byte $7D, $A3, $13, $1C ; 0.07962632
    .byte $FC, $89, $A6, $B8 ; -0.03360627

;; ATN's last coefficient, 0.006812411.
;; Also: ATNCO (IMSB8K)
LastArctangent:
    .byte $79, $DF, $3A, $9E

;; Half of <Pi>, 1.570796, and then SIN's coefficients.
;; Also: HALFP (IMSB8K)
HalfPi:
    .byte $01, $C9, $0F, $D7
    .byte $80, $A5, $5D, $DE ; -0.64596371
    .byte $7D, $A3, $34, $55 ; 0.07968966
    .byte $F9, $99, $38, $60 ; -0.004675910

;; SIN's last coefficient, 0.00015148419.
;; Also: SINCO (IMSB8K)
LastSine:
    .byte $74, $9E, $D7, $B6

;; 1, whose last two bytes are <NoLineNumber>.
;; Also: ONE (IMSB8K)
One:
    .byte $01, $80

;; The line number of a statement typed without one, 0, which is shown as nothing. The coefficients of LN follow it.
;; Also: NULLI (IMSB8K)
NoLineNumber:
    .byte $00, $00
    .byte $00, $FF, $FE, $C1 ; 0.99998103
    .byte $FF, $FF, $BA, $B0 ; -0.4994712
    .byte $7F, $A8, $0E, $2B ; 0.3282331
    .byte $FE, $E7, $4B, $55 ; -0.2258733
    .byte $7E, $89, $DE, $E3 ; 0.1346393
    .byte $FC, $E1, $C5, $78 ; -0.05511996

;; LN's last coefficient, 0.01075737.
;; Also: LNCO (IMSB8K)
LastLogarithm:
    .byte $7A, $B0, $3F, $AE

;; The logarithm of e with base 2, 1.44269504, and then EXP's coefficients.
;; Also: LN2E (IMSB8K)
BinaryLogarithmOfE:
    .byte $01, $B8, $AA, $3B
    .byte $00, $B1, $6F, $E6 ; 0.69311397
    .byte $7E, $F6, $2F, $70 ; 0.24041548
    .byte $7C, $E1, $C2, $AE ; 0.05511732
    .byte $7A, $A0, $BB, $7E ; 0.00981033

;; EXP's last coefficient, 0.00154143.
;; Also: EXPCO (IMSB8K)
LastExponential:
    .byte $77, $CA, $09, $CB

;; The logarithm of e with base 10, 0.4342945.
;; Also: LNC (IMSB8K)
LogarithmOfE:
    .byte $7F, $DE, $5B, $D0

.endscope

;; What a command starts after.
;; Also: READY (IMSB8K)
ReadyText:
    .byte NEW_LINE, "READY", 0

;; Shown by STOP, and for a <STOP_KEY>.
;; Also: STOPM (IMSB8K)
StopText:
    .byte NEW_LINE, "STOP AT LINE ", END_OPEN

;; Shown between an error's letters and the line's number.
;; Also: ERRMS (IMSB8K)
ErrorText:
    .byte " ERROR IN LINE ", END_OPEN

;; The statements and the commands. Of a longer word, three letters are enough. A 0 ends them.
;; Also: JMPTB (IMSB8K)
Words:
    Verb "LIST", Commands::List
    Verb "RUN", Commands::Run
    Verb "XEQ", Commands::RunWithData
    Verb "NEW", Commands::New
    Verb "CON", Commands::Continue
    Verb "TAPE", Commands::ReadTape
    Verb "SAVE", Commands::Save

;; KEY.
;; Also: KEYL (IMSB8K)
KeyWord:
    Verb "KEY", Commands::ReadKeys
    Verb "FRE", Commands::ShowFreeMemory
    Verb "IF", Statements::If
    Verb "READ", Statements::Read
    Verb "RESTORE", Statements::Restore

;; DATA, which does nothing when it is run.
;; Also: DATAL (IMSB8K)
DataWord:
    Verb "DATA", Commands::RunNext
    Verb "FOR", Statements::For

;; NEXT.
;; Also: NEXTL (IMSB8K)
NextWord:
    Verb "NEXT", Statements::Next

;; GOSUB.
;; Also: GOSBL (IMSB8K)
GosubWord:
    Verb "GOSUB", Statements::Gosub
    Verb "RETURN", Statements::Return
    Verb "INPUT", Statements::Input
    Verb "PRINT", Statements::Print

;; GOTO, whose end is <ToWord>.
;; Also: GOTOL (IMSB8K)
GotoWord:
    .byte "GO"

;; TO.
;; Also: TOLIT (IMSB8K)
ToWord:
    Verb "TO", Statements::Goto
    Verb "LET", Statements::Let
    Verb "STOP", Statements::Stop
    Verb "END", Commands::End
    Verb "REM", Commands::RunNext
    Verb "!", Commands::RunNext
    Verb "?", Statements::Print
    Verb "RANDOMIZE", Statements::Randomize
    Verb "ON", Statements::On
    Verb "OUT", Statements::Output
    Verb "DIM", Statements::Dimension
    Verb "CHANGE", Statements::Change

;; DEF, which does nothing when it is run. Its end is <DefinitionWord>.
;; Also: DEFLI (IMSB8K)
DefineWord:
    .byte "DEF"

;; FN, before the name of a function that a DEF gives.
;; Also: FNLIT (IMSB8K)
DefinitionWord:
    Verb "FN", Commands::RunNext
    Verb "POKE", MemoryAccess::Poke
    Verb "CALL", MemoryAccess::Call
.if LARGE
    Verb "EDIT", Editor::Edit
    Verb "CLOAD", Cassette::Load
    Verb "CSAVE", Cassette::Save
.endif
    .byte 0
