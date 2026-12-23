; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the debuggers ($401452-$4019C9 and $40165A-$4019E7)
;;
;; The ROM has two debuggers. <ScreenDebugger> is the one that the programmer's switch brings up: a line for commands,
;; and memory or a register under it. *Macintosh Technical Note* 38, "The Macintosh Plus ROM Debugger" (MACTN86), tells
;; how to use it. `SerialDebugger` comes first, and only stays if something answers on a serial port: a debugger on
;; another computer, which it obeys (`SerialCommands`). No document describes that one, and
;; the Macintosh SE's ROM doesn't have it.
;;
;; Both work on the registers that <SysError> has kept from <ErrorRegisters> on, and what they change there is what the
;; program goes on with.

; The screen's debugger.

;; How far inside the box's corner the debugger's coordinates start.
BOX_INSET = 6

;; The characters that a command can have.
LINE_CHARACTERS = 34

;; The bytes of an event, as <Traps::GetOSEvent> gives it: what happened, a word, and 14 more.
;; Also: evtBlkSize (INSIDEMAC3)
EVENT_RECORD_BYTES = 16

;; For <Traps::GetOSEvent>, the keys that go down.
;; Also: keyDownMask (INSIDEMAC3)
KEY_DOWN_EVENTS = 1 << 3

;; The backspace key's character.
BACKSPACE = $08

;; The return key's character.
RETURN = $0D

;; In an entry of <Commands>, a digit from 0 to 7.
ANY_REGISTER = '@'

;; The column after what the debugger erases of its box.
SCREEN_RIGHT = 432

;; The line after the command's.
COMMAND_BOTTOM = 17

;; The line after memory's.
MEMORY_BOTTOM = 112

;; The line of the screen that a command is on, and how far apart the lines are.
LINE_HEIGHT = 15

;; The column that a line starts at.
LINE_LEFT = 10

;; The lines of memory that <DisplayMemory> shows.
MEMORY_LINES = 6

;; The words of memory in a line.
LINE_WORDS = 8

;; Before a line's first word of memory, the column that it counts from.
WORDS_LEFT = 35

;; How far apart a line's words of memory are.
WORD_WIDTH = 45

; The serial debugger.

;; The modem port, the SCC's channel A, for <DebuggerPort>.
MODEM_PORT = 1

;; The printer port, the SCC's channel B, for <DebuggerPort>.
PRINTER_PORT = 2

;; The Shift key's code in <KeysHeld>.
SHIFT_KEY = 56

;; What `SerialDebugger` sends first: the kind of what follows.
.enum SerialReport
    ;; The answer to a command that only asks whether the debugger is there, and what the debugger asks with.
    HERE = 0
    ;; A system error: its number, a word.
    ERROR = 1
    ;; A message: its number, a word, how many bytes it has, a word, and the bytes.
    MESSAGE = 2
    ;; Memory: how many bytes, a long, and the bytes.
    MEMORY = 3
.endenum

;; Of <SPConfig>, a port that is set for the serial driver. 0 is a port that isn't set for anything.
;; Also: useAsync (INSIDEMAC3)
USE_SERIAL = 2

;; Of <SPConfig>, and of <PortBUse>'s low bits, a port for AppleTalk.
;; Also: useATalk (INSIDEMAC3)
USE_APPLETALK = 1

;; Of <PortAUse> and <PortBUse>, set while nothing has the port open.
PORT_FREE_BIT = 7

;; The result for a port that is set for something else.
;; Also: portNotCf (INSIDEMAC3)
ERROR_PORT_NOT_SET = -98

;; The result for a port that something else has open.
;; Also: portInUse (INSIDEMAC4)
ERROR_PORT_IN_USE = -97

;; What the debugger returns when nothing answers.
NO_ANSWER = -8

;; The bytes of `DebuggerPortSettings`.
PORT_SETTINGS_BYTES = 16

;; The bit of an SCC control register's read that is set when a character has come.
SCC_RECEIVED_BIT = 0

;; The bit of an SCC control register's read that is set when the next character can be written.
SCC_SEND_READY_BIT = 2

