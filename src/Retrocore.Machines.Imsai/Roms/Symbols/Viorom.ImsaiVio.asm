; rom: $F800-$FFFF sha256=fef11f30fb1851cb15bbf2ff5b69bc0fda41f7939524829fb7ee59971d5f805b
; data: $FB92-$FBE1
; data: $FC29-$FC45
; data: $FF2D-$FF39
; data: $FFC0-$FFFF
; equate: FIRMWARE
;; The names of the IMSAI VIO-C's firmware, $F800-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; Has the monitor start again.
CONTROL_C = 3

;; The keyboard's status and the MIO's, and the control port of each.
STATUS_PORT = 3

;; Moves down a line.
LINE_FEED = 10

;; Moves to the start of the line.
RETURN = 13

;; What is added to a row or column in the sequence that places the cursor.
POSITION_BASE = 32

;; What the cursor is in the mode with all 256 characters: a checkerboard.
CURSOR_BLOCK = 127

;; Deletes a character.
RUBOUT = 127

;; Goes back to the top after the last line, rather than scroll.
WRAP_AROUND = 128

;; What <EscapeCode> is ANDed with, so that a lowercase letter is its capital's code.
CAPITAL_MASK = 223

;; The byte that a tape's records start with.
SYNC_BYTE = 230

;; The characters on the largest screen, 80 by 24.
MOST_CHARACTERS = 1920

;; The refresh memory: the screen's characters, line after line.
;; Also: REFRESH (VIOFM77)
Screen = $F000

;; The cursor's line, from 0.
;; Also: CURLIN (VIOFM77)
CursorLine = $F780

;; The first of them.
;; Also: SYSRAM (VIOFM77)
Variables = $F780

;; The cursor's column, from 0.
;; Also: CURCOL (VIOFM77)
CursorColumn = $F781

;; $FF while new characters are shown reversed, else 0.
;; Also: INVIDIO (VIOFM77)
Reversing = $F782

;; 0 in the mode with all 256 characters, else not.
;; Also: VDIMDE (VIOFM77)
TextMode = $F783

;; $FF while new characters push the rest of the line right, else 0.
;; Also: INSRT (VIOFM77)
Inserting = $F784

;; The characters of an escape sequence so far, ESC the first, or 0 outside one.
;; Also: ESCCNT (VIOFM77)
EscapeCount = $F785

;; The character after the last ESC.
;; Also: ESCCDE (VIOFM77)
EscapeCode = $F786

;; The address of a program's own table of control codes, looked in before <Tables::ControlCodes> for all but
;; <RUBOUT>, or 0.
;; Also: USERCTR (VIOFM77)
UserControls = $F787

;; The address of a program's own table of escape sequences, looked in before <Tables::EscapeSequences>, or 0.
;; Also: USERESC (VIOFM77)
UserEscapes = $F789

;; The address of a program's own table of monitor commands, looked in before <Tables::MonitorCommands>, or 0.
;; Also: USERCMD (VIOFM77)
UserCommands = $F78B

;; The address of three bytes of RAM for <Commands::Input> and <Commands::Output> to build an instruction in.
;; Also: RAMPTR (VIOFM77)
InstructionBuffer = $F78D

;; The cursor's address in <Screen>.
;; Also: CURPTR (VIOFM77)
CursorAddress = $F78F

;; $FF while reversed characters are protected, else 0.
;; Also: PRTMD (VIOFM77)
Protecting = $F791

;; The character that the cursor covers.
;; Also: CCUR (VIOFM77)
Covered = $F792

;; The character being written.
;; Also: CCHAR (VIOFM77)
Character = $F793

;; The command byte in force, with the firmware's two bits.
;; Also: CTRLC (VIOFM77)
Command = $F794

;; The tab stops, a bit for each column. A byte has eight columns, the first in bit 7 and the rest from bit 0 up.
;; Also: TAB (VIOFM77)
TabStops = $F795

;; The characters on a line.
;; Also: CLINE (VIOFM77)
LineLength = $F79F

;; The last line's number: 23 or 11.
;; Also: LPAGE (VIOFM77)
LastLine = $F7A1

;; The characters on the screen.
;; Also: NCHARS (VIOFM77)
ScreenLength = $F7A2

;; Not 0 once a tab has passed a protected character.
;; Also: PRUPRF (VIOFM77)
PassedProtected = $F7A4

;; IMSAI's source calls it the entry point's flag. Nothing uses it.
;; Also: USERF (VIOFM77)
EntryFlag = $F7A5

;; The address after the screen's last character.
;; Also: LASTC (VIOFM77)
ScreenEnd = $F7A6

;; The board's command port, the last byte of the refresh memory.
;; Also: CTRPORT (VIOFM77)
CommandPort = $F7FF

