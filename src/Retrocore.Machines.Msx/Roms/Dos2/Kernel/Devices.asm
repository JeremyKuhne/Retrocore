; retrocore: style=strict

;; The drivers of the devices CON, LST, PRN, AUX and NUL, and the calls of the BIOS for them.
;;
;; A driver starts with five jumps: read a character into B, write the one in A, tell in E whether one waits, tell in E
;; whether it can take one, and give the size of its screen in DE. C has the handle's mode, with bit 5 set for text. A
;; comes back with 0 or an error: <DOSERR_EOL> at the end of a line and <DOSERR_EOF> at the end of the file. So
;; <ConsoleDriver> is the way to the console through a handle.

;; The jumps of the device CON.
.proc ConsoleDriver
    JP ConsoleRead
    JP ConsoleWrite
    JP ConsoleInputStatus
    JP AlwaysReady
    JP ConsoleSize
.endproc

;; Reads a character from the keyboard. As text, it reads a line, whose characters it then gives one by one.
;; In: C = the handle's mode
;; Out: B = the character, A = 0 or an error
.proc ConsoleRead
    BIT 5,C                             ; as text?
    JR NZ,FromLine
    CALL BiosCharacterIn
    LD B,A
    XOR A
    RET
    FromLine:
    LD HL,[ConsolePlace]
    LD A,[HL]
    OR A
    JR NZ,Next
    LD DE,ConsoleLine
    LD A,$FF                            ; characters at most
    LD [DE],A
    LD A,$FF
    CALL EditLine
    LD A,10
    CALL ShowForDevice
    LD HL,ConsoleLine + 1
    LD E,[HL]
    LD D,0
    INC HL
    EX DE,HL
    ADD HL,DE

    ; After the text come a return, a line feed and a 0.
    LD [HL],13
    INC HL
    LD [HL],10
    INC HL
    LD [HL],0
    EX DE,HL
    LD A,[HL]
    CP $1A                              ; Ctrl+Z at the start ends the file
    JR Z,EndOfFile
    Next:
    INC HL
    LD [ConsolePlace],HL
    LD B,A
    CP 10
    LD A,DOSERR_EOL
    RET Z
    XOR A
    RET
    EndOfFile:
    LD B,A
    LD [HL],0
    LD [ConsolePlace],HL
    LD A,DOSERR_EOF
    RET
.endproc

;; Shows a character.
;; In: A = the character, C = the handle's mode
;; Out: A = 0
.proc ConsoleWrite
    BIT 5,C
    JR NZ,AsText
    CALL BiosCharacterOut
    XOR A
    RET
    AsText:
    PUSH AF
    CALL CheckKey
    POP AF
    CALL ShowForDevice
    XOR A
    RET
.endproc

;; Tells whether a key waits.
;; In: C = the handle's mode
;; Out: E = $FF if one waits, else 0, A = 0
.proc ConsoleInputStatus
    BIT 5,C
    JR NZ,AsText
    CALL BiosKeyWaiting
    LD E,A
    XOR A
    RET
    AsText:
    CALL CheckKey
    LD E,A
    XOR A
    RET
.endproc

;; Gives the size of the screen.
;; Out: E = the columns, D = the lines, A = 0
.proc ConsoleSize
    CALL GetScreenSize
    XOR A
    RET
.endproc

;; Has the device CON start with a new line.
.proc EmptyConsoleLine
    LD HL,ConsoleLine + 2
    LD [ConsolePlace],HL
    LD [HL],0
    RET
.endproc

;; The jumps of the device AUX.
.proc AuxiliaryDriver
    JP AuxiliaryRead
    JP AuxiliaryWrite
    JP AlwaysReady
    JP AlwaysReady
    JP NoSize
.endproc

;; Reads a character from the auxiliary device.
;; Out: B = the character, A = 0 or an error
.proc AuxiliaryRead
    CALL AuxiliaryCharacterIn
    LD B,A
    CP $1A                              ; Ctrl+Z
    JR Z,ReadNothing::EndOfFile
    CP 13
    LD A,DOSERR_EOL
    RET Z
    XOR A
    RET
.endproc

;; Writes a character to the auxiliary device.
;; In: A = the character
;; Out: A = 0
.proc AuxiliaryWrite
    CALL AuxiliaryCharacterOut
    XOR A
    RET