;; How far an SCC channel's data register is from its control register.
;; Also: bData (INSIDEMAC3)
SCC_DATA = 4

;; Of a trap word, set for the Toolbox's.
TOOLBOX_TRAP_BIT = 11

;; The debugger on the screen, which <ShowSystemAlert> goes to for an interrupt that the ROM doesn't expect, as the
;; programmer's switch makes. Takes a command at a time, and does the last one again for an empty line. Only its G
;; command ends it.
;; In: (a7) = the error, a word, and then <ShowSystemAlert>'s frame, a5 = where the address of QuickDraw's variable for
;; the current port is
.proc ScreenDebugger
    ; Draws the box in its usual place, with the port's coordinates from inside its corner.
    addq.l #2,a7
    lea [DSAlertRect].w,a0
    bsr.w DrawAlertBox::UsualPlace
    move.l #(ALERT_TOP + BOX_INSET) << 16 | (ALERT_LEFT + BOX_INSET),-[a7]
    Trap MovePortTo
    bsr.w ClipToAlert
    suba.w #EVENT_RECORD_BYTES,a7
    clr.w d7
    clr.l [DotAddress]
    clr.l [NextAddress]
    NextCommand:
    move.l #COMMAND_BOTTOM << 16 | SCREEN_RIGHT,-[a7]
    clr.l -[a7]
    bsr.w EraseRectangle

    ; Empties the line, from its end down: a 0 and a space in turn. A command of one letter gets its space from here.
    lea [CommandLineEnd],a6
    moveq #0,d6
    NextSpace:
    move.w #' ',-[a6]
    addq.w #2,d6
    cmpi.w #LINE_CHARACTERS,d6
    bne NextSpace

    ; A4 is where the line starts, A6 where the next character goes, and D6 how many more fit.
    movea.l a6,a4
    move.l #LINE_HEIGHT << 16 | LINE_LEFT,-[a7]
    Trap MoveTo
    moveq #'>',d0
    move.w d0,-[a7]
    Trap DrawChar
    NextKey:
    movea.l a7,a0
    moveq #KEY_DOWN_EVENTS,d0
    Trap GetOSEvent
    bne NextKey

    ; The key's character, in capitals.
    move.l [2,a7],d0
    bclr #7,d0
    cmpi.b #'a',d0
    blt Capital
    bclr #5,d0
    Capital:
    cmpi.b #RETURN,d0
    beq Enter
    cmpi.b #BACKSPACE,d0
    bne Type
    cmpa.l a6,a4
    beq NextKey
    addq.w #1,d6
    subq.l #1,a6

    ; Takes the last character off: a rectangle as wide as it, from the pen back.
    subq.l #4,a7
    move.l a7,-[a7]
    Trap GetPen
    move.l [a7],-[a7]
    subq.l #2,a7
    move.b [a6],d0
    move.w d0,-[a7]
    Trap CharWidth
    move.w [a7]+,d3
    sub.w d3,[2,a7]

    ; From near the top of the box to two lines under the pen, for what the letters have under their line.
    clr.w [a7]
    move.l a7,-[a7]
    clr.w -[a7]
    move.w #2,-[a7]
    Trap OffsetRect
    bsr.w EraseRectangle
    move.w d3,-[a7]
    neg.w [a7]
    clr.w -[a7]
    Trap Move
    bra NextKey
    Type:
    tst.w d6
    beq NextKey
    subq.w #1,d6
    move.b d0,[a6]+
    move.w d0,-[a7]
    Trap DrawChar
    bra NextKey

    ; An empty line gets the last command again.
    Enter:
    cmpa.l a4,a6
    bne HasCommand
    move.w d7,[a6]+

    ; Finds the command by its two characters.
    HasCommand:
    move.w [a4]+,d7
    lea [Commands,pc],a0
    NextEntry:
    move.w [a0]+,d0
    bmi Unknown
    move.w [a0]+,d2
    cmpi.b #ANY_REGISTER,d0
    bne Compare
    move.b d7,d0
    cmpi.b #'0',d0
    bmi NextEntry
    cmpi.b #'7',d0
    bgt NextEntry
    Compare:
    cmp.w d0,d7
    bne NextEntry
    lea [Commands,pc],a0
    jsr [0,a0,d2.w]
    Unknown:
    bra.w NextCommand