;; The first of the monitor's stack: <CommandPort>, which a push doesn't reach.
MONITOR_STACK = $F7FF

;; The firmware.
;; Also: VIOFM (VIOFM77)
FIRMWARE = $F800

;; The addresses that programs call and jump to.
.scope Vectors

;; Sets the terminal up: 80 by 24, capitals, a blank screen. Tab stops and modes are cleared. The flags
;; come back as they were.
;; Keeps: A, B, C, D, E, H, L
Initialize = $F800

;; Writes a character on the screen, or does what a control code or an escape sequence says. <Tables::ControlCodes> and
;; <Tables::EscapeSequences> list them. The flags come back as they were.
;; In: A = the character
;; Keeps: A, B, C, D, E, H, L
Write = $F803

;; Starts the monitor. It doesn't return.
RunMonitor = $F806

;; Shows on the screen what is typed, to try the terminal out. It doesn't return.
;; Also: VIOTEST (VIOFM77)
Test = $F809

.endscope

;; The terminal.
.scope Terminal

;; Sets the terminal up, for <Vectors::Initialize>. The flags come back as they were.
;; Keeps: A, B, C, D, E, H, L
;; Also: INIT (VIOFM77)
Initialize = $F815

.endscope

.scope Terminal continued
.scope Initialize

;; Clears a variable.
;; Also: INIT1 (VIOFM77)
NextVariable = $F81F

.endscope
.endscope

.scope Terminal continued

;; Sets the command byte, and what follows from it: the screen's size and mode. Ends an escape sequence.
;; In: A = the command
;; Also: SETCMD (VIOFM77)
SetCommand = $F83A

;; Ends an escape sequence.
;; Out: A = 0
;; Keeps: B, C, D, E, H, L
;; Also: ESCRET (VIOFM77)
EndEscape = $F879

;; Writes a character, for <Vectors::Write>. The flags come back as they were.
;; In: A = the character
;; Keeps: A, B, C, D, E, H, L
;; Also: CHAROUT (VIOFM77)
Write = $F87E

.endscope

.scope Terminal continued
.scope Write

;; Shows the character and moves on.
;; Also: CHAR1 (VIOFM77)
Show = $F8D6

;; Ends by working out the cursor's address and showing it.
;; Also: BMP10 (VIOFM77)
PlaceCursor = $F8DC

;; Ends by showing the cursor.
;; Also: BMP1 (VIOFM77)
ShowCursor = $F8DF

.endscope
.endscope

;; The routines that move the cursor and change the screen, most of them for a control code.
.scope Controls

;; Moves the cursor right, past protected characters, and to the next line at the end of one. After a scroll or a return
;; to the top, it looks for the protection of another byte than the one the cursor is now at.
;; Also: BMPCUR (VIOFM77)
Forward = $F8E7

;; Moves the cursor down a line.
;; Also: LFEED (VIOFM77)
LineFeed = $F8F6

;; Moves the cursor down a line, and scrolls or goes back to the top after the last.
;; In: HL = <CursorLine>
;; Also: BMPCUR1 (VIOFM77)
NextLine = $F8F9

;; Scrolls the screen up a line, or takes the cursor to the top: with <WRAP_AROUND>, or with all 256 characters.
;; In: HL = <CursorLine>
;; Also: SCROLL (VIOFM77)
Scroll = $F900

.endscope

.scope Controls continued
.scope Scroll

;; Puts the cursor at the top left.
;; Also: SCROLL3 (VIOFM77)
ToTop = $F90D

;; Moves every line but the first up one. The subtraction needs no borrow for any of the four sizes.
;; Also: SCROLL1 (VIOFM77)
MoveUp = $F912

;; Blanks the last line.
;; Also: SCROLL2 (VIOFM77)
BlankLast = $F926

.endscope
.endscope

.scope Terminal continued

;; Does what a control code says, from the program's own table if it has one, or from <Tables::ControlCodes>.
;; In: HL = <Character>
;; Also: CONTROL (VIOFM77)
Control = $F929

.endscope

.scope Terminal continued
.scope Control

;; Looks in the firmware's table.
;; Also: NOUSER (VIOFM77)
OwnTable = $F939

;; Runs a routine with DE = <CursorColumn>, and has it return to where a written character ends.
;; In: HL = the routine
;; Also: FNDCTRL (VIOFM77)
Run = $F945

.endscope
.endscope

.scope Terminal continued

;; Takes a character of an escape sequence, ESC the first. From the second on, runs the sequence's routine for each,
;; until one ends the sequence.
;;
;; A program's own table is searched for the character just taken, not the sequence's code, so in a sequence of
;; more characters it is looked in again for each.
;; In: HL = <Character>
;; Also: ESCAPE (VIOFM77)
Escape = $F94D

.endscope

.scope Terminal continued
.scope Escape

