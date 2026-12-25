; retrocore: style=strict
;; The msdos environment: a .COM program, which DOS loads at $0100 of a segment it picks, and runs
;;
;; A project includes it as <environment.inc>. The build writes the program as a .COM file, the letters and digits of
;; the project's name in capitals, cut to eight, and puts it on a disk with the DOS of the machine's DOS disk and an
;; AUTOEXEC.BAT that runs it; a launch boots the disk. DOS starts the program with CS, DS, ES and SS all its segment,
;; whose first 256 bytes are the program segment prefix that the names here with an offset under $0100 are in, and
;; with SP at the end of the segment or of memory, if that comes first, a word of 0 on the stack. The program ends
;; with <DOS_EXIT>, or with RET, which goes to the start of the prefix, where an <INT_PROGRAM_END> is. To call DOS,
;; put the function's number in AH, then `INT INT_DOS`. AX may change in any function, even where nothing is said to
;; come back in it. Those from <DOS_CREATE> to <DOS_SEEK> come back with the carry flag set when they fail, the
;; error's number in AX. All of them are in DOS 2.0 and later.

.ifndef RC_ENVIRONMENT_INC

;; Set once a build has included the target's environment header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_ENVIRONMENT_INC = 1

.assert .defined(RC_ENV_MSDOS), "environment.inc for msdos is for targets whose environment is msdos."
.include <ascii.inc>

; The interrupts.

;; Ends the program, with CS the program segment prefix's.
INT_PROGRAM_END = $20

;; Calls DOS, with the function's number in AH.
INT_DOS = $21

;; Goes to a routine of the program's when Ctrl+Break is pressed.
INT_CONTROL_BREAK = $23

;; Goes to a routine of the program's when a disk or another device fails.
INT_CRITICAL_ERROR = $24

; The program segment prefix, by offset in the program's segment.

;; A word, the bytes that the program has in its segment.
SegmentBytes = $0006

;; A word, the segment of the environment, whose strings are each a name, `=`, a value and a 0, with another 0 after the
;; last.
EnvironmentSegment = $002C

;; The file control block that DOS makes of the command's first parameter.
FirstFcb = $005C

;; The file control block that DOS makes of the command's second parameter.
SecondFcb = $006C

;; How many characters are in <CommandTail>. A file search writes what it finds from here on, unless a program gives it
;; another place.
CommandTailLength = $0080

;; What was typed after the program's name, from the character after it, and then a Return.
CommandTail = $0081

; DOS's functions, by their numbers in AH.

;; Waits for a key, writes it and returns it in AL, which is 0 before the code of a key with no character.
DOS_READ_KEY_ECHO = $01

;; Writes the character in DL.
DOS_WRITE_CHARACTER = $02

;; With $FF in DL, returns a waiting key in AL with the zero flag clear, or with none the zero flag set; with another
;; DL, writes it.
DOS_DIRECT_CONSOLE = $06

;; Waits for a key and returns it in AL, which is 0 before the code of a key with no character.
DOS_READ_KEY = $08

;; Writes the characters at DS:DX up to a <STRING_END>.
DOS_WRITE_STRING = $09

;; Reads a line into the buffer at DS:DX, whose first byte says how many characters it holds, the Return among them. The
;; second comes back as how many were typed before the Return, and the characters come after it.
DOS_READ_LINE = $0A

;; Returns $FF in AL when a key waits, or 0.
DOS_KEY_WAITING = $0B

;; Sets the vector of the interrupt in AL to DS:DX.
DOS_SET_VECTOR = $25

;; Returns DOS's version, the major number in AL and the minor in AH, and changes BX and CX. A major number of 0 is of a
;; DOS before 2.0.
DOS_VERSION = $30

;; Returns in ES:BX the vector of the interrupt in AL.
DOS_GET_VECTOR = $35

;; Creates the file whose name, ended by a 0, is at DS:DX, or empties it, with the attributes in CX, 0 for none. Returns
;; its handle in AX.
DOS_CREATE = $3C

;; Opens the file whose name, ended by a 0, is at DS:DX, to read with 0 in AL, to write with 1 or both with 2. Returns
;; its handle in AX.
DOS_OPEN = $3D

;; Closes the file whose handle is in BX.
DOS_CLOSE = $3E

;; Reads up to CX bytes from the file whose handle is in BX to DS:DX. Returns in AX how many it read, 0 at the end.
DOS_READ = $3F

;; Writes CX bytes from DS:DX to the file whose handle is in BX. Returns in AX how many it wrote, fewer when the disk is
;; full.
DOS_WRITE = $40

;; Deletes the file whose name, ended by a 0, is at DS:DX.
DOS_DELETE = $41

;; Moves to CX:DX in the file whose handle is in BX, the high word in CX, from its start with 0 in AL, from where it is
;; with 1 or from its end with 2. Returns the place in DX:AX.
DOS_SEEK = $42

;; Ends the program, with the code in AL for a batch file's `IF ERRORLEVEL`.
DOS_EXIT = $4C

; The files that are open when a program starts, by their handles.

;; What is typed, or the file after a `<` in the command.
STANDARD_INPUT = 0

;; The screen, or the file after a `>` in the command.
STANDARD_OUTPUT = 1

;; The screen, whatever the command says.
STANDARD_ERROR = 2

;; The first serial port.
STANDARD_SERIAL = 3

;; The printer.
STANDARD_PRINTER = 4

; Characters.

;; The character that ends a string for <DOS_WRITE_STRING>.
STRING_END = '$'

;; A Return, which with <LINE_FEED> ends a line on the screen.
RETURN = Ascii::CR

;; A line feed.
LINE_FEED = Ascii::LF

.endif