.endproc

;; The commands of <ScreenDebugger>: their two characters, and how far their routines are from here. A command's routine
;; gets the rest of the line from A4 on, and its end in A6.
Commands:
    .dbyt 'G' << 8 | ' ', Go - Commands
    .dbyt 'D' << 8 | 'M', DisplayMemory - Commands
    .dbyt 'S' << 8 | 'M', SetMemory - Commands
    .dbyt 'T' << 8 | 'D', DisplayAll - Commands
    .dbyt 'D' << 8 | ANY_REGISTER, DataRegister - Commands
    .dbyt 'A' << 8 | ANY_REGISTER, AddressRegister - Commands
    .dbyt 'P' << 8 | 'C', ProgramCounter - Commands
    .dbyt 'S' << 8 | 'R', StatusRegister - Commands
    .dbyt $FFFF ; the end: below 0

;; The G command: goes on with the program, or, with a number, to that address, in the debugger's own state.
;; In: a4 = the rest of the line, a6 = its end
.proc Go
    bsr.w ParseNumber
    beq Continue

    ; To the address, once drawing isn't held to the box.
    move.l d0,-[a7]
    bsr.w OpenAlertClip
    rts

    ; Takes the event and the return address off, and has <ShowSystemAlert> return. The windows under the box are to be
    ; drawn again.
    Continue:
    adda.w #EVENT_RECORD_BYTES + 4,a7
    clr.b [AlertUncovered].w
    bra.w ShowSystemAlert::Finish
.endproc

;; Erases a rectangle.
;; In: 4(a7) = the rectangle's top left, 8(a7) = its bottom right
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a3-a6
.proc EraseRectangle
    movea.l [a7]+,a2
    move.l a7,-[a7]
    Trap EraseRect
    addq.l #8,a7
    jmp [a2]
.endproc

;; The DM command: shows 96 bytes of memory, six lines of eight words, from the address given, or from where the last
;; command stopped.
;; In: a4 = the rest of the line, a6 = its end
;; Keeps: d7, a5-a7
.proc DisplayMemory
    move.l #MEMORY_BOTTOM << 16 | SCREEN_RIGHT,-[a7]
    clr.l -[a7]
    bsr EraseRectangle
    bsr.w ParseAddress
    bclr #0,d0
    movea.l d0,a3
    move.l d0,[DotAddress]
    moveq #MEMORY_LINES - 1,d6
    moveq #LINE_HEIGHT,d5
    NextLine:
    addi.w #LINE_HEIGHT,d5
    move.w #LINE_LEFT,-[a7]
    move.w d5,-[a7]
    Trap MoveTo
    move.l a3,d0
    bsr PrintLong
    moveq #LINE_WORDS - 1,d4
    moveq #WORDS_LEFT,d3
    NextWord:
    addi.w #WORD_WIDTH,d3
    move.w d3,-[a7]
    move.w d5,-[a7]
    Trap MoveTo
    move.w [a3]+,d0
    bsr PrintWord
    dbf d4,NextWord
    dbf d6,NextLine
    move.l a3,[NextAddress]
    rts
.endproc

;; Draws an address as six hexadecimal digits.
;; In: d0 = the address, whose high byte doesn't show
;; Keeps: d3-d7, a2-a7
.proc PrintLong
    swap d0
    bsr PrintByte
    swap d0
.endproc

;; Draws a word as four hexadecimal digits.
;; In: d0 = the word
;; Keeps: d3-d7, a2-a7
.proc PrintWord
    move.w d0,-[a7]

    ; The high byte: a rotation through the extend flag, which changes only bits that don't show.
    roxr.w #8,d0
    bsr PrintByte
    move.w [a7]+,d0
.endproc

;; Draws a byte as two hexadecimal digits.
;; In: d0 = the byte
;; Keeps: d3-d7, a2-a7
.proc PrintByte
    move.w d0,-[a7]
    ror.w #4,d0
    bsr PrintDigit
    move.w [a7]+,d0
.endproc