;; Looks in the program's table.
;; Also: ESCAP1 (VIOFM77)
Search = $F960

;; Looks in the firmware's table.
;; Also: NUESC (VIOFM77)
OwnTable = $F96F

;; Runs a routine with A = the command byte and DE = <SetCommand>, for it to change the one and jump to the other.
;; In: HL = the routine
;; Also: FNDESC (VIOFM77)
Run = $F97D

.endscope
.endscope

.scope Controls continued

;; Moves the cursor up a line, or not at all from the first.
;; In: DE = <CursorColumn>
;; Also: UPLINE (VIOFM77)
Up = $F984

;; Moves the cursor back a column, or not at all from the first.
;; In: DE = <CursorColumn>, or <CursorLine> to move up
;; Also: BCKLNE (VIOFM77)
Back = $F985

.endscope

.scope Controls continued
.scope Back

;; Stores the column or line in A.
;; Also: BCKL1 (VIOFM77)
Store = $F989

.endscope
.endscope

.scope Controls continued

;; Moves the cursor to the start of the line, and stops inserting.
;; In: DE = <CursorColumn>
;; Also: CRET (VIOFM77)
Return = $F98B

;; Turns the protection of reversed characters on or off.
;; Also: PRTECT (VIOFM77)
ToggleProtection = $F992

;; Turns inserting on or off.
;; Also: INSMDE (VIOFM77)
ToggleInserting = $F998

;; Blanks the screen, but for protected characters, and puts the cursor at the top left.
;; Also: BLNKS (VIOFM77)
EraseScreen = $F99F

.endscope

.scope Controls continued
.scope EraseScreen

;; Blanks a character.
;; Also: BLNKS1 (VIOFM77)
NextCharacter = $F9A6

;; Goes on to the next.
;; Also: BLNKS2 (VIOFM77)
Skip = $F9B1

.endscope
.endscope

.scope Controls continued

;; Puts the cursor at the top left.
;; Also: HOME (VIOFM77)
Home = $F9B8

;; Blanks from the cursor to the end of the line, or to the next protected character.
;; Also: BLANKL (VIOFM77)
EraseField = $F9BF

.endscope

.scope Controls continued
.scope EraseField

;; Blanks a character, unless it is protected.
;; Also: BLANKL3 (VIOFM77)
NextCharacter = $F9C2

;; Blanks it.
;; Also: BLANKL1 (VIOFM77)
Blank = $F9CE

.endscope
.endscope

.scope Controls continued

;; Has the characters that follow shown reversed, or no longer.
;; Also: PROTC (VIOFM77)
ToggleReversing = $F9D7

;; Deletes the character at the cursor, and moves the rest of the field left.
;; Also: DELETE (VIOFM77)
DeleteCharacter = $F9DD

;; Counts the characters from the cursor to the end of its field: the line's end, or the next protected character.
;; Out: HL = the cursor's address, BC = the characters, the cursor's included
;; Also: CHARLN (VIOFM77)
FieldLength = $F9EE

.endscope

.scope Controls continued
.scope FieldLength

;; Counts a character.
;; Also: CHARLN1 (VIOFM77)
NextCharacter = $F9FF

;; Gets the cursor's address back.
;; Also: CHARLN2 (VIOFM77)
Done = $FA0F

.endscope
.endscope

;; The tables that find a routine by a code, and their search. A code of 0 ends each, and a program's own tables have
;; the same form.
.scope Tables

;; Looks for a code in a table of `Entry`s, which a code of 0 ends.
;; In: A = the code, HL = the table
;; Out: zero = set if it is not there, HL = its routine if it is, B = the code
;; Keeps: C
;; Also: LOOKUP (VIOFM77)
Find = $FA11

.endscope

.scope Tables continued
.scope Find

;; Goes on to the next entry.
;; Also: TBLUP1 (VIOFM77)
Skip = $FA23

.endscope
.endscope

.scope Controls continued

;; Deletes the cursor's line: moves those after it up, and blanks the last. The cursor goes to the start of the line.
;; In: DE = <CursorColumn>
;; Also: DLINE (VIOFM77)
DeleteLine = $FA29

.endscope

.scope Controls continued
.scope DeleteLine

;; Blanks the line at DE, whose length is on the stack.
;; Also: DLINE1 (VIOFM77)
BlankLine = $FA31

.endscope
.endscope

.scope Controls continued

;; Puts a blank line at the cursor's: moves it and those after it down, and the last is lost. The cursor goes to the
;; start of the line.
;; In: DE = <CursorColumn>
;; Also: ENLINE (VIOFM77)
InsertLine = $FA36

.endscope

.scope Controls continued
.scope InsertLine

;; Blanks a character.
;; Also: EN1 (VIOFM77)
NextCharacter = $FA45

.endscope
.endscope

.scope Controls continued