.endproc

;; The jumps of the devices LST and PRN.
.proc PrinterDriver
    JP ReadNothing
    JP PrinterWrite
    JP AlwaysReady
    JP PrinterOutputStatus
    JP NoSize
.endproc

;; Prints a character.
;; In: A = the character
;; Out: A = 0, or <DOSERR_STOP> when Ctrl+STOP stopped the printer
.proc PrinterWrite
    CALL BiosPrinterOut
    JR NC,DoNothing
    RES 0,[IY+PrinterEcho-KernelState]
    LD A,DOSERR_STOP
    RET
.endproc

;; Tells whether the printer is ready.
;; Out: E = $FF if it is, else 0, A = 0
.proc PrinterOutputStatus
    CALL BiosPrinterReady
    LD E,A
    XOR A
    RET
.endproc

;; The jumps of the device NUL.
.proc NullDriver
    JP ReadNothing
    JP DoNothing
    JP AlwaysReady
    JP AlwaysReady
    JP NoSize
.endproc

;; Reads the end of the file, from a device that can't be read.
;; Out: A = <DOSERR_EOF>, B = Ctrl+Z
.proc ReadNothing
    LD B,$1A
    EndOfFile:
    LD A,DOSERR_EOF
    RET
.endproc

;; Says that a device has no screen.
;; Out: DE = 0, A = 0
.proc NoSize
    LD DE,0
.endproc

;; Does nothing.
;; Out: A = 0
.proc DoNothing
    XOR A
    RET
.endproc

;; Says that a device is ready.
;; Out: E = $FF, A = 0
.proc AlwaysReady
    LD E,$FF
    XOR A
    RET
.endproc

;; Gives the size of the screen.
;; Out: E = the columns, D = the lines
.proc GetScreenSize
    LD A,[LineLength]
    LD E,A
    LD A,[ScreenLines]                  ; with the one for the function keys
    LD HL,FunctionKeysShown
    ADD A,[HL]                          ; $FF, that is one less, when they are shown
    LD D,A
    RET
.endproc

;; Waits for a key.
;; Out: A = the character
;; Keeps: BC, DE, HL, IX, IY
.proc BiosCharacterIn
    CALL HookDosCharacterIn
    CALL FlushScreen
    PUSH IX
    LD IX,Bios::CharacterIn
    CALL CallBiosKeeping
    CALL CheckStop
    POP IX
    RET
.endproc

;; Tells whether a key waits. Most calls don't ask the BIOS, since that takes time: once no key waited, only every 101st
;; does.
;; Out: A = $FF if a key waits, else 0, zero = clear if one waits
.proc BiosKeyWaiting
    CALL HookKeyWaiting
    LD HL,BreakCheckCount
    DEC [HL]
    JR NZ,Nothing
    INC [HL]
    LD A,[PrintTicks]
    DEC A
    CALL Z,FlushScreen
    PUSH IX
    LD IX,Bios::KeyWaiting
    CALL CallBiosKeeping
    CALL CheckStop
    POP IX
    LD A,$FF
    RET NZ
    LD A,101
    LD [BreakCheckCount],A
    Nothing:
    XOR A
    RET
.endproc

;; Shows a character.
;; In: C = the character
.proc BiosWriteC
    LD A,C
.endproc

;; Shows a character.
;; In: A = the character
;; Keeps: IX
.proc BiosCharacterOut
    CALL HookDosCharacterOut
    PUSH IX
    LD IX,Bios::CharacterOut
    CALL CallBiosKeeping
    POP IX
    RET
.endproc

;; Keeps a character for the screen, to print it together with others.
;;
;; They are printed when a line ends, for an escape sequence, when 100 have come together, and else after a while.
;; Nothing calls it: <BiosCharacterOut> prints each at once, so that <PrintBuffer> stays empty.
;; In: A = the character
.proc KeepForScreen
    LD E,A
    CP $1B
    CALL Z,FlushScreen
    LD HL,PrintsKanji
    BIT 0,[HL]
    RES 0,[HL]
    JR NZ,Store
    CALL IsKanjiFirst
    JR NC,Store
    SET 0,[HL]
    Store:
    LD A,2                              ; the interrupt counts it down to 1
    LD [PrintTicks],A
    LD A,[PrintCount]
    LD C,A
    LD B,0
    LD HL,PrintBuffer
    ADD HL,BC
    LD [HL],E
    INC A
    LD [PrintCount],A
    CP 100
    JR Z,PrintKept
    LD A,[EscapeState]
    OR A
    JR NZ,PrintKept
    LD A,E
    CP 10
    JR Z,PrintKept
    CP 7                                ; a bell
    JR Z,PrintKept
    RET