;; Draws a hexadecimal digit.
;; In: d0 = the digit, in bits 0 to 3
;; Out: d0 = its character, in the low byte
;; Keeps: d3-d7, a2-a7
.proc PrintDigit
    andi.b #$0F,d0
    ori.b #'0',d0
    cmpi.b #'9',d0
    ble Draw
    addq.w #'A' - '9' - 1,d0
    Draw:
    move.l d0,-[a7]
    move.w d0,-[a7]
    Trap DrawChar
    move.l [a7]+,d0
    rts
.endproc

;; The SM command: writes numbers to memory from an address on, each as many bytes as its digits need, up to four, and
;; then shows it with <DisplayMemory>. An empty line after it does the DM command.
;; In: a4 = the rest of the line, a6 = its end
;; Out: d7 = the DM command
;; Keeps: a5-a7
.proc SetMemory
    bsr.w ParseAddress
    movea.l d0,a1
    lea [DotAddress],a0
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.w #'D' << 8 | 'M',d7
    NextNumber:
    bsr.w ParseNumber
    beq.w DisplayMemory

    ; The number's bytes, the last one first.
    movea.l a1,a2
    NextByte:
    move.b d0,[-1,a2,d1.w]
    asr.l #8,d0
    addq.l #1,a1
    subq.l #1,d1
    bne NextByte
    bra NextNumber
.endproc

;; The TD command: shows the memory that the registers are kept in, <ErrorRegisters>.
;; In: a4 = the rest of the line, a6 = its end
;; Keeps: d7, a5-a7
.proc DisplayAll
    move.l #ErrorRegisters,[NextAddress]
    bra.w DisplayMemory
.endproc

;; The commands D0 to D7: show a data register, or set it with a number.
;; In: d0 = the register's digit, a4 = the rest of the line, a6 = its end
;; Keeps: d7, a5-a7
.proc DataRegister
    lea [ErrorRegisters],a3
    bra ShowOrSetRegister
.endproc

;; The commands A0 to A7: show an address register, or set it with a number.
;; In: d0 = the register's digit, a4 = the rest of the line, a6 = its end
;; Keeps: d7, a5-a7
.proc AddressRegister
    lea [ErrorRegisters + 8 * 4],a3
    bra ShowOrSetRegister
.endproc

;; The PC command: shows the program counter, or sets it with a number.
;; In: a4 = the rest of the line, a6 = its end
;; Keeps: d7, a5-a7
.proc ProgramCounter
    lea [ErrorProgramCounter],a3
    bra ShowOrSetRegister::ShowOrSet
.endproc

;; The SR command: shows the status register, or sets it with a number.
;; In: a4 = the rest of the line, a6 = its end
;; Keeps: d7, a5-a7
.proc StatusRegister
    lea [ErrorStatus],a3
    bsr ParseNumber
    beq ShowOrSetRegister::ShowWord
    move.w d0,[a3]
    rts
.endproc

;; Shows a register that <SysError> kept, or sets it with a number.
;; In: d0 = its number's character, a3 = the first of its kind's place in memory, a4 = the rest of the line, a6 = the
;; line's end
;; Keeps: d7, a5-a7
.proc ShowOrSetRegister
    bsr DigitValue
    lsl.l #2,d0
    adda.l d0,a3
    ShowOrSet:
    bsr ParseNumber
    beq Show
    move.l d0,[a3]
    rts

    ; Has D6, which is 0 when the line has no number, say that one word shows and not two.
    ShowWord:
    moveq #-1,d6
    Show:
    move.l #MEMORY_BOTTOM << 16 | SCREEN_RIGHT,-[a7]
    clr.l -[a7]
    bsr.w EraseRectangle
    move.l #48 << 16 | 16,-[a7]
    Trap MoveTo
    move.w [a3]+,d0
    tst.w d6
    bne LastWord
    bsr.w PrintWord
    move.w [a3]+,d0
    LastWord:
    bsr.w PrintWord
    rts
.endproc