;; Moves the cursor to the start of its line, and counts what is on the lines after it.
;; In: DE = <CursorColumn>
;; Out: DE = the line's address, HL = the length of a line, BC = the characters on the lines after it
;; Also: NMCHM (VIOFM77)
LinesBelow = $FA4D

;; Counts the characters from the cursor to the end of the screen.
;; Out: HL = the cursor's address, BC = the characters, the cursor's included
;; Also: CHARSN (VIOFM77)
CharactersLeft = $FA5D

;; Shows the graphics of characters $80-$FF for text.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: HIGH128 (VIOFM77)
ExtendedText = $FA71

;; Shows all 256 characters.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: GRAPHIC (VIOFM77)
Graphics = $FA77

;; Shows ASCII text.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: LOW128 (VIOFM77)
AsciiText = $FA7B

;; Has the screen scroll, or go back to the top.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: SCRL (VIOFM77)
ToggleScroll = $FA81

;; Has lowercase letters shown as they are, or as capitals.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: UPLOW (VIOFM77)
ToggleLowercase = $FA85

;; Reverses the whole screen.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: VIDIO (VIOFM77)
ToggleScreen = $FA89

;; Shows 24 lines or 12.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: LINES (VIOFM77)
ToggleLines = $FA8D

;; Shows 80 columns or 40.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: COLS (VIOFM77)
ToggleColumns = $FA91

;; Shows the cursor: the character there reversed, or <CURSOR_BLOCK> with all 256 characters. One already reversed
;; looks no different.
;; Also: INSCURS (VIOFM77)
ShowCursor = $FA95

;; Clears every tab stop.
;; Also: CLRTBS (VIOFM77)
ClearTabs = $FAA7

.endscope

.scope Controls continued
.scope ClearTabs

;; Clears a byte of them.
;; Also: CLRT1 (VIOFM77)
NextByte = $FAAD

.endscope
.endscope

.scope Controls continued

;; Sets a tab stop at the cursor's column, or clears the one there.
;; Also: SETTAB (VIOFM77)
ToggleTab = $FAB6

.endscope

.scope Controls continued
.scope ToggleTab

;; Turns the byte back.
;; Also: SETD2 (VIOFM77)
TurnBack = $FABB

.endscope
.endscope

.scope Controls continued

;; Gets the tab stop of the cursor's column.
;; Out: A = the byte of <TabStops> that has it, turned so that it is in bit 7, B = the turns, DE = the byte's address
;; Also: FNDTB (VIOFM77)
FindTab = $FAC4

.endscope

.scope Controls continued
.scope FindTab

;; Starts on a byte.
;; Also: FNDTB1 (VIOFM77)
NextByte = $FACC

;; Turns the byte until the bit is the first. Column 0's byte turns all the way round.
;; Also: FNDTDN (VIOFM77)
Found = $FADA

;; Turns it by a bit.
;; Also: FNDTB2 (VIOFM77)
Turn = $FADC

.endscope
.endscope

.scope Controls continued

;; Moves the cursor to the next tab stop outside a protected field, or to the first character after a protected field,
;; or to the top left if there is neither.
;; Also: TABB (VIOFM77)
Tab = $FAE2

.endscope

.scope Controls continued
.scope Tab

;; Moves on a column.
;; Also: TAB3 (VIOFM77)
NextColumn = $FAE6

;; Tests for a protected character.
;; Also: TAB1 (VIOFM77)
TestCharacter = $FAF1

;; Tests for the end of a protected field, or a tab stop.
;; Also: TAB2 (VIOFM77)
TestStop = $FB01

.endscope
.endscope

.scope Controls continued

;; Works out the cursor's address from its line and column.
;; Out: HL = the address, also in <CursorAddress>, B = 0, C = the column, DE = the length of a line
;; Also: CALPOS (VIOFM77)
Address = $FB0C

.endscope

.scope Controls continued
.scope Address

;; Adds a line.
;; Also: CALPOS1 (VIOFM77)
NextLine = $FB19

;; Adds the column.
;; Also: CALPOS2 (VIOFM77)
AddColumn = $FB21

.endscope
.endscope

.scope Controls continued

;; Moves the cursor right a column. At the end of a line it goes to the next line's first, but its line's number is
;; the caller's to change.
;; Out: DE = the cursor's address, zero = set at the end of a line, with A = <LastLine>'s value and HL = <CursorLine>
;; Keeps: B, C
;; Also: BMPC (VIOFM77)
Advance = $FB26

;; Places the cursor: takes the line and then the column, each plus <POSITION_BASE>, or the last there is for one past
;; the end. The sign of an 8-bit difference decides, so a code below <POSITION_BASE>, or one far above the last, such as
;; $B8 for the line on a screen of 24 lines, puts the cursor outside the screen. It runs for the sequence's = first, and
;; does nothing.
;; Also: ADDCURS (VIOFM77)
Place = $FB3D

