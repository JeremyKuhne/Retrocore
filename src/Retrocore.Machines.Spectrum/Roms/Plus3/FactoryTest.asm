; retrocore: style=strict

;; The tests of the machine that the factory made: the memory's, and what starts them all.
;;
;; QAZPLM starts them, held down while the test picture is there, which BREAK at a reset brings. Some need a plug or a
;; disk that was made for them, and they write on the disk.
;;
;; IX has the results, a bit for each test and 1 if it was passed. A new result comes in at bit 0, so the first test's
;; is in bit 15 at the end.

;; Does the factory's tests, from the color test on. The first ones are here, and then the RAM is tested.
.proc TestMachine
    DI
    LD IX,$FFFF                         ; no result yet
    LD A,WHITE
    OUT [UlaPort],A
    LD SP,$7FFF
    CALL TestColors
    DI
    LD A,WHITE
    OUT [UlaPort],A
    CALL ClearForTest
    LD BC,WHITE<<8
    CALL SetInkAndPaper
    LD HL,RamText
    CALL PrintTestText
    CALL WaitAlmostASecond
    LD A,GREEN
    OUT [UlaPort],A

    ; Every byte gets 0, is read and gets $FF from the start on, and then is read and gets 0 from the end on. The
    ; second time

    ; the values are the other way around.
    LD DE,2
    NextValue:
    LD A,0
    LD BC,BankPort
    FillPage:
    OUT [C],A
    EX AF,AF'
    LD HL,PAGED_MEMORY
    Fill:
    LD [HL],D
    INC HL
    LD A,L
    OR H
    JR NZ,Fill
    EX AF,AF'
    INC A
    CP 8
    JR NZ,FillPage
    LD A,0
    CheckPage:
    OUT [C],A
    EX AF,AF'
    LD HL,PAGED_MEMORY
    Check:
    LD A,[HL]
    CP D
    JR NZ,RamTestFailed
    CPL
    LD [HL],A
    INC HL
    LD A,L
    OR H
    JR NZ,Check
    EX AF,AF'
    INC A
    CP 8
    JR NZ,CheckPage
    DEC A
    CheckPageBack:
    EX AF,AF'
    LD HL,0
    CheckBack:
    DEC HL
    LD A,H
    CP >PAGED_MEMORY-1
    JR Z,PageDone
    LD A,D
    CPL
    CP [HL]
    JR NZ,RamTestFailed
    LD [HL],D
    JR CheckBack
    PageDone:
    EX AF,AF'
    CP 0
    JR Z,ValueDone
    DEC A
    OUT [C],A
    JR CheckPageBack
    ValueDone:
    DEC E
    JP Z,TestPages
    LD D,$FF
    JP NextValue
.endproc

;; Shows the address and the page of a fault in the RAM, and stops.
;; In: HL = the address; A' = the page
;; Errors: it never returns
.proc RamTestFailed
    EX AF,AF'
    PUSH AF
    PUSH HL
    CALL SetUpForTests
    XOR A
    LD BC,BankPort
    LD [BankSwitch],A
    OUT [C],A
    LD BC,WHITE<<8
    CALL SetInkAndPaper
    CALL ClearForTest
    LD HL,RamFailText
    CALL PrintTestText
    POP HL
    LD A,H
    CALL PrintHexByte
    LD A,L
    CALL PrintHexByte
    EXX
    LD HL,RamFailPageText
    CALL PrintTestText
    POP AF
    AND BANK_PAGE
    EXX
    CALL PrintHexByte
    DI
    HALT
.endproc

;; Prints a byte as two hexadecimal digits.
;; In: A = the byte
;; Keeps: HL
.proc PrintHexByte
    PUSH HL
    PUSH AF
    PUSH AF                             ; for the second digit
    SRL A
    SRL A
    SRL A
    SRL A
    LD B,2
    NextDigit:
    EXX                                 ; the count and HL stay in the other registers
    LD D,0
    LD E,A
    LD HL,HexDigits
    ADD HL,DE
    LD A,[HL]
    CALL PrintTestCharacterOnScreen
    POP AF
    AND $0F
    EXX
    DJNZ NextDigit
    POP HL
    RET