;; The value of a hexadecimal digit. It takes any character for one.
;; In: d0 = the character, a capital, in the low byte
;; Out: d0 = its value, 0 to 15
;; Keeps: d1-d7, a0-a7
.proc DigitValue
    andi.l #$FF,d0
    cmpi.b #'9',d0
    ble Digit
    subq.b #'A' - '9' - 1,d0
    Digit:
    andi.b #$0F,d0
    rts
.endproc

;; Takes a number from the line, or else the address after the last that a command got to.
;; In: a4 = the rest of the line, a6 = its end
;; Out: d0 = the address, a4 = the rest of the line after it
;; Keeps: d7, a1-a3, a5-a7
.proc ParseAddress
    bsr ParseNumber
    bne Done
    move.l [NextAddress],d0
    Done:
    rts
.endproc

;; Takes a number from the line: a sum or a difference of hexadecimal numbers, which can have a $ before them, of `.`,
;; the address that the last command for memory started at, and of the registers `PC`, `RA0` to `RA7` and `RD0` to
;; `RD7`. An `@` before any of these takes the long that it is the address of.
;; In: a4 = the rest of the line, a6 = its end
;; Out: d0 = the number, d1 = the bytes that it needs, the most that one of its parts does, 0 for no number, zero = set
;; when there is none, a4 = the rest of the line after it
;; Keeps: d7, a1-a3, a5-a7
.proc ParseNumber
    moveq #0,d4
    moveq #0,d6

    ; D5 counts a part's digits, D3 the @ before it, and D1 is its value.
    NextPart:
    moveq #0,d5
    clr.w [NumberNegative]
    moveq #0,d3
    moveq #0,d0
    moveq #0,d1
    SkipSpaces:
    cmpa.l a6,a4
    bge.w Value
    NextCharacter:
    move.b [a4]+,d0
    cmpi.b #' ',d0
    ble SkipSpaces
    cmpi.b #'@',d0
    bne NotIndirect
    addq.w #1,d3
    bra NextCharacter
    NotIndirect:
    cmpi.b #'+',d0
    beq NextCharacter
    cmpi.b #'-',d0
    bne NotSign
    not.b [NumberNegative]
    bra NextCharacter
    NotSign:
    cmpi.b #'$',d0
    bne.w NotHexadecimal
    moveq #0,d0
    move.b [a4]+,d0
    NextDigit:
    bsr DigitValue
    addq.w #1,d5
    lsl.l #4,d1
    add.l d0,d1
    cmpa.l a6,a4
    bge Value
    move.b [a4]+,d0
    cmpi.b #'0',d0
    bge NextDigit

    ; Each @ takes the long at the address, which is made even.
    Value:
    tst.w d3
    beq Fetched
    moveq #8,d5
    Fetch:
    bclr #0,d1
    movea.l d1,a0
    move.l [a0],d1
    subq.w #1,d3
    bne Fetch
    Fetched:
    tst.b [NumberNegative]
    beq Add
    neg.l d1
    Add:
    add.l d1,d4
    addq.w #1,d5
    lsr.w #1,d5
    cmpi.w #4,d5
    ble Size
    moveq #4,d5
    Size:
    cmp.w d6,d5
    ble Sized
    move.w d5,d6
    Sized:
    cmpi.b #'+',d0
    beq MoreParts
    cmpi.b #'-',d0
    bne Done

    ; The sign is the next part's.
    MoreParts:
    move.b d0,-[a4]
    bra.w NextPart
    Done:
    move.l d4,d0
    move.l d6,d1
    rts
    NotHexadecimal:
    cmpi.b #'.',d0
    bne NotDot
    move.l [DotAddress],d1
    moveq #1,d2

    ; An address, eight digits. D2 is how far the character after the name is.
    Named:
    moveq #8,d5
    SkipName:
    move.b [a4]+,d0
    subq.w #1,d2
    bne SkipName
    bra Value
    NotDot:
    move.w d0,d2
    lsl.w #8,d2
    move.b [a4],d2
    cmpi.w #'P' << 8 | 'C',d2
    bne NotCounter
    move.l [ErrorProgramCounter],d1
    moveq #2,d2
    bra Named
    NotCounter:
    cmpi.b #'R',d0
    bne.w NextDigit
    cmpi.b #'A',d2
    bne NotAddressRegister
    lea [ErrorRegisters + 8 * 4],a0
    Register:
    moveq #0,d2
    move.b [1,a4],d2
    subi.w #'0',d2
    bmi.w NextDigit
    cmpi.w #7,d2
    bgt.w NextDigit
    lsl.w #2,d2
    move.l [0,a0,d2.w],d1
    moveq #3,d2
    bra Named
    NotAddressRegister:
    cmpi.b #'D',d2
    bne.w NextDigit
    lea [ErrorRegisters],a0
    bra Register