.endscope

.scope Controls continued
.scope Place

;; Stores the position in B, or the last, in A, if it is past that.
;; Also: XADD3 (VIOFM77)
Store = $FB53

;; Takes the column, and ends the sequence.
;; Also: XADD (VIOFM77)
TakeColumn = $FB59

.endscope
.endscope

.scope Controls continued

;; Puts <Character> at the cursor, reversed if <Reversing> says so. While <Inserting>, first moves the rest of the
;; field right, whose last character is lost.
;; Also: INSCHR (VIOFM77)
Insert = $FB63

.endscope

.scope Controls continued
.scope Insert

;; Stores the character.
;; Also: INSC3 (VIOFM77)
Store = $FB7A

;; Stores what is in A.
;; Also: INSC4 (VIOFM77)
StoreCode = $FB85

.endscope
.endscope

.scope Controls continued

;; Copies bytes from the last to the first, so that they can move up by less than their count.
;; In: HL = the last byte, DE = where it goes, BC = the count, which may be 0
;; Out: HL = the address before the first byte, DE = the one before where it went, BC = 0
;; Also: MVCDN (VIOFM77)
CopyDown = $FB87

.endscope

.scope Tables continued

;; The control codes, and <RUBOUT>.
;; Also: CTRTBL (VIOFM77)
ControlCodes = $FB92

;; The characters after ESC, ANDed with <CAPITAL_MASK>, which makes = a control code.
;; Also: ESCTBL (VIOFM77)
EscapeSequences = $FBC0

.endscope

;; The monitor. A command is a letter, then hexadecimal numbers with a comma or a space between them, and Return. A key
;; pressed while memory is shown, tested or compared, or the cassette is used, stops the command.
.scope Monitor

;; Starts the monitor, for <Vectors::RunMonitor>.
;; Also: MONT (VIOFM77)
Start = $FBE2

;; Asks for a command and runs it. Also where a command ends that an error or a key stops.
;; Also: PRMPT (VIOFM77)
Prompt = $FBFC

.endscope

.scope Monitor continued
.scope Prompt

;; Looks in the firmware's table.
;; Also: NUCMD (VIOFM77)
OwnTable = $FC1E

;; Runs the command's routine, which returns to the prompt. B = 1 for the firmware's own, and those that share code
;; count it up or down to tell themselves apart.
;; Also: FNDCMD (VIOFM77)
Run = $FC28

.endscope
.endscope

.scope Monitor continued

;; What the monitor says first.
;; Also: SIGNON (VIOFM77)
SignOn = $FC29

;; IMSAI's copyright, which is not shown.
CopyrightNotice = $FC38

.endscope

;; The monitor's commands. Each starts after its letter has been read, with B = 1, and returns to the prompt.
.scope Commands

;; J address: jumps to a program.
;; Also: JUMP (VIOFM77)
Jump = $FC46

;; C address: calls a routine, which can return to the prompt.
;; Also: CALL1 (VIOFM77)
Call = $FC47

;; E address: shows a byte of memory and takes another for it. After a new byte or none, Return ends, - goes back to the
;; byte before, and anything else on to the next. The digits shift into the old byte, so with one digit the old low
;; digit becomes the high one.
;; Also: ENTR (VIOFM77)
Enter = $FC4B

;; D start,end: shows memory, 16 bytes on a line or 8 on one of 40 columns. Waits for a key after 24 lines, or 12.
;; Also: DISP (VIOFM77)
Display = $FC6D

.endscope

.scope Commands continued
.scope Display

;; Shows a line, unless a key is pressed.
;; Also: DISP2 (VIOFM77)
NextLine = $FC7C

;; Shows a byte.
;; Also: DISP1 (VIOFM77)
NextByte = $FC92

.endscope
.endscope

.scope Commands continued

;; ESC: reads the character after an ESC, which the terminal already has. The sequence that places the cursor needs
;; two more, which the prompt's own Return and line feed are taken for. <Controls::Place> then puts the cursor far
;; outside the screen, and the prompt's ? goes into RAM.
;; Also: ESCAP (VIOFM77)
EscapeSequence = $FCA9

;; Writes a byte as two hexadecimal digits, and a space.
;; In: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: OHEXB (VIOFM77)
WriteByte = $FCAD

;; Writes a word as four hexadecimal digits, and a space.
;; In: HL = the word
;; Keeps: B, C, D, E, H, L
;; Also: OHEXHL (VIOFM77)
WriteWord = $FCB6

;; P start,end: protects the 1K blocks of RAM 4A boards.
;; Also: PROT (VIOFM77)
Protect = $FCBF

;; U start,end: lets 1K blocks of RAM 4A boards be written.
;; In: B = 1, or 2 to protect them
;; Also: UNPRT (VIOFM77)
Unprotect = $FCC0