.endproc

;; The text for a fault in the RAM, before the address.
RamFailText:
    .byte Control::AT,10,0,"RAM fail: address ",TEXT_END

;; Shows the tape's signal as colors over the whole screen, for ever. Each color has the last three readings in its
;; paper. E, U and A start this from the test picture.
.proc ShowTapeInput
    LD A,0
    OUT [UlaPort],A
    LD HL,Screen
    LD DE,Screen+1
    LD BC,SCREEN_SIZE-24*COLUMNS
    LD [HL],0
    LDIR
    NextScreen:
    LD HL,Colors
    NextCharacter:
    LD BC,3<<8
    NextReading:
    IN A,[UlaPort]
    AND TAPE_INPUT
    OR C
    LD C,A
    RR C
    INC IX                              ; only for the time that they take
    DEC IX
    DJNZ NextReading
    LD [HL],C
    INC HL
    LD A,H
    CP >(Colors+24*COLUMNS)
    JR NZ,NextCharacter
    JR NextScreen
.endproc

;; The text between the address and the page.
RamFailPageText:
    .byte ", page ",TEXT_END

;; The hexadecimal digits.
HexDigits:
    .byte "0123456789ABCDEF"

;; The text for RAM without a fault.
RamPassedText:
    .byte Control::AT,10,0,"RAM test passed",TEXT_END

;; Tests that each page comes to $C000, and then that the +2A's and +3's memory without ROM works. For that, it goes on
;; in RAM.
.proc TestPages
    LD A,0
    LD HL,$CAFE
    LD BC,BankPort
    WritePage:
    OUT [C],A
    LD [HL],A
    INC A
    CP 8
    JR NZ,WritePage
    ReadPage:
    DEC A
    OUT [C],A
    CP [HL]
    JP NZ,PageTestFailed                ; the page is wrong
    AND A
    JR NZ,ReadPage

    ; Each page gets its number at $E000.
    DI
    LD BC,BankPort
    LD A,0
    NumberPage:
    OUT [C],A
    LD [PAGED_MEMORY+$2000],A
    INC A
    CP 8
    JR NZ,NumberPage

    ; <TestRomsCode> goes to pages 7 and 3, as those are at $C000 in the four layouts of the RAM.
    DEC A
    CALL CopyTestRoms
    LD A,3
    CALL CopyTestRoms
    JP TestRoms
.endproc

;; Copies <TestRomsCode> to a page.
;; In: A = the page
.proc CopyTestRoms
    LD BC,BankPort
    OUT [C],A
    LD HL,TestRomsCode
    LD DE,TestRoms
    LD BC,NoteResult-TestRomsCode
    LDIR
    RET
.endproc