.endproc

.if SE_ROM = 0

;; The debugger that <Debugger> has until a startup disk brings another. It answers an interrupt that the ROM doesn't
;; expect by looking for another computer on a serial port, the modem port, or with the Shift key held the printer port.
;; Once one answers, it tells that computer of every system error, and does what it says (<SerialCommands>).
;; In: d0 = the error, a word, 0 for the interrupt until a computer has answered, or with bit 15 set a message's number,
;; a0 = the message's bytes
;; Out: d0 = 0 to go on with the program, or not 0 when the debugger can't deal with the error
.proc SerialDebugger
    bclr #15,d0
    bne Message
    tst.w d0
    bne.w Error
    moveq #MODEM_PORT,d0
    btst #SHIFT_KEY & 7,[KeysHeld + (SHIFT_KEY >> 3)].w
    beq OpenPort
    moveq #PRINTER_PORT,d0
    OpenPort:
    bra.w OpenDebuggerPort

    ; The report's kind, from D1, and its number, from D0.
    SendReport:
    move.w d0,-[a7]
    move.b d1,d0
    bsr.w SendByte
    move.w [a7]+,d0
    bra.w SendWord
    Message:
    movea.l a0,a2
    moveq #SerialReport::MESSAGE,d1
    bsr SendReport
    move.w [MessageBytes],d2
    move.w d2,d0
    bsr.w SendWord
    NextCharacter:
    subq.w #1,d2
    blt NextCommand
    move.b [a2]+,d0
    bsr.w SendByte
    bra NextCharacter
    Error:
    moveq #SerialReport::ERROR,d1
    bsr SendReport

    ; From here on every system error comes here.
    Connected:
    bset #DebuggerFlag::ALL_ERRORS_BIT,[Debugger].w
    NextCommand:
    moveq #0,d1
    bsr.w ReceiveByte

    ; The command is only a byte, and what D0 had above it stays: after more than 255 bytes of memory, or an error's
    ; number above that, this goes wrong.
    lea [SerialCommands,pc],a0
    add.w d0,d0
    adda.w [0,a0,d0.w],a0
    jsr [a0]
    bra NextCommand
.endproc

;; The commands of the serial debugger, a byte each from 0 up, as how far their routines are from here.
SerialCommands:
    .dbyt ReportHere - SerialCommands
    .dbyt SendMemory - SerialCommands
    .dbyt ReceiveMemory - SerialCommands
    .dbyt CallRoutine - SerialCommands
    .dbyt CatchTraps - SerialCommands
    .dbyt ResumeProgram - SerialCommands

;; The serial debugger's command 0: answers with <SerialReport::HERE>.
;; Keeps: d2-d7, a2-a7
.proc ReportHere
    moveq #SerialReport::HERE,d0
    bra.w SendByte
.endproc

;; The serial debugger's command 1: sends memory. An address and a count of bytes follow it, longs.
;; In: d1 = 0
;; Keeps: d3-d7, a3-a7
.proc SendMemory
    bsr.w ReceiveLong
    movea.l d0,a2
    bsr.w ReceiveLong
    move.l d0,d2
    moveq #SerialReport::MEMORY,d0
    bsr.w SendByte
    move.l d2,d0
    bsr.w SendLong
    NextByte:
    subq.l #1,d2
    bmi Done
    move.b [a2]+,d0
    bsr.w SendByte
    bra NextByte
    Done:
    rts
.endproc

