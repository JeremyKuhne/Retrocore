; retrocore: style=strict

;; MSX-DOS's file names, and the call of its functions ($5604-$576E).

;; Copies a file's name from a control block, in capitals.
;;
;; <PutFileNameJump> leads here.
;; In: HL = the name in the control block, DE = where it goes
;; Out: carry = set for a wrong name, or else HL = the byte after the name, which also goes to <SearchExtent>
.proc PutFileName
    LD A,[HL]
    CP ' '
    SCF
    RET Z
    LD BC,$0802                         ; 8 characters, in the first of 2 parts

    ; A name that starts with $E5 has 5 there on the disk, since $E5 marks a deleted one.
    CP ENTRY_DELETED
    JR NZ,NextCharacter
    LD A,ENTRY_STARTS_E5
    LD [DE],A
    INC HL
    INC DE
    DEC B
    LD A,ENTRY_DELETED
    CALL IsWideCharacter
    JR NC,NextCharacter
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    DEC B
    NextCharacter:
    LD A,[HL]
    CALL IsWideCharacter

    ; A character of two bytes goes as it is, if it fits.
    JR NC,PlainCharacter
    LD [DE],A
    INC HL
    INC DE
    DEC B
    SCF
    RET Z
    LD A,[HL]
    JR PutCharacter

    ; Accents have capitals of their own, where the date's form isn't Japan's.
    PlainCharacter:
    LD A,[DateForm]
    AND A
    LD A,[HL]
    JR Z,CheckLetter
    CP $80
    JR C,CheckLetter
    CP $80 + ACCENT_CAPITALS
    JR NC,CheckLetter
    PUSH HL
    PUSH BC
    LD C,A
    LD B,0
    LD HL,AccentCapitals-$80
    ADD HL,BC
    LD A,[HL]
    POP BC
    POP HL
    CheckLetter:
    CP 'a'
    JR C,CheckCharacter
    CP 'z' + 1
    JR NC,CheckCharacter
    SUB 'a' - 'A'

    ; No control characters and none of <NameDelimiters>.
    CheckCharacter:
    CP ' '
    RET C
    PUSH HL
    PUSH BC
    LD HL,NameDelimiters
    LD BC,NAME_DELIMITERS
    CPIR
    POP BC
    POP HL
    SCF
    RET Z
    PutCharacter:
    LD [DE],A
    INC HL
    INC DE
    DJNZ NextCharacter
    LD B,3                              ; the extension's 3 characters
    DEC C
    JR NZ,NextCharacter
    OR A
    LD A,[HL]
    LD [SearchExtent],A
    RET
.endproc

;; The characters that a file's name can't have.
NameDelimiters:
    .byte ".", $22, "/[]:+=;,"

;; The number of the <NameDelimiters>.
NAME_DELIMITERS = * - NameDelimiters

;; Checks for the first byte of a character of two bytes: see <WideCharacters>.
;; In: A = the byte
;; Out: carry = set if it is one
;; Keeps: A, BC, DE, HL
.proc IsWideCharacter
    PUSH HL
    LD HL,WideCharacters
    CP [HL]
    CCF
    JR NC,Done
    INC HL
    CP [HL]
    JR C,Done
    INC HL
    CP [HL]
    CCF
    JR NC,Done
    INC HL
    CP [HL]
    Done:
    POP HL
    RET
.endproc

;; The capitals of the characters from $80 to $B9.
AccentCapitals:
    .byte $80, $9A, $45, $41, $8E, $41, $8F, $80
    .byte $45, $45, $45, $49, $49, $49, $8E, $8F
    .byte $90, $92, $92, $4F, $99, $4F, $55, $55
    .byte $59, $99, $9A, $9B, $9C, $9D, $9E, $9F
    .byte $41, $49, $4F, $55, $A5, $A5, $A6, $A7
    .byte $A8, $A9, $AA, $AB, $AC, $AD, $AE, $AF
    .byte $B0, $B0, $B2, $B2, $B4, $B4, $B6, $B6
    .byte $B8, $B8

;; The number of the <AccentCapitals>.
ACCENT_CAPITALS = * - AccentCapitals

;; The functions that MSX-DOS doesn't have.
;; Out: A = 0, B = 0
.proc NoFunction
    XOR A
    LD B,A
    RET
.endproc

;; Calls a function of MSX-DOS.
;; In: C = the function, DE and more = what it takes
;; Out: A = its result. HL = the same, with B in H, but for functions that return HL, and those past the last one, which
;;   leave it
.proc CallFunction
    EI
    LD A,1                              ; for programs from CP/M, records are 128 bytes long and HL has the result
    LD [ResultGoesToHl],A
    LD A,C
    CP DOS_DPARM
    JR NC,NoFunction

    ; A search for the next file goes on with the first search's control block, whatever DE is.
    SUB DOS_SFIRST
    JR NZ,CheckNext
    LD [SearchBlock],DE
    CheckNext:
    DEC A
    JR NZ,Dispatch
    LD DE,[SearchBlock]

    ; Go to the function, with a return to <PutResult>.
    Dispatch:
    PUSH HL
    LD HL,PutResult
    EX [SP],HL
    PUSH HL
    LD HL,DosFunctionTable
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD B,[HL]
    INC HL
    LD H,[HL]
    LD L,B
    EX [SP],HL
    RET
.endproc

;; Gives a function's result in HL too, unless it returned something there.
.proc PutResult
    PUSH AF
    LD A,[ResultGoesToHl]
    OR A
    JR Z,Done
    POP AF
    LD L,A
    LD H,B
    RET
    Done:
    POP AF
    RET
.endproc

;; MSX-DOS's functions, from $00 to $30.
DosFunctionTable:
    .word EndProgram
    .word ReadAndShow
    .word ShowFunction
    .word ReadAuxiliary
    .word WriteAuxiliary
    .word PrintFunction
    .word DirectConsole
    .word ReadDirectly
    .word ReadQuietly
    .word PrintTextInRam
    .word ReadConsoleLine
    .word GetConsoleStatus
    .word GetVersion
    .word ResetDisks
    .word SelectCurrentDrive
    .word OpenFile
    .word CloseFile
    .word SearchFirst
    .word SearchNext
    .word DeleteFiles
    .word ReadNextRecord
    .word WriteNextRecord
    .word CreateFile
    .word RenameFiles
    .word GetDrives
    .word GetCurrentDrive
    .word SetTransferAddress
    .word GetDiskSpace
    .word NoFunction
    .word NoFunction
    .word NoFunction
    .word NoFunction
    .word NoFunction
    .word ReadRandomRecord
    .word WriteRandom::WriteRandomRecord
    .word GetFileSize
    .word SetRandomRecord
    .word NoFunction
    .word WriteRecordBlock
    .word ReadRecordBlock
    .word WriteRandomFilled
    .word NoFunction
    .word GetDate
    .word SetDate
    .word GetTime
    .word SetTime
    .word SetVerify
    .word ReadAbsolute
    .word WriteAbsolute
