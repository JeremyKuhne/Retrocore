; retrocore: style=strict

;; The factory's test of the printer port.

;; Tests the printer port's busy line, with the printer off line and on line. Then it prints until Q, and asks how
;; it went, with ENTER or SPACE.
;; Out: IX = the results, with one for the line and one for the data
.proc TestPrinter
    CALL ClearForTest
    LD HL,PrinterBusyText
    CALL PrintTestText
    LD HL,TurnPrinterText
    CALL PrintTestText
    LD HL,OffLineText
    CALL PrintTestText
    LD HL,AnyKeyText
    CALL PrintTestText
    CALL WaitForAnyKey
    LD BC,PrinterDataPort
    IN A,[C]
    BIT 0,A
    JR Z,Failed
    LD HL,OnLineText
    CALL PrintTestText
    CALL WaitForAnyKey
    LD BC,PrinterDataPort
    IN A,[C]
    BIT 0,A
    JR NZ,Failed
    SCF
    JR NoteBusy
    Failed:
    SCF
    CCF
    NoteBusy:
    CALL NoteResult
    CALL ClearForTest
    LD HL,PlusSwitch
    SET PRINTER_STROBE_BIT,[HL]
    LD HL,PrinterDataText
    CALL PrintTestText
    LD HL,PrinterReadyText
    CALL PrintTestText

    ; The characters from the space to $7F and from $A0 to $FF, again and again. Only Q ends this: <PrintOrQuit> goes
    ; back to this routine's caller.
    LD E,0
    NextRound:
    LD A,' '
    NextCharacter:
    PUSH AF
    CALL PrintTestCharacter
    POP AF
    INC A
    CP $80
    JR Z,SecondHalf
    OR A                                ; 0 after $FF: the next round
    JR Z,NextRound
    JR NextCharacter
    SecondHalf:
    LD A,$A0
    JR NextCharacter
.endproc

;; Prints a character for <TestPrinter>, and ENTER after each 72.
;; In: A = the character; E = how many are on the line
;; Out: E = how many are on the line now
.proc PrintTestCharacter
    CALL PrintOrQuit
    PUSH AF
    INC E
    LD A,E
    CP 72
    JR NZ,Done
    LD E,0
    LD A,Control::ENTER
    CALL PrintOrQuit
    Done:
    POP AF
    RET
.endproc

;; Sends a character to the printer when it isn't busy. Q asks how it went, and ends <TestPrinter>.
;;
;; If Q is down as the ENTER after a line is to go out, the stack has a word more, and it doesn't get back.
;; In: A = the character
;; Keeps: DE, HL, IX
.proc PrintOrQuit
    PUSH AF
    Wait:
    LD A,Q_ROW
    IN A,[UlaPort]
    RRA
    JR NC,Quit
    LD BC,PrinterDataPort
    IN A,[C]
    BIT 0,A
    JR NZ,Wait
    POP AF
    OUT [C],A
    DI
    LD A,[PlusSwitch]

    ; The strobe goes to 0 and back to 1. <PlusSwitch> has it as 1.
    Strobe:
    LD BC,PlusPort
    XOR PRINTER_STROBE
    OUT [C],A
    BIT PRINTER_STROBE_BIT,A
    JR Z,Strobe
    EI
    RET
    Quit:
    POP AF                              ; leaves three routines: at the ENTER there is one AF more, and RET goes wrong
    POP AF
    POP AF
    POP AF
    LD HL,PrintedText
    CALL PrintTestText
    CALL AskIfPassed
    CALL NoteResult
    RET
.endproc

;; Waits until a key is pressed.
;; Out: HL = <Flags>
.proc WaitForAnyKey
    LD HL,Flags
    RES NEW_KEY,[HL]
    Wait:
    BIT NEW_KEY,[HL]
    JR Z,Wait
    RES NEW_KEY,[HL]
    RET
.endproc

;; The text above the printer's data test.
PrinterDataText:
    .byte Control::AT,4,4,"Printer data test",TEXT_END

;; The text before the printing.
PrinterReadyText:
    .byte Control::AT,8,1,"Make sure printer is ready"
    .byte Control::AT,10,1,"Press Q to quit printing",TEXT_END

;; The text after the printing.
PrintedText:
    .byte Control::AT,12,1,"If characters printed OK,",Control::ENTER
    .byte "Press [ENTER], otherwise [SPACE]",TEXT_END

;; The text above the test of the busy line.
PrinterBusyText:
    .byte Control::OVER,0,Control::AT,4,4,"Printer BUSY signal test",TEXT_END

;; The first part of what to do with the printer. <OnLineText> or <OffLineText> follows.
TurnPrinterText:
    .byte Control::AT,8,8,"Turn the printer ",TEXT_END

;; The second part, for a printer that takes data.
OnLineText:
    .byte Control::AT,10,12,"ONLINE ",TEXT_END

;; The second part, for one that doesn't.
OffLineText:
    .byte Control::AT,10,12,"OFFLINE",TEXT_END

;; The last part.
AnyKeyText:
    .byte Control::AT,12,4,"Press any key to continue",TEXT_END

;; What to press after a test that went well. Nothing uses it.
StalePassedText:
    .byte Control::AT,16,5,"Passed - press [ENTER]",TEXT_END

;; What to press after one that didn't. Nothing uses it.
StaleFailedText:
    .byte Control::AT,16,5,"Failed - press [SPACE]",TEXT_END