;; The serial debugger's command 2: writes memory. An address, a count of bytes, both longs, and the bytes follow it.
;; In: d1 = 0
;; Keeps: d3-d7, a3-a7
.proc ReceiveMemory
    bsr.w ReceiveLong
    movea.l d0,a2
    bsr.w ReceiveLong
    move.l d0,d2
    NextByte:
    subq.l #1,d2
    bmi Done
    bsr.w ReceiveByte
    move.b d0,[a2]+
    bra NextByte
    Done:
    rts
.endproc

;; The serial debugger's command 3: goes to a routine, which can return to the debugger. Its address follows, a long.
;; In: d1 = 0
.proc CallRoutine
    bsr.w ReceiveLong
    movea.l d0,a0
    jmp [a0]
.endproc

;; The serial debugger's command 4: has <StopAtTrap> look at every trap, for those from <FirstCaughtTrap> to
;; <LastCaughtTrap>, which the other computer sets beforehand as it does other memory.
;; Keeps: d0-d7, a1-a7
.proc CatchTraps
    lea [StopAtTrap,pc],a0
    move.l [LINE_A_VECTOR].w,[CaughtTrapHandler]
    move.l a0,[LINE_A_VECTOR].w
    rts
.endproc

;; The serial debugger's command 5: returns from <SerialDebugger>, to go on with the program.
;; Out: d0 = 0, a7 = after its own return address and <SerialDebugger>'s
;; Keeps: d1-d7, a0-a6
.proc ResumeProgram
    addq.l #4,a7
    moveq #0,d0
    rts
.endproc

;; What <OpenDebuggerPort> writes to a channel's control registers, a register's number and its value: about 9,600 bits
;; a second, 8 bits, two stop bits.
DebuggerPortSettings:
    SccWrite 4, $4C   ; the clock is 16 times the bits' rate, 2 stop bits
    SccWrite 14, 0    ; the bit rate generator off, while its rate is set
    SccWrite 11, $50  ; receives and sends by the bit rate generator
    SccWrite 12, $0A  ; its rate, the low byte: 3.672 MHz / (2 * 16 * (10 + 2))
    SccWrite 13, 0    ; the high byte
    SccWrite 14, $01  ; the bit rate generator on, from the RTxC input
    SccWrite 3, $C1   ; receives, 8 bits
    SccWrite 5, $6A   ; sends, 8 bits, with RTS on

;; Sets a serial port up and looks for another computer on it: sends it a 0, and goes on to <SerialDebugger::Connected>
;; if it answers soon.
;; In: d0 = the port, <MODEM_PORT> or <PRINTER_PORT>
;; Out: d0 = <NO_ANSWER>, or <ERROR_PORT_NOT_SET> or <ERROR_PORT_IN_USE>
.proc OpenDebuggerPort
    move.w d0,[DebuggerPort]

    ; <SPConfig> has the modem port's use in its high four bits, the printer port's in the low ones.
    move.b [SPConfig].w,d1
    subq.w #1,d0
    bne UseFound
    lsr.b #4,d1
    UseFound:
    andi.b #$0F,d1
    beq CheckOpen
    subq.b #USE_SERIAL,d1
    beq CheckOpen
    moveq #ERROR_PORT_NOT_SET,d0
    bra Fail
    CheckOpen:
    lea [PortAUse].w,a0
    move.b [0,a0,d0.w],d1
    bclr #PORT_FREE_BIT,d1
    bne Open
    eori.b #USE_SERIAL,d1
    beq Open
    moveq #ERROR_PORT_IN_USE,d0
    Fail:
    tst.w d0
    rts
    Open:
    bsr GetDebuggerPort
    lea [DebuggerPortSettings,pc],a2
    moveq #PORT_SETTINGS_BYTES,d1
    bsr.w InitScc::SetChannel
    moveq #SerialReport::HERE,d0
    bsr SendByte

    ; Gives the other computer about a tenth of a second.
    move.w #$E000,d0
    Wait:
    subq.w #1,d0
    bne Wait

    ; Below 0 has <ReceiveByte> return at once.
    moveq #-1,d1
    bsr ReceiveByte
    bpl.w SerialDebugger::Connected
    moveq #NO_ANSWER,d0
    rts
.endproc