;; Tests the layouts of the RAM without ROM, and the ROMs by their sums. It runs at <TestRoms>, not here.
;; Out: D' = 0 if a layout is wrong
.proc TestRomsCode
    LD A,RAM_ONLY
    LD DE,TestRoms+LayoutPages-TestRomsCode
    LD HL,$2000
    NextLayout:
    LD BC,PlusPort
    OUT [C],A
    EX AF,AF'
    LD BC,PAGE_SIZE
    NextPage:
    LD A,[DE]
    INC DE
    CP [HL]
    JR NZ,Wrong
    ADD HL,BC
    JR NC,NextPage
    EX AF,AF'
    ADD A,2                             ; the next of the four layouts
    BIT 3,A
    JR Z,NextLayout
    LD D,1
    JR Roms
    Wrong:
    EX AF,AF'
    LD D,0

    ; ROMs 0 and 1 are one chip, IC 7.
    Roms:
    EXX
    LD BC,BankPort
    LD A,3                              ; page 3, where this is
    OUT [C],A
    LD B,>PlusPort
    XOR A
    OUT [C],A
    CALL TestRoms+AddRomCode-TestRomsCode
    JR NZ,FirstChipWrong
    LD BC,BankPort
    LD A,ROM_LOW|3
    OUT [C],A
    CALL TestRoms+AddRomCode-TestRomsCode
    JR NZ,FirstChipWrong
    SCF
    CALL TestRoms+NoteResultCode-TestRomsCode

    ; ROMs 2 and 3 are the other, IC 8. But ROM 2 is added twice here, and ROM 3 never: <ROM_LOW> isn't set.
    SecondChip:
    LD BC,PlusPort
    LD A,ROM_HIGH
    OUT [C],A
    LD BC,BankPort
    LD A,3
    OUT [C],A
    CALL TestRoms+AddRomCode-TestRomsCode
    JR NZ,SecondChipWrong
    LD A,OTHER_SCREEN|3                 ; perhaps $13 was meant
    LD BC,BankPort
    OUT [C],A
    CALL TestRoms+AddRomCode-TestRomsCode
    JR NZ,SecondChipWrong
    SCF
    CALL TestRoms+NoteResultCode-TestRomsCode
    Finish:
    LD A,3
    LD BC,BankPort
    OUT [C],A
    LD A,0
    LD B,>PlusPort
    OUT [C],A
    LD [BankSwitch],A
    LD [PlusSwitch],A
    JP RomsTested
    FirstChipWrong:
    XOR A
    CALL TestRoms+NoteResultCode-TestRomsCode
    JR SecondChip
    SecondChipWrong:
    XOR A
    CALL TestRoms+NoteResultCode-TestRomsCode
    JR Finish
.endproc

;; <NoteResult>, as it is copied.
.proc NoteResultCode
    PUSH DE
    PUSH IX
    POP DE
    RL E
    RL D
    PUSH DE
    POP IX
    POP DE
    RET
.endproc

;; Adds up the bytes of the ROM that is in place. The last byte of each ROM makes the sum 0.
;; Out: zero = set if the sum is 0; A = the sum
.proc AddRomCode
    XOR A
    LD H,A
    LD L,A
    NextByte:
    ADD A,[HL]
    INC HL
    LD D,A
    LD A,H
    CP >PAGE_SIZE
    LD A,D
    JR NZ,NextByte
    AND A
    RET
.endproc

;; The pages from $0000 on in each of the four layouts of the RAM without ROM.
LayoutPages:
    .byte 0, 1, 2, 3
    .byte 4, 5, 6, 7
    .byte 4, 5, 6, 3
    .byte 4, 7, 6, 3

;; Puts a test's result in IX.
;; In: carry = set if the test was passed
;; Out: IX = the results
;; Keeps: A, BC, DE, HL
.proc NoteResult
    PUSH DE
    PUSH IX
    POP DE
    RL E
    RL D
    PUSH DE
    POP IX
    POP DE
    RET
.endproc

;; Goes on after <TestRomsCode>, with this ROM in place again: notes the result of the RAM.
;; In: D' = 0 if a layout of the RAM is wrong
.proc RomsTested
    LD BC,BankPort
    LD A,0
    OUT [C],A
    LD SP,$7FFF
    EXX
    XOR A
    CP D                                ; carry = set if D isn't 0
    CALL NoteResult
    CALL SetUpForTests
    CALL ClearForTest
    LD HL,RamPassedText
    CALL PrintTestText
    CALL WaitAlmostASecond
    JR TestDevices
.endproc

;; Shows that a page isn't where it should be.
.proc PageTestFailed
    CALL SetUpForTests
    EX AF,AF'
    LD HL,0
    JP RamTestFailed
.endproc

;; Does the other tests, and shows the results.
.proc TestDevices
    CALL TestSoundChip
    CALL TestSymbolShiftA
    CALL TestUla
    CALL TestKeyboard
    CALL TestSerialLines
    CALL TestSpeaker
    CALL TestJoysticks
    CALL TestTapeOutput
    CALL TestSecondScreen
    CALL TestPrinter
    CALL TestDisk
    CALL TestTapeInput
    JP ShowResults
.endproc