.endscope

.scope Commands continued
.scope Unprotect

;; Puts what to do in the low bits of the blocks' numbers.
;; Also: MEMP (VIOFM77)
MakeCommands = $FCC3

;; Does a block.
;; Also: PROT1 (VIOFM77)
NextBlock = $FCCC

.endscope
.endscope

.scope Commands continued

;; H: loads a tape in Intel's hexadecimal format from the keyboard's port, until a record without data. The characters
;; are shown as they come, and C if a record's sum is wrong, which ends it.
;;
;; It doesn't work: <ReadHexByte> gives the sum of the bytes so far, not the byte, and keeps the sum in D, which has
;; the count of data bytes here. So a record goes to the wrong address, with the wrong bytes.
;; Also: INTEL (VIOFM77)
LoadHex = $FCD5

.endscope

.scope Commands continued
.scope LoadHex

;; Reads a byte of data and stores it.
;; Also: DATA (VIOFM77)
NextByte = $FCEF

.endscope
.endscope

.scope Commands continued

;; Reads two hexadecimal digits. Anything else stops the command, but for G: <Console::DigitValue> leaves the zero flag
;; set for it, and <Tape::TypeError> then reads the cassette.
;; In: D = a sum
;; Out: A = the sum with the byte added, D = the same, E = the byte, zero = set if the sum is 0
;; Also: IBYTE (VIOFM77)
ReadHexByte = $FD04

;; Reads the first and last addresses of a range, and works out its length.
;; Out: HL = the first, BC = the length, DE = the last, A = the character after them
;; Also: SIZE (VIOFM77)
ReadRange = $FD20

;; M start,end,destination: copies memory.
;; Also: MOVE (VIOFM77)
Move = $FD2D

.endscope

.scope Commands continued
.scope Move

;; Copies it.
;; Also: MOVE1 (VIOFM77)
Copy = $FD30

.endscope
.endscope

.scope Commands continued

;; F start,end,byte: fills memory, by copying the first byte on.
;; Also: FILL (VIOFM77)
Fill = $FD34

;; T start,end: tests memory with every value in each byte, which it puts back. The first byte that fails is shown,
;; with what it has and what it should have, and ends the test. It is left with the value that failed.
;;
;; The byte at the end address is not tested, but with only one address, or two that are the same, the count passes 0
;; and the test goes on until a byte fails or a key is pressed.
;; Also: MEMTEST (VIOFM77)
Test = $FD40

.endscope

.scope Commands continued
.scope Test

;; Tests a byte.
;; Also: MEM2 (VIOFM77)
NextByte = $FD44

;; Tests a value.
;; Also: MEM1 (VIOFM77)
NextValue = $FD46

;; Shows the byte that failed.
;; Also: MEMERR (VIOFM77)
Failed = $FD5D

.endscope
.endscope

.scope Commands continued

;; I port: reads a port and shows the byte. It builds the IN in RAM, at the address that the R command gave.
;; Also: INPORT (VIOFM77)
Input = $FD66

;; O port,byte: writes a byte to a port. It builds the OUT in RAM, at the address that the R command gave.
;; In: B = 1, or 0 to read the port
;; Also: OUTPORT (VIOFM77)
Output = $FD67

.endscope

.scope Commands continued
.scope Output

;; Shows the byte that a port gave.
;; Also: IORET (VIOFM77)
Done = $FD87

.endscope
.endscope

.scope Commands continued

;; R address: says where <Input> and <Output> have three bytes of RAM.
;; Also: RAMFND (VIOFM77)
SetBuffer = $FD8C

;; V start,end,other: compares memory with other memory, and shows the bytes that differ.
;; Also: CMPBLK (VIOFM77)
Verify = $FD93

.endscope

.scope Commands continued
.scope Verify

;; Compares a byte.
;; Also: CMPBLK1 (VIOFM77)
NextByte = $FD96

;; Goes on, unless a key is pressed.
;; Also: CMPB1 (VIOFM77)
Same = $FDA5

.endscope
.endscope

.scope Commands continued

;; S start,end,word,mask: looks for a word with its high byte first in memory, and shows where it is. Memory's
;; words are ANDed with the mask, or not without one, and the word is not.
;; Also: SEARCH (VIOFM77)
Search = $FDB1

.endscope

.scope Commands continued
.scope Search

;; Compares a word. The mask is on the stack.
;; Also: SEARCH1 (VIOFM77)
NextByte = $FDBE

;; Goes on to the next byte.
;; Also: CMP16 (VIOFM77)
Different = $FDCF

.endscope
.endscope

.scope Commands continued

;; Reads the first and last addresses of a range, and another number.
;; Out: HL = the first, BC = the length, DE = the number, A = the character after them
;; Also: PARM4 (VIOFM77)
ReadRangeAndNumber = $FDD7