;; Sends a long to the debugger's port, the high byte first.
;; In: d0 = the long
;; Keeps: d2-d7, a2-a7
.proc SendLong
    move.l d0,-[a7]
    lsr.l #8,d0
    lsr.l #8,d0
    bsr SendWord
    move.l [a7]+,d0
.endproc

;; Sends a word to the debugger's port, the high byte first.
;; In: d0 = the word
;; Keeps: d2-d7, a2-a7
.proc SendWord
    move.w d0,-[a7]
    lsr.w #8,d0
    bsr SendByte
    move.w [a7]+,d0
.endproc

;; Sends a byte to the debugger's port, once the SCC can take it.
;; In: d0 = the byte
;; Out: d1 = the channel's status before, a byte
;; Keeps: d0, d2-d7, a2-a7
.proc SendByte
    bsr.w GetDebuggerPort
    move.b [a1],d1
    Wait:
    move.w [a7],[a7] ; gives the SCC time
    btst #SCC_SEND_READY_BIT,[a1]
    beq Wait
    move.b d0,[SCC_DATA,a0]
    rts
.endproc

;; Gets the addresses of the debugger's port.
;; Out: a0 = its control register for writes, a1 = its control register for reads
;; Keeps: d0-d7, a2-a7
.proc GetDebuggerPort
    movea.l [SCCWr].w,a0
    movea.l [SCCRd].w,a1
    cmpi.w #MODEM_PORT,[DebuggerPort]
    bne Done
    addq.l #SCC_CHANNEL_A,a0
    addq.l #SCC_CHANNEL_A,a1
    Done:
    rts
.endproc

;; Receives a long from the debugger's port, the high byte first.
;; In: d1 = 0
;; Out: d0 = the long
;; Keeps: d1-d7, a2-a7
.proc ReceiveLong
    bsr.w ReceiveWord
    lsl.l #8,d0
    lsl.l #8,d0
.endproc

;; Receives a word from the debugger's port, the high byte first.
;; In: d1 = 0
;; Out: d0 = the word, in the low half
;; Keeps: d1-d7, a2-a7
.proc ReceiveWord
    bsr.w ReceiveByte
    lsl.w #8,d0
.endproc

;; Receives a byte from the debugger's port.
;; In: d1 = 0 to wait for it, or not 0 to return at once when none is there, a byte
;; Out: d0 = the byte, in the low byte, or as it was when there is none, negative = the byte's bit 7, or d1's when there
;; is none
;; Keeps: d1-d7, a2-a7
.proc ReceiveByte
    bsr GetDebuggerPort
    Wait:
    btst #SCC_RECEIVED_BIT,[a1]
    bne Received
    tst.b d1
    beq Wait
    rts
    Received:
    move.w [a7],[a7] ; gives the SCC time
    move.b [SCC_DATA,a1],d0
    rts
.endproc

;; The trap handler that <CatchTraps> puts in front of the dispatcher: takes the traps from <FirstCaughtTrap> to
;; <LastCaughtTrap>, by number, for the exception <SystemError::LINE_A>, and has the dispatcher do the others.
.proc StopAtTrap
    movem.l d0/a0,-[a7]

    ; The trap word is where the exception's program counter points, above two registers and the status register.
    movea.l [2 * 4 + 2,a7],a0
    move.w [a0],d0
    btst #TOOLBOX_TRAP_BIT,d0
    beq SystemTrap
    andi.w #TOOLBOX_TRAPS - 1,d0
    bra Numbered
    SystemTrap:
    andi.w #SYSTEM_TRAPS - 1,d0
    Numbered:
    cmp.w [FirstCaughtTrap],d0
    blt Dispatch
    cmp.w [LastCaughtTrap],d0
    bgt Dispatch
    movem.l [a7]+,d0/a0

    ; This means to return to the ninth call at <Exceptions>, but adds its 16 bytes to the address's high word: it goes
    ; to $501128, which is past the ROM.
    pea [Exceptions,pc]
    addi.w #(SystemError::LINE_A - 1) * 2,[a7]
    rts
    Dispatch:
    movem.l [a7]+,d0/a0
    move.l [CaughtTrapHandler],-[a7]
    rts
.endproc
.endif