.endproc

;; Prints the characters that were kept for the screen.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc FlushScreen
    CALL HookPrintBuffer
    PUSH AF
    LD A,[PrintCount]
    OR A
    JR Z,Done
    PUSH BC
    PUSH DE
    PUSH HL
    CALL PrintKept
    POP HL
    POP DE
    POP BC
    Done:
    POP AF
    RET
.endproc

;; Prints the characters in <PrintBuffer>, with the cursor hidden meanwhile. The first byte of a Kanji stays until the
;; second one comes. No register changes.
.proc PrintKept
    EX AF,AF'
    EXX
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    LD HL,PrintBuffer
    LD A,[PrintsKanji]
    BIT 0,A
    PUSH AF
    LD A,[PrintCount]
    JR Z,Print
    DEC A
    JR Z,Clear                          ; nothing but the first byte
    Print:
    LD B,A
    LD A,[EscapeState]
    OR A
    JR NZ,HaveText                      ; a cursor's text would end an escape sequence that isn't complete
    LD HL,CursorOffText
    INC B
    INC B
    INC B
    HaveText:
    CALL PrintCharacters
    PUSH HL
    LD HL,CursorOnText
    LD B,3
    LD A,[EscapeState]
    OR A
    CALL Z,PrintCharacters
    POP HL
    Clear:
    XOR A
    LD [PrintCount],A
    LD [PrintTicks],A
    POP AF
    JR Z,Skip
    LD A,[HL]                           ; the first byte of a Kanji
    LD [PrintBuffer],A
    LD A,1
    LD [PrintCount],A
    Skip:
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    POP AF
    EXX
    EX AF,AF'
    RET
.endproc

;; Prints a character on the printer.
;; In: A = the character
;; Out: carry = set if Ctrl+STOP was pressed
;; Keeps: IX
.proc BiosPrinterOut
    CALL HookDosPrinterOut
    CALL FlushScreen
    PUSH IX
    LD IX,Bios::PrinterOut
    CALL CallBiosKeeping
    POP IX
    RET
.endproc

;; Tells whether the printer is ready.
;; Out: A = $FF if it is, else 0
;; Keeps: IX
.proc BiosPrinterReady
    CALL HookPrinterReady
    PUSH IX
    LD IX,Bios::PrinterReady
    CALL CallBiosKeeping
    POP IX
    RET
.endproc

;; Reads a character from the auxiliary device, through the jump in the work area.
;; Out: A = the character
.proc AuxiliaryCharacterIn
    CALL FlushScreen
    LD HL,AuxiliaryIn
    CALL CallOutside
    RET
.endproc

;; Writes a character to the auxiliary device.
;; In: C = the character
.proc AuxiliaryWriteC
    LD A,C
.endproc

;; Writes a character to the auxiliary device, through the jump in the work area.
;; In: A = the character
.proc AuxiliaryCharacterOut
    CALL FlushScreen
    LD HL,AuxiliaryOut
    CALL CallOutside
    RET
.endproc

;; Ends the program if Ctrl+STOP was pressed.
;; Keeps: AF
.proc CheckStop
    PUSH AF
    LD A,[BreakFlag]
    SUB 3
    JR Z,Stop
    POP AF
    RET
    Stop:
    LD [BreakFlag],A                    ; 0
    LD IX,Bios::ClearKeyBuffer
    CALL CallBiosKeeping
    LD A,DOSERR_STOP
    LD B,0
    CALL AbortProgram
    Forever:
    JR Forever
.endproc

;; Calls the BIOS, and keeps the other set of registers.
;; In: IX = the routine's address, and the registers for it
;; Keeps: IY
.proc CallBiosKeeping
    EX AF,AF'
    EXX
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    EXX
    EX AF,AF'
    CALL CallBios
    EX AF,AF'
    EXX
    POP IY
    POP HL
    POP DE
    POP BC
    POP AF
    EXX
    EX AF,AF'
    RET
.endproc