.endscope

;; The copy that the terminal and the monitor share.
.scope Memory

;; Copies bytes from the first to the last.
;; In: HL = the first byte, DE = where it goes, BC = the count, which may be 0
;; Out: HL = the address after the last byte, DE = the one after where it went, BC = 0
;; Also: MVCUP (VIOFM77)
Copy = $FDDD

.endscope

;; The cassette's commands and routines. A key pressed while a byte is awaited goes back to the monitor's prompt.
.scope Tape

;; X, or X start,end,address: loads a file and calls the program at its start address.
;; Also: EXEC (VIOFM77)
LoadAndRun = $FDE8

;; L, or L start,end,address: loads a file, where its header says or where the command does, and shows the three
;; addresses. Shows * for each record, or C for one whose sum is wrong.
;;
;; A file without a header does not load, even with the addresses given: <ReadHeader> has read the first record's type
;; by the time it finds that it is not a header's, and the type is then read again.
;; In: B = 1, or 0 to call the program
;; Also: LOAD (VIOFM77)
Load = $FDE9

;; Loads a file where its header says.
;; Also: HEADER (VIOFM77)
UseHeader = $FE04

;; Reads the records if a header came, and stops the command with T if not, or for a wrong digit in a tape for the H
;; command. A G there comes with the zero flag set, so it reads the records (<Commands::ReadHexByte>).
;; In: zero = set if a header came
;; Also: ERR2 (VIOFM77)
TypeError = $FE07

;; Shows a character and stops the command.
;; In: A = the character
;; Also: ERR1 (VIOFM77)
Stop = $FE0C

;; Reads a file's data records, shows its addresses, and calls the program if the command says so.
;;
;; It takes from the stack the start address, then the last, then the first, then the command's B.
;; Also: RDRCRDS (VIOFM77)
ReadRecords = $FE12

.endscope

.scope Tape continued
.scope ReadRecords

;; Reads a record.
;; Also: RDRCRD (VIOFM77)
NextRecord = $FE21

;; Tests its type, in A. Nothing comes here with a type already read.
;; Also: RDRCRD1 (VIOFM77)
TestType = $FE24

;; Reads a byte.
;; Also: RDATA (VIOFM77)
NextByte = $FE30

;; Shows an address. The last is the start address.
;; Also: LP2 (VIOFM77)
NextAddress = $FE5A

.endscope
.endscope

.scope Tape continued

;; Reads a file's header, showing its name.
;; Out: zero = set if there is one, which leaves its start address on the stack, over its last and its first
;; Also: RDHEAD (VIOFM77)
ReadHeader = $FE66

.endscope

.scope Tape continued
.scope ReadHeader

;; Shows a character of the name.
;; Also: NM1 (VIOFM77)
NextCharacter = $FE74

;; Puts an address on the stack, under the return address.
;; Also: ADDRS (VIOFM77)
NextAddress = $FE80

.endscope
.endscope

.scope Tape continued

;; Finds the start of a file, and stops the command with I if it isn't one.
;; Also: CASINIT (VIOFM77)
FindFile = $FE8E

.endscope

.scope Tape continued
.scope FindFile

;; Reads another <SYNC_BYTE>.
;; Also: CASIN2 (VIOFM77)
NextByte = $FE93

.endscope
.endscope

.scope Tape continued

;; Writes a byte on the cassette. The flags come back as they were.
;; In: A = the byte
;; Keeps: A, B, C, D, E, H, L
;; Also: CASOUT (VIOFM77)
WriteByte = $FEA2

;; G: writes <SYNC_BYTE> on the cassette until a key is pressed, for the A command to adjust the recorder by.
;; Also: GEN (VIOFM77)
WriteSync = $FEAE

.endscope

.scope Tape continued
.scope WriteSync

;; Writes a byte.
;; Also: GEN1 (VIOFM77)
NextByte = $FEB5

.endscope
.endscope

.scope Tape continued

;; Reads a byte from the cassette.
;; Out: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: CASIN (VIOFM77)
ReadByte = $FEC2

;; Reads a byte from the cassette and adds it to a sum.
;; In: HL = the sum
;; Out: A = the byte, HL = the sum with it
;; Keeps: B, C, D, E
;; Also: CASINCK (VIOFM77)
ReadAndAdd = $FED0

.endscope

.scope Tape continued
.scope ReadAndAdd

;; Adds the byte in A.
;; Also: CHKSUM (VIOFM77)
Add = $FED3

.endscope
.endscope

.scope Tape continued

;; A: fills the smallest screen, the top 6 lines of the largest, with what the cassette has, over and over, so that a
;; good recording of <WriteSync>'s bytes stands still while the recorder is adjusted. Each byte's place is first marked
;; with <CURSOR_BLOCK>.
;; Also: ALIGN (VIOFM77)
Align = $FEDA

.endscope

.scope Tape continued
.scope Align

;; Starts at the top.
;; Also: ALL4 (VIOFM77)
NextScreen = $FEE0

;; Shows a byte.
;; Also: ALL3 (VIOFM77)
NextByte = $FEE6

.endscope
.endscope

.scope Tape continued

;; Reads the cassette by the bit until <SYNC_BYTE> comes, and has the MIO read bytes from there.
;; Also: BYTESET (VIOFM77)
FindByte = $FEF6

.endscope

.scope Tape continued
.scope FindByte

;; Reads the last eight bits.
;; Also: BYTE1 (VIOFM77)
NextBit = $FEFA

.endscope
.endscope

.scope Tape continued

;; Reads two bytes from the cassette, the low one first.
;; Out: HL = the word, A = its high byte
;; Keeps: B, C, D, E
;; Also: CASWD (VIOFM77)
ReadWord = $FF07

.endscope

;; What the monitor reads and writes.
.scope Console

;; Reads a key, and shows it. Return also moves down a line, and Control-C starts the monitor again.
;; Out: A = the key, or <LINE_FEED> for Return
;; Keeps: B, C, D, E, H, L
;; Also: CHIN (VIOFM77)
Read = $FF10

;; Waits for a key.
;; Out: A = the key, with bit 7 clear
;; Keeps: B, C, D, E, H, L
;; Also: CHIN1 (VIOFM77)
ReadKey = $FF21

;; Reads two hexadecimal numbers. With only one, both are it.
;; Out: HL = the first, DE = the second, A = the character after them
;; Keeps: B, C
;; Also: PARM2 (VIOFM77)
ReadTwoNumbers = $FF3A

.endscope

.scope Console continued
.scope ReadTwoNumbers

;; Reads the second.
;; Out: DE = it
;; Also: PARM3 (VIOFM77)
ReadSecond = $FF4A

.endscope
.endscope

.scope Console continued

;; Moves the cursor to the start of the next line.
;; Out: A = <LINE_FEED>
;; Keeps: B, C, D, E, H, L
;; Also: CRLF (VIOFM77)
NewLine = $FF50

;; Reads a hexadecimal number, of which the last four digits count, up to a character that isn't a digit.
;; Out: HL = the number, or 0 without a digit, A = the character after it
;; Keeps: B, C, D, E
;; Also: IHEX (VIOFM77)
ReadNumber = $FF5B

.endscope

.scope Console continued
.scope ReadNumber

;; Adds a digit.
;; Also: IHEX1 (VIOFM77)
AddDigit = $FF6A

.endscope
.endscope

.scope Console continued

;; Gets the value of a hexadecimal digit, a capital from A to F.
;; In: A = the character
;; Out: A = the value, carry = set if it isn't a digit
;; Keeps: B, C, D, E, H, L
;; Also: ASBI (VIOFM77)
DigitValue = $FF74

.endscope

.scope Console continued
.scope DigitValue

;; Makes carry mean an error.
;; Also: ASBI1 (VIOFM77)
Turn = $FF83

.endscope
.endscope

.scope Console continued

;; Shows two bytes of memory and their address, on a line of their own.
;; In: HL = the address after the first
;; Out: HL = as it was
;; Keeps: B, C, D, E
;; Also: SRCPNT (VIOFM77)
WriteWordAt = $FF85

.endscope

.scope Console continued
.scope WriteWordAt

;; Shows the byte in A.
;; Also: SRCPNT1 (VIOFM77)
WriteLast = $FF89

.endscope
.endscope

.scope Console continued

;; Shows a byte of memory and its address, on a line of their own.
;; In: HL = the address after it
;; Out: HL = as it was
;; Keeps: B, C, D, E
;; Also: PNTMEM (VIOFM77)
WriteCell = $FF8D

;; Writes a byte as two hexadecimal digits.
;; In: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: OHEX (VIOFM77)
WriteHex = $FF9A

;; Writes the low 4 bits of a byte as a hexadecimal digit.
;; In: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: BIAS (VIOFM77)
WriteDigit = $FFA7

;; Writes text on a new line. The firmware doesn't use it.
;; In: HL = the text, which a 0 ends
;; Also: MSG (VIOFM77)
WriteLine = $FFB3

;; Writes text.
;; In: HL = the text, which a 0 ends
;; Keeps: B, C, D, E
;; Also: MSGNC (VIOFM77)
WriteText = $FFB6

.endscope

.scope Tables continued

;; The monitor's commands.
;; Also: CMDTBL (VIOFM77)
MonitorCommands = $FFC0

.endscope


;; What a program looks for to know that the board is there: CP/M 2.2's BIOS for the IMSAI does.
Identifier = $FFFD

