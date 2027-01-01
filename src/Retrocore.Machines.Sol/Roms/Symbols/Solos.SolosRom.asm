; rom: $C000-$C7FF sha256=8c7583b56fdd1a7ddff8d88582968c02c6cb4ac3386d98525f2fd493dd4927d6
; data: $C037-$C037
; data: $C24A-$C2CA
; data: $C4A6-$C4A6
; data: $C525-$C52A
; data: $C7FF-$C7FF
; equate: Rom
;; The names of the Sol's SOLOS ROM, $C000-$C7FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; The serial port's pseudo port, or recorder 1: what a command uses when its number is left out.
DEFAULT_NUMBER = 1

;; Selects 300 baud rather than 1200.
SLOW_TAPE = 32

;; Turns recorder 2's motor on.
;; Also: TAPE2 (SOLSM78)
TAPE_2 = 64

;; Turns recorder 1's motor on.
;; Also: TAPE1 (SOLSM78)
TAPE_1 = 128

;; <EscapeState> after an ESC.
ESCAPE_STARTED = 255

.scope FileControl

;; How the file is being used: 0, or one of the FILE_ values.
ACCESS = 0

;; Where in the buffer the next byte is, which when writing is also how many it holds.
POSITION = 2

.endscope


;; The serial port's status, when read.
;; Also: SERST (SOLSM78)
SerialStatus = $F8

;; The serial port's data.
;; Also: SDATA (SOLSM78)
SerialData = $F9

;; The keyboard's, parallel port's and tape's status, when read.
;; Also: STAPT (SOLSM78)
SystemStatus = $FA

;; The same port for the tape: its status when read, and the recorders' motors and speed when written.
;; Also: TAPPT (SOLSM78)
TapeControl = $FA

;; The tape's data.
;; Also: TDATA (SOLSM78)
TapeData = $FB

;; The keyboard's data.
;; Also: KDATA (SOLSM78)
KeyboardData = $FC

;; The parallel port's data.
;; Also: PDATA (SOLSM78)
ParallelData = $FD

;; The display's scrolling, when written: bits 0 to 3 are the row of <ScreenMemory> at the top of the screen, and bits 4
;; to 7 the first row that is not blanked.
;; Also: DSTAT (SOLSM78)
DisplayControl = $FE

;; The sense switches, which SOLOS doesn't read. CUTER chooses its pseudo ports by them.
;; Also: SENSE (SOLSM78)
SenseSwitches = $FF

;; The personality module's address.
Rom = $C000

;; Starts SOLOS, as a reset does: the Sol's hardware has the first four fetches after a reset read this ROM, so the
;; processor, starting at address 0, runs this byte and the jump after it.
;;
;; The byte also tells a program which system runs it: it is 0 in SOLOS and $7F in CUTER.
;; Also: START (SOLSM78, SOLOSUM77)
Start = $C000

;; Starts SOLOS again: clears its variables and the screen and waits for a command.
;; Also: INIT (SOLSM78, SOLOSUM77)
Restart = $C001

;; Ends a program and returns to SOLOS's commands, keeping its memory and settings.
;; Also: RETRN (SOLSM78, SOLOSUM77)
ReturnToCommands = $C004

;; Opens a tape file to read or write a byte at a time. See <Files::Open>.
;; In: A = the file, which is also the recorder's number, 1 or 2, HL = the address of its `TapeHeader`
;; Out: carry = clear
;; Also: FOPEN (SOLSM78, SOLOSUM77)
OpenFile = $C007

;; Closes a tape file, first writing what is left of one being written.
;; In: A = the file, 1 or 2
;; Out: carry = set when the file is not open
;; Also: FCLOS (SOLSM78, SOLOSUM77)
CloseFile = $C00A

;; Reads the next byte of an open tape file.
;; In: A = the file, 1 or 2
;; Out: A = the byte, carry = set on an error or at the end of the file, negative = set with carry at the end
;; Also: RDBYT (SOLSM78, SOLOSUM77)
ReadFileByte = $C00D

;; Writes the next byte of an open tape file.
;; In: A = the file, 1 or 2, B = the byte
;; Out: carry = set when the file is not open or is being read
;; Also: WRBYT (SOLSM78, SOLOSUM77)
WriteFileByte = $C010

;; Finds a block on a tape by the name in a header, and reads it into memory.
;; In: A = the recorder's motor and the speed (<TAPE_1> or <TAPE_2>, plus <SLOW_TAPE> for 300 baud), HL = the address of
;;   a `TapeHeader` with the name, DE = where to put the data, or 0 for the address in the tape's header
;; Out: DE = the block's size, or as it was when no block was found, carry = set on an error or when MODE was pressed
;; Also: RDBLK (SOLSM78, SOLOSUM77)
ReadTapeBlock = $C013

;; Writes a header and the memory it describes to a tape.
;; In: A = the recorder's motor and the speed, as in <ReadTapeBlock>, HL = the address of the `TapeHeader`
;; Out: carry = clear
;; Also: WRBLK (SOLSM78, SOLOSUM77)
WriteTapeBlock = $C016

;; Prints a character on the pseudo port in use, <OutputPort>.
;;
;; B and C are kept too, but for the display's escape sequences 3 and 4, which return a value in them, as in
;; <Display::Print>. A user's routine must keep the registers itself.
;; In: B = the character
;; Keeps: D, E, H, L
;; Also: SOUT (SOLSM78, SOLOSUM77)
CharacterOut = $C019

;; Prints a character on a pseudo port.
;;
;; B and C are kept as in <CharacterOut>.
;; In: A = the pseudo port, 0 to 3, B = the character
;; Keeps: D, E, H, L
;; Also: AOUT (SOLSM78, SOLOSUM77)
CharacterOutTo = $C01C

;; Takes a character from the pseudo port in use, <InputPort>, if one is waiting. A user's routine must keep
;; the registers itself.
;; Out: A = the character, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: SINP (SOLSM78, SOLOSUM77)
CharacterIn = $C01F

;; Takes a character from a pseudo port, if one is waiting: a program that wants to wait calls until zero is clear.
;;
;; A null that is waiting comes back as A = 0 with zero clear: the drivers go by the port's status, not by the
;; character.
;; In: A = the pseudo port, 0 to 3
;; Out: A = the character, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: AINP (SOLSM78, SOLOSUM77)
CharacterInFrom = $C022

;; Runs the driver a pseudo port stands for, with the caller's HL and return address.
;;
;; Only the low half of the table's address is added to, so each table lies within one page.
;; In: A = the pseudo port, of which bits 0 and 1 count, HL = the table of drivers, <InputDrivers> or <OutputDrivers>
;; Also: IOPRC (SOLSM78)
SelectDriver = $C026

;; Takes the key waiting at the keyboard, if any: pseudo port 0's input.
;;
;; This is the pattern for every input driver, the user's included: return with zero set when nothing is waiting, else
;; with the character and zero clear.
;; Out: A = the key, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: KSTAT (SOLSM78)
KeyboardIn = $C02E

;; Starts SOLOS from the ROM's byte $38, where the 8080's `rst $38` goes if the ROM answers at page 0. The listing says
;; only that the jump is part of the automatic start.
RestartFromRst38 = $C038

;; Prints a character on a pseudo port.
;; In: A = the pseudo port, 0 to 3, B = the character
;; Keeps: D, E, H, L
;; Also: OUTPR (SOLSM78)
SelectOutput = $C03B

;; Takes the character waiting at the serial port, if any: pseudo port 1's input.
;; Out: A = the character, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: SSTAT (SOLSM78)
SerialIn = $C042

;; Sends a character to the serial port once it can take one: pseudo port 1's output.
;; In: B = the character
;; Keeps: B, C, D, E, H, L
;; Also: SDROT (SOLSM78)
SerialOut = $C04A

.scope Display

;; Prints a character on the display, or does what a control character or escape sequence says.
;;
;; B and C are kept but for escape sequences 3 and 4, which return a value in them.
;; In: B = the character
;; Keeps: D, E, H, L
;; Entry:
;;   ShowCursor = puts the cursor back, waits and returns, for <ContinueEscape>
;; Also: VDMOT (SOLSM78)
Print = $C054

.endscope

.scope Display continued
.scope Print

;; Removes the character's parity. A null does nothing.
;; Also: CHPCK (SOLSM78)
RemoveParity = $C05E

;; Sets the cursor's bit in the character now under it.
;; Also: GOBACK (SOLSM78)
ShowCursor = $C06B

;; Counts HL down until H is 0.
;; Also: TIMER (SOLSM78)
Wait = $C077

;; Returns to the caller.
;; Also: GOBK (SOLSM78)
Exit = $C07C

.endscope
.endscope

.scope Display continued

;; Goes on to the next entry of a table for <FindControl>, past the address of the last one.
;; Also: NEXT (SOLSM78)
NextControl = $C080

;; Finds a character in <Controls> and runs its routine, with the cursor hidden, HL the cursor's address and carry
;; clear. One that isn't there goes to <PutCharacter>.
;; In: B = the character, HL = the table
;; Also: TSRCH (SOLSM78)
FindControl = $C082

;; Puts a character on the screen at the cursor and moves the cursor on. A delete is ignored.
;; In: B = the character
;; Also: CHAR (SOLSM78)
PutCharacter = $C094

;; Puts any byte on the screen at the cursor and moves the cursor on, scrolling after the last column of the last row.
;; In: B = the character
;; Also: OCHAR (SOLSM78)
PutAnyCharacter = $C098

.endscope

.scope Display continued
.scope PutAnyCharacter

;; Moves the cursor to the first column, and scrolls.
;; Also: SCROLL (SOLSM78)
StartRow = $C0AC

.endscope
.endscope

.scope Display continued

;; Scrolls the screen up a row: blanks the top row, and makes the one after it the top.
;; In: A = 0
;; Also: SROL (SOLSM78)
ScrollUp = $C0B0

;; Moves the cursor on one place, to the start of the next row after the last column.
;; Also: OK (SOLSM78)
MoveOn = $C0C1

;; Moves the cursor down a row, from the bottom one to the top.
;; Entry:
;;   WrapRow = moves the cursor to row A, of which the low four bits count
;;   StoreRow = moves the cursor to row A, 0 to 15
;; Also: PDOWN (SOLSM78)
CursorDown = $C0CB

.endscope

.scope Display continued
.scope CursorDown

;; Keeps the row on the screen.
;; Also: CURSC (SOLSM78)
WrapRow = $C0CF

;; Stores the row.
;; Also: CUR (SOLSM78)
StoreRow = $C0D1

.endscope
.endscope

.scope Display continued

;; Clears the screen, and moves the cursor and the scrolling back to the start.
;; Also: PERSE (SOLSM78)
Clear = $C0D5

.endscope

.scope Display continued
.scope Clear

;; Blanks a character.
;; Also: ERAS1 (SOLSM78)
NextCharacter = $C0DB

.endscope
.endscope

.scope Display continued

;; Moves the cursor to the top left corner.
;; In: carry = set to reset the scrolling as well
;; Also: PHOME (SOLSM78)
Home = $C0E5

;; Makes a row of <ScreenMemory> the top of the screen.
;; In: A = the row, 0 to 15
;; Keeps: A, B, C, D, E, H, L
;; Also: ERAS3 (SOLSM78)
SetTopRow = $C0EE

;; Clears from the cursor to the end of its row. The cursor's place stays, but not its bit.
;; Out: A = 64, carry = clear
;; Also: CLINE (SOLSM78)
ClearToEnd = $C0F4

;; Clears a row from a column to its end.
;; In: A = the column, HL = its address in <ScreenMemory>
;; Out: A = 64, carry = clear
;; Keeps: B, C, D, E
;; Also: CLIN1 (SOLSM78)
ClearFrom = $C0FA

;; Moves the cursor up a row, from the top one to the bottom.
;; Also: PUP (SOLSM78)
CursorUp = $C104

;; Moves the cursor left a place, from the first column to the last of the same row.
;; Entry:
;;   StoreColumn = moves the cursor to column A, of which the low six bits count
;; Also: PLEFT (SOLSM78)
CursorLeft = $C10B

.endscope

.scope Display continued
.scope CursorLeft

;; Stores the column.
;; Also: PCUR (SOLSM78)
StoreColumn = $C10F

.endscope
.endscope

.scope Display continued

;; Moves the cursor right a place, from the last column to the first of the same row.
;; Also: PRIT (SOLSM78)
CursorRight = $C115

;; Finds the cursor's address in <ScreenMemory>.
;; Out: HL = the address, C = the cursor's column
;; Keeps: B, D, E
;; Also: VDADD (SOLSM78)
CursorAddress = $C11C

;; Finds the address in <ScreenMemory> of a column in the cursor's row.
;; In: C = the column, 0 to 63
;; Out: HL = the address
;; Keeps: B, C, D, E
;; Also: VDAD2 (SOLSM78)
CursorRowAddress = $C120

;; Finds the address in <ScreenMemory> of a row and column of the screen.
;; In: A = the row, 0 to 15 from the top, C = the column, 0 to 63
;; Out: HL = the address
;; Keeps: B, C, D, E
;; Also: VDAD (SOLSM78)
AddressOf = $C123

;; Clears the cursor's bit in the character under it.
;; Out: HL = the cursor's address, C = its column, carry = clear
;; Keeps: B, D, E
;; Also: CREM (SOLSM78)
HideCursor = $C136

;; Moves the cursor left a place and blanks the character there. From the first column it goes to the end of the same
;; row.
;; Also: PBACK (SOLSM78)
Backspace = $C13E

;; Clears the rest of the row, and moves the cursor to its start.
;; Also: PCR (SOLSM78)
CarriageReturn = $C147

;; Moves the cursor down a row, scrolling from the bottom one. The column stays.
;; Also: PLF (SOLSM78)
LineFeed = $C14D

;; Starts an escape sequence: the next character is its code.
;; Also: PESC (SOLSM78)
StartEscape = $C159

;; Takes the next character of an escape sequence, as part of <Print>.
;; In: B = the character
;; Also: ESCS (SOLSM78)
ContinueEscape = $C15F

;; Does what the next character of an escape sequence says.
;; In: B = the character, HL = the cursor's address
;; Also: ESCSP (SOLSM78)
TakeEscape = $C168

;; Moves the cursor to a column.
;; In: B = the column, of which the low six bits count
;; Also: SETX (SOLSM78)
SetColumn = $C188

;; Moves the cursor to a row.
;; In: B = the row, of which the low four bits count
;; Also: SETY (SOLSM78)
SetRow = $C18C

;; Takes the code of an escape sequence: does what codes 3 and 4 say, and keeps the others until their value comes.
;; In: B = the code, HL = the cursor's address
;; Entry:
;;   ReturnPair = returns BC to the program that called <Print>, and ends the sequence
;; Also: SECOND (SOLSM78)
TakeEscapeCode = $C190

.endscope

.scope Display continued
.scope TakeEscapeCode

;; Returns the cursor's address.
;; Also: ARET (SOLSM78)
ReturnAddress = $C19B

;; Puts BC in place of the BC that <Print> saved, under the return address.
;; Also: ARET1 (SOLSM78)
ReturnPair = $C19D

;; Stores the code, or 0 when the sequence is over.
;; Also: ARET2 (SOLSM78)
StoreState = $C1A2

.endscope
.endscope

.scope Display continued

;; Returns the cursor's column in B and its row in C, to the program that called <Print>.
;; Also: CURET (SOLSM78)
ReturnCursor = $C1A6

.endscope

;; The commands, and what they share.
.scope Commands

;; Starts SOLOS: clears its variables and the screen, and waits for a command.
;;
;; Only the first 256 bytes of its memory are cleared, which hold all the variables but the file buffers.
;; Also: STRTA (SOLSM78)
StartUp = $C1AF

.endscope

.scope Commands continued
.scope StartUp

;; Clears a byte.
;; Also: CLERA (SOLSM78)
NextByte = $C1B4

.endscope
.endscope

.scope Commands continued

;; Stops the recorders, goes back to the keyboard and the display, and waits for a command.
;; Also: COMN1 (SOLSM78)
Reset = $C1C0

;; Reads a command and runs it, forever.
;;
;; The line is read on the display, whatever <OutputPort> is, but the command prints on that port. The stack starts over
;; each time, so a program may leave anything on it.
;; Also: COMND (SOLSM78)
NextCommand = $C1C9

;; Reads a line on the screen, where it stays: returns when the user ends it with Return, which clears the rest of
;; the row, or with a line feed, which leaves it. MODE starts over with a new prompt.
;; Entry:
;;   Echo = prints the character in B first
;; Also: GCLIN (SOLSM78)
ReadLine = $C1E4

.endscope

.scope Commands continued
.scope ReadLine

;; Prints the character, which may be one that moves the cursor.
;; Also: CONT (SOLSM78)
Echo = $C1FF

.endscope
.endscope

.scope Commands continued

;; Runs the command on the cursor's row.
;;
;; The command starts with HL the start of the ROM, L in A too, and DE the address of its name on the screen. Its return
;; comes back to <NextCommand>.
;; Also: COPRC (SOLSM78)
RunLine = $C205

;; Runs the command a search found, or shows the error when it found none.
;;
;; The HL for the command is on the stack.
;; In: zero = set when none was found, DE = the second letter of the entry, HL = the command's name on the screen
;; Also: DISP0 (SOLSM78)
RunFound = $C222

;; Jumps to the routine whose address is in memory, taking its HL from the stack.
;; In: HL = where the address is
;; Also: DISPT (SOLSM78)
JumpThrough = $C227

.endscope

.scope Commands continued
.scope JumpThrough

;; Jumps to HL, and gives the routine its HL, with L in A too.
;; Also: DISP1 (SOLSM78)
Jump = $C22B

.endscope
.endscope

.scope Commands continued

;; Finds a command in <CustomCommands>.
;; In: HL = the command's name
;; Out: zero = set when it isn't there, DE = as from <Find>
;; Keeps: B, C, H, L
;; Also: FDCOU (SOLSM78)
FindCustom = $C22E

;; Finds two letters in a table of commands, which a 0 ends.
;;
;; A user's command of one letter has a 0 for its second, which is then in A when it matches: so zero is set, as if it
;; weren't there, but DE is the entry's second byte.
;; In: HL = the letters, DE = the table
;; Out: zero = set when they aren't there, DE = the second letter of the entry, or the table's end
;; Keeps: B, C, H, L
;; Also: FDCOM (SOLSM78)
Find = $C231

.endscope

.scope Commands continued
.scope Find

;; Goes on to the next entry.
;; Also: NCOM (SOLSM78)
NextEntry = $C243

.endscope
.endscope

.scope Commands continued

;; SOLOS's commands.
;; Also: COMTAB (SOLSM78)
Table = $C24A

.endscope

.scope Display continued

;; The control characters the display acts on, and what each does. The others are put on the screen,
;; but for a null and a delete, which do nothing.
;; Also: TBL (SOLSM78)
Controls = $C273

.endscope


;; The output driver of each pseudo port.
;; Also: OTAB (SOLSM78)
OutputDrivers = $C292

;; The input driver of each pseudo port.
;; Also: ITAB (SOLSM78)
InputDrivers = $C29A

.scope Commands continued

;; What the SET command sets, by the first two letters: TAPE, S=, I=, O=, N=, CIN, COUT, XEQ, `TYPE` and CRC.
;; Also: SETAB (SOLSM78)
Settings = $C2A2

.endscope


;; Runs the user's input routine, <UserInputDriver>: pseudo port 3's input. Without one, returns to SOLOS's commands.
;; Out: A = the character, zero = set when there is none
;; Also: ERRIT (SOLSM78)
UserIn = $C2CB

;; Runs the user's output routine, <UserOutputDriver>: pseudo port 3's output. Without one, returns to SOLOS's commands.
;; In: B = the character
;; Entry:
;;   Run = runs the routine at HL, whose HL is on the stack
;; Also: ERROT (SOLSM78)
UserOut = $C2D2

.scope UserOut

;; Runs the routine at HL, unless that is 0.
;; Also: ERRO1 (SOLSM78)
Run = $C2D6

.endscope


;; Takes the byte waiting at the parallel port, if any: pseudo port 2's input.
;; Out: A = the byte, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: PASTAT (SOLSM78)
ParallelIn = $C2DD

;; Sends a byte to the parallel port once its device can take one: pseudo port 2's output.
;; In: B = the byte
;; Keeps: B, C, D, E, H, L
;; Also: PROUT (SOLSM78)
ParallelOut = $C2E6

.scope Commands continued

;; Starts a new line with the prompt, `>`.
;; Also: PROMPT (SOLSM78)
Prompt = $C2F1

;; Prints a line feed, a carriage return and <NullCount> nulls. A count over 128 sends none.
;; Also: CRLF (SOLSM78)
NewLine = $C2F9

.endscope

.scope Commands continued
.scope NewLine

;; Prints a null, until the count is past 0.
;; Also: NULOT (SOLSM78)
NextNull = $C307

.endscope
.endscope

.scope Commands continued

;; Reads a command's next parameter, a hexadecimal number that may be left out.
;; In: DE = the parameter before it
;; Out: HL = the number, or as it was when there is none, A = the number's low byte, or 1 (<DEFAULT_NUMBER>)
;; Also: PSCAN (SOLSM78)
OptionalNumber = $C310

;; Finds the next parameter of a command: goes past the rest of this one, to the first blank or just past the first
;; equal sign within 12 characters, then past the blanks.
;; In: DE = this parameter
;; Out: DE = the next one, A = its first character, zero = set when there is none
;; Keeps: B, H, L
;; Also: SBLK (SOLSM78)
NextWord = $C31B

.endscope

.scope Commands continued
.scope NextWord

;; Looks at the next character.
;; Also: SBLK1 (SOLSM78)
NextCharacter = $C31D

.endscope
.endscope

.scope Commands continued

;; Finds the first character that isn't a blank, within 10.
;; In: DE = where to look
;; Out: DE = the character's address, A = the character, zero = set when all were blanks
;; Keeps: B, H, L
;; Entry:
;;   NextCharacter = looks at C characters
;; Also: SCHR (SOLSM78)
SkipBlanks = $C32E

.endscope

.scope Commands continued
.scope SkipBlanks

;; Looks at the next character.
;; Also: SCHR1 (SOLSM78)
NextCharacter = $C330

.endscope
.endscope

.scope Commands continued

;; Reads a command's next parameter, a hexadecimal number that must be there: without it the command ends with an error.
;; In: DE = the parameter before it
;; Out: HL = the number, DE = the character that ended it, A = that character
;; Also: SCONV (SOLSM78)
RequiredNumber = $C33A

;; Reads a hexadecimal number, which a blank, a slash or a colon ends. Of a long one, the last four digits count.
;; Anything else ends the command with an error, but for the characters from `;` to `@`, which count as 4 to 9.
;; In: DE = the number's first digit
;; Out: HL = the number, DE = the character that ended it, A = that character
;; Keeps: B, C
;; Also: SHEX (SOLSM78)
ParseNumber = $C340

.endscope

.scope Commands continued
.scope ParseNumber

;; Looks at the next character.
;; Also: SHE1 (SOLSM78)
NextCharacter = $C343

;; Adds a digit to the number.
;; Also: HCONV (SOLSM78)
AddDigit = $C34D

.endscope
.endscope

.scope Commands continued

;; Turns a hexadecimal digit into its value.
;; In: A = the character
;; Out: A = the value, carry = clear when it is no digit
;; Keeps: B, C, D, E, H, L
;; Also: HCOV1 (SOLSM78)
DigitValue = $C35D

;; TERM (portin (portout)): turns the Sol into a terminal, until MODE is pressed.
;;
;; Keys go to one pseudo port and what comes from the other goes to the display; both are the serial port when they are
;; left out. The cursor's keys act on the screen here and aren't sent.
;; Also: TERM (SOLSM78)
Terminal = $C367

.endscope

.scope Commands continued
.scope Terminal

;; Takes a key, if there is one.
;; Also: TERM1 (SOLSM78)
NextKey = $C373

;; Sends the key.
;; Also: TOUT (SOLSM78)
Send = $C388

;; Takes a character that has arrived, if there is one. Nulls are dropped.
;; Also: TIN (SOLSM78)
Receive = $C38B

;; Sends the character to the display.
;; Also: TERM2 (SOLSM78)
Show = $C3B9

.endscope
.endscope

.scope Commands continued

;; DUMP addr1 (addr2): prints memory in hexadecimal, 16 bytes to a line after their address. Without addr2 it prints one
;; byte.
;; Also: DUMP (SOLSM78)
Dump = $C3BF

.endscope

.scope Commands continued
.scope Dump

;; Starts a line. HL is the address, and DE the last one.
;; Also: DLOOP (SOLSM78)
NextLine = $C3C8

;; Prints a byte. <PrintByte> uses C, which counts the bytes left in the line.
;; Also: DLP1 (SOLSM78)
NextByte = $C3D3

.endscope
.endscope

.scope Commands continued

;; Prints HL as four hexadecimal digits and a blank.
;; In: HL = the number
;; Keeps: D, E, H, L
;; Also: ADOUT (SOLSM78)
PrintWord = $C3E8

;; Prints a byte as two hexadecimal digits and a blank, letting the user stop or pause before the blank.
;;
;; MODE returns to <NextCommand>, without the stop of the recorders that <Reset> makes, and a space waits for another
;; key, which may be any, MODE included.
;; In: A = the byte
;; Keeps: D, E, H, L
;; Also: HBOUT (SOLSM78)
PrintByte = $C3ED

.endscope

.scope Commands continued
.scope PrintByte

;; Waits for any key.
;; Also: WTLP1 (SOLSM78)
Paused = $C400

.endscope
.endscope

.scope Commands continued

;; Prints a blank.
;; Also: BOUT (SOLSM78)
PrintBlank = $C406

;; Prints a byte as two hexadecimal digits.
;; In: A = the byte
;; Keeps: D, E, H, L
;; Also: HEOUT (SOLSM78)
PrintDigits = $C40B

;; Prints the low four bits of a byte as a hexadecimal digit.
;; In: A = the byte
;; Keeps: D, E, H, L
;; Also: HEOU1 (SOLSM78)
PrintDigit = $C414

;; Prints the character in A.
;; In: A = the character
;; Keeps: D, E, H, L
;; Also: OUTH (SOLSM78)
PrintCharacter = $C41F

;; ENTR addr: stores the numbers the user types from an address on, until a `/`.
;;
;; Each line, after a `:`, has numbers with up to two blanks between them; of each its low byte is stored. A number with
;; a colon after it is a new address.
;; Also: ENTER (SOLSM78)
Enter = $C423

.endscope

.scope Commands continued
.scope Enter

;; Reads a line, which starts in column 1 after the colon.
;; Also: ENLOP (SOLSM78)
NextLine = $C42B

;; Takes the next number. Three blanks end the line.
;; Also: ENLO1 (SOLSM78)
NextNumber = $C43C

;; Puts the number in place of the address.
;; Also: ENLO3 (SOLSM78)
NewAddress = $C459

.endscope
.endscope

.scope Commands continued

;; EXEC addr: runs the program at an address. A return from it comes back to SOLOS's commands.
;; Also: EXEC (SOLSM78)
Execute = $C45E

;; Runs a program, passing it the start of the ROM, and so of the entry points, in HL.
;; In: HL = the program's address
;; Also: EXEC1 (SOLSM78)
Run = $C461

;; Reads a file's name from a command into <FileHeader>, and the recorder after it into <TapeUnit>.
;; In: DE = the parameter before it
;; Also: NAMES (SOLSM78)
ReadFileName = $C466

;; Reads a file's name from a command into a header, and the recorder after it into <TapeUnit>.
;;
;; The name is up to five characters, padded with zeros; it is all zeros when it is left out. A slash after it comes
;; before the recorder, 1 or 2; without one it is 1. A longer name ends the command with an error.
;; In: DE = the parameter before it, HL = the `TapeHeader`
;; Out: DE = the character after the name, or the recorder's number, A = the recorder's motor, as in <TapeUnit>
;; Also: NAME (SOLSM78)
ReadName = $C469

.endscope

.scope Commands continued
.scope ReadName

;; Copies a character.
;; Also: NAME1 (SOLSM78)
NextCharacter = $C46E

.endscope
.endscope

.scope Commands continued

;; Ends a command with an error: puts a question mark on the screen where the command went wrong.
;; In: DE = the character's address in <ScreenMemory>
;; Also: ERR1 (SOLSM78)
ShowError = $C480

;; Ends a command with an error, as <ShowError> does.
;; In: HL = the character's address in <ScreenMemory>
;; Also: ERR2 (SOLSM78)
ShowErrorAt = $C481

;; Pads the name that <ReadName> copied, and reads the recorder's number.
;; In: A = the character that ended the name, DE = its address, HL = where the padding goes, B = how much there is
;; Out: DE = that character, or the recorder's number, A = the recorder's motor, as in <TapeUnit>
;; Also: NFIL (SOLSM78)
Pad = $C486

.endscope

.scope Commands continued
.scope Pad

;; Turns the number into the recorder's motor bit: an odd number is recorder 1, an even one 2.
;; Also: DEFLT (SOLSM78)
ToMotor = $C49A

;; Stores it.
;; Also: STUNT (SOLSM78)
Store = $C4A2

.endscope
.endscope

.scope Commands continued

;; XEQ (name(/unit) (addr)): loads a program from a tape, as <Get> does, and runs it at the start address in its header.
;;
;; This byte is the opcode of `mvi a`, which takes <Get>'s first instruction, `xra a`, as its value, $AF: so A, which
;; says whether to run the program, isn't 0.
;; Also: TXEQ (SOLSM78)
GetAndRun = $C4A6

;; GET (name(/unit) (addr)): loads a file from a tape, and prints its header. Without a name it loads the first one, and
;; without an address it loads it where its header says.
;; Also: TLOAD (SOLSM78)
Get = $C4A7

.endscope

.scope Commands continued
.scope Get

;; Finds the file. The header to look for is <WantedHeader>, or <FileHeader> without a name: the tape's headers are
;; read into that one, so the first of them matches itself.
;; Also: TLOA2 (SOLSM78)
Load = $C4B5

;; Reads the file.
;; Also: TLOA3 (SOLSM78)
Named = $C4C1

.endscope
.endscope

.scope Commands continued

;; SAVE name(/unit) addr1 addr2 (addr3): saves memory from addr1 to addr2 as a file on a tape. Its header says to load
;; it at addr1, or at addr3 if that is there. The type and start address are what the SET command, or the last header
;; read, left in <FileHeader>.
;; Also: TSAVE (SOLSM78)
Save = $C4E6

;; Prints ERROR and the last header read from the tape, and returns to SOLOS's commands.
;; Also: TAERR (SOLSM78)
TapeError = $C514

;; What <TapeError> prints.
;; Also: ERRM (SOLSM78)
ErrorText = $C525

;; CATALOG (/unit): prints the header of each block on a tape, until MODE is pressed. Once ten
;; zeros are read, an error in the rest of them, in the 1 after them or in the header's 16 bytes ends it too.
;; Also: TLIST (SOLSM78)
Catalog = $C52B

.endscope

.scope Commands continued
.scope Catalog

;; Starts the recorder.
;; Also: LLIST (SOLSM78)
StartTape = $C531

;; Prints the next header whose checksum is right or ignored.
;; Also: LIST1 (SOLSM78)
NextHeader = $C539

.endscope
.endscope

.scope Commands continued

;; Puts the recorder and speed the commands use together, for <TapeControl>.
;; Out: A = the recorder's motor and the speed
;; Keeps: B, C, D, E
;; Also: ALOAD (SOLSM78)
TapeSettings = $C548

;; Prints the name, type, load address and size in <FileHeader>, and starts a new line.
;; Also: NAOUT (SOLSM78)
PrintHeader = $C550

;; Prints characters from memory, with a blank for each 0.
;; In: HL = the characters, D = how many
;; Keeps: E
;; Also: NLOOP (SOLSM78)
PrintText = $C56A

.endscope

.scope Commands continued
.scope PrintText

;; Prints a character.
;; Also: CHRLI (SOLSM78)
Print = $C571

.endscope
.endscope

.scope Commands continued

;; SET name value: changes one of the <Settings>. Its routine gets the value in HL, and its low byte in A.
;; Also: SET (SOLSM78)
Set = $C57A

;; SET TAPE: sets the tape's speed, 0 for 1200 baud and anything else for 300.
;; In: A = the value
;; Also: TASPD (SOLSM78)
SetTapeSpeed = $C58E

.endscope

.scope Commands continued
.scope SetTapeSpeed

;; Stores the speed.
;; Also: SETSP (SOLSM78)
Store = $C594

.endscope
.endscope

.scope Display continued

;; Sets <DisplaySpeed>: escape sequence 8.
;; In: B = the speed
;; Also: STSPD (SOLSM78)
SetSpeed = $C598

.endscope

.scope Commands continued

;; SET S=: sets the display's speed.
;; In: A = the speed, from 0, the fastest, to 255
;; Also: DISPD (SOLSM78)
SetDisplaySpeed = $C599

;; SET I=: sets the pseudo port to read.
;; In: A = the pseudo port
;; Also: SETIN (SOLSM78)
SetInput = $C59D

;; SET O=: sets the pseudo port to print on.
;; In: A = the pseudo port
;; Also: SETOT (SOLSM78)
SetOutput = $C5A1

;; SET CIN: sets the user's input routine.
;; In: HL = its address
;; Also: SETCI (SOLSM78)
SetUserInput = $C5A5

;; SET COUT: sets the user's output routine.
;; In: HL = its address
;; Also: SETCO (SOLSM78)
SetUserOutput = $C5A9

;; SET `TYPE`: sets the type of the next file to save.
;; In: A = the type
;; Also: SETTY (SOLSM78)
SetFileType = $C5AD

;; SET XEQ: sets the start address of the next file to save.
;; In: HL = the address
;; Also: SETXQ (SOLSM78)
SetFileStart = $C5B1

;; SET N=: sets how many nulls follow each new line.
;; In: A = the count
;; Also: SETNU (SOLSM78)
SetNulls = $C5B5

;; SET CRC: sets whether tape data with a wrong checksum is accepted.
;; In: A = $FF to accept it, or anything else to reject it
;; Also: SETCR (SOLSM78)
SetChecksums = $C5B9

;; CUST name (addr): adds a command to <CustomCommands>, or removes it when it is there already. Without an address the
;; command does nothing but return to SOLOS's commands.
;;
;; Removing one ends the table at its entry, so those after it go too, until another command takes that entry.
;; A name of one letter that is there isn't found (<Find>), and the new entry is written over the old one, a byte in.
;; Nothing stops a seventh command, which would overwrite the variables after the table.
;; Also: CUSET (SOLSM78)
Custom = $C5BD

.endscope

.scope Commands continued
.scope Custom

;; Stores the entry.
;; Also: CUSE2 (SOLSM78)
Store = $C5D3

.endscope
.endscope

;; Reading and writing tape files a byte at a time.
.scope Files

;; Opens a file. Whether it is for reading or writing depends on the first byte read or written.
;;
;; The header must stay where it is until the file is closed, and SOLOS changes its size and address.
;;
;; A file that is open already is meant to be an error, but this loses the return address: <FailDropTwo> takes two
;; pairs off the stack, and only the header is there. It returns, with carry set, to what is below on the program's
;; stack.
;; In: A = the file, 1 or 2, HL = the address of its `TapeHeader`
;; Out: carry = clear
;; Also: BOPEN (SOLSM78)
Open = $C5E0

.endscope

.scope Files continued
.scope Open

;; Stores the header's and the buffer's addresses.
;; Also: UBUF (SOLSM78)
StoreAddresses = $C5F5

.endscope
.endscope

.scope Files continued

;; Returns an error to the program, first dropping two pairs from the stack.
;; Out: A = 0, carry = set
;; Entry:
;;   DropOne = drops one pair
;;   DropNone = drops none
;; Also: TERE2 (SOLSM78)
FailDropTwo = $C5FA

.endscope

.scope Files continued
.scope FailDropTwo

;; Drops one pair.
;; Also: TERE1 (SOLSM78)
DropOne = $C5FB

;; Drops none.
;; Also: TERE0 (SOLSM78)
DropNone = $C5FC

.endscope
.endscope

.scope Files continued

;; Returns the end of the file to the program, first dropping a pair from the stack.
;; In: A = 0
;; Out: A = $FF, carry = set, negative = set
;; Also: EOFER (SOLSM78)
EndOfFile = $C5FF

;; Closes a file. One that isn't being read is taken to be written, even if nothing was: what is left in its buffer is
;; written as a last, shorter block, and then a block of size 0 for the end.
;; In: A = the file, 1 or 2
;; Out: carry = set when the file is not open
;; Also: PCLOS (SOLSM78)
Close = $C603

.endscope

.scope Files continued
.scope Close

;; Writes the block of size 0.
;; Also: EOFW (SOLSM78)
WriteEnd = $C62B

.endscope
.endscope

.scope Files continued

;; Finds a file's `FileControl`, and makes its recorder the one in use.
;; In: A = the file, 1 or 2
;; Out: HL = the `FileControl`, A = its access, zero = set when the file is not open, carry = set
;; Keeps: B, C, D, E
;; Also: LFCB (SOLSM78)
SelectFile = $C633

.endscope

.scope Files continued
.scope SelectFile

;; Gets the access.
;; Also: LFCB1 (SOLSM78)
Found = $C642

.endscope
.endscope

.scope Files continued

;; Reads the next byte of a file, and a block from the tape when its buffer is empty.
;;
;; SOLOS doesn't check a block's size: one over 256 bytes, such as a file from the SAVE command, runs past the buffer.
;; In: A = the file, 1 or 2
;; Out: A = the byte, carry = set on an error (the file isn't open or is being written, the tape can't be read, or MODE
;;   was pressed) or at the end of the file, negative = set with carry at the end
;; Also: RTBYT (SOLSM78)
ReadByte = $C646

.endscope

.scope Files continued
.scope ReadByte

;; Reads a block into the buffer. HL is the address of REMAINING, and DE of the buffer.
;; Also: RDNBLK (SOLSM78)
NextBlock = $C65C

;; Takes a byte. A is how many are left, HL the address of REMAINING, and DE the buffer.
;; Also: GTBYT (SOLSM78)
TakeByte = $C675

;; Gets the byte.
;; Also: RT1 (SOLSM78)
SamePage = $C680

.endscope
.endscope

.scope Files continued

;; Writes the next byte of a file into its buffer, and the buffer to the tape when it is full.
;; In: A = the file, 1 or 2, B = the byte
;; Out: carry = set when the file isn't open or is being read
;; Also: WTBYT (SOLSM78)
WriteByte = $C683

.endscope

.scope Files continued
.scope WriteByte

;; Stores the byte.
;; Also: WT1 (SOLSM78)
SamePage = $C69B

.endscope
.endscope

.scope Files continued

;; Puts the buffer's address, and a size of 256, in a file's header.
;; In: HL = the address of the file's <FileControl::POSITION>
;; Out: HL = the header's address, DE = the buffer's
;; Keeps: A
;; Also: PHEAD (SOLSM78)
PrepareHeader = $C6A6

;; Stores BC and then DE in the four bytes after HL.
;; In: HL = the byte before them, BC = the first pair, DE = the second
;; Out: HL = the last of them
;; Keeps: A, B, C, D, E
;; Also: PSTOR (SOLSM78)
StorePairs = $C6B6

;; Loads BC and then DE from the four bytes after HL: from a <FileControl::POSITION>, the header's and the buffer's
;; addresses.
;; In: HL = the byte before them
;; Out: BC = the first pair, DE = the second, HL = the last of the bytes
;; Keeps: A
;; Also: PLOAD (SOLSM78)
LoadPairs = $C6BF

.endscope

;; Reading and writing tape blocks.
.scope Tape

;; Reads a block for a file: <ReadBlock>, from the recorder <TapeUnit> names, at <TapeSpeed>.
;; In: HL = the address of a `TapeHeader` with the name, DE = where to put the data
;; Out: DE = the block's size, or as it was when no block was found, carry = set on an error or when MODE was pressed
;; Also: RFBLK (SOLSM78)
ReadFileBlock = $C6C8

;; Finds a block on a tape by the name in a header, and reads it into memory. The header on the tape is left in
;; <FileHeader>, and the recorders stopped.
;; In: A = the recorder's motor and the speed, for <TapeControl>, HL = the address of a `TapeHeader` with the name, DE =
;;   where to put the data, or 0 for the address in the tape's header
;; Out: DE = the block's size, or as it was when no block was found, carry = set on an error or when MODE was pressed
;; Also: RTAPE (SOLSM78)
ReadBlock = $C6CB

.endscope

.scope Tape continued
.scope ReadBlock

;; Reads headers until one has a good checksum and the name.
;; Also: PTAP1 (SOLSM78)
NextHeader = $C6D3

;; Reads DE bytes to HL, keeping the size to return.
;; Also: RTAP (SOLSM78)
ReadData = $C6F6

;; Reads the next run of bytes.
;; Also: RTAP2 (SOLSM78)
NextRun = $C6F7

;; Stops the recorders and returns an error.
;; Also: TERR (SOLSM78)
Fail = $C706

.endscope
.endscope

.scope Tape continued

;; Stops the recorders a second or so after the last byte written, so that it reaches the tape.
;;
;; The DE to return is on the stack, above the return address.
;; Out: DE = that pair, carry = clear
;; Entry:
;;   Now = stops them at once
;;   Store = writes A, which is 0, to <TapeControl>, and returns carry as it is
;; Also: TOFF (SOLSM78)
Stop = $C70B

.endscope

.scope Tape continued
.scope Stop

;; Clears carry.
;; Also: RTOFF (SOLSM78)
Now = $C710

;; Stops the recorders.
;; Also: RTOF1 (SOLSM78)
Store = $C711

.endscope
.endscope

.scope Tape continued

;; Takes the next run of bytes, up to 256, from the count of those left.
;; In: DE = the count
;; Out: B = the run's length, 0 for 256, DE = what is left after it, zero = set when there was nothing left
;; Keeps: C, H, L
;; Also: DCRCT (SOLSM78)
NextRunLength = $C715

.endscope

.scope Tape continued
.scope NextRunLength

;; Takes 256 from the count.
;; Also: DCRC2 (SOLSM78)
FullRun = $C720

.endscope
.endscope

.scope Tape continued

;; Reads the next header from the tape into <FileHeader>. It comes after at least ten zeros and a 1. As in
;; <ReadChecked>, carry says nothing about the checksum's own byte.
;; Out: carry = set on an error or when MODE was pressed, zero = set when the checksum is right or ignored
;; Also: RHEAD (SOLSM78)
ReadHeader = $C723

.endscope

.scope Tape continued
.scope ReadHeader

;; Waits for ten zeros in a row.
;; Also: RHEA1 (SOLSM78)
NextZero = $C725

;; Goes past the rest of the zeros, to the 1.
;; Also: SOHL (SOLSM78)
FindStart = $C733

.endscope
.endscope

.scope Tape continued

;; Reads bytes from the tape, and their checksum.
;;
;; An error in the checksum's own byte is lost, and so is MODE pressed while waiting for it, which counts as a checksum
;; of 0: comparing the checksums clears carry.
;; In: HL = where to put them, B = how many, 0 for 256
;; Out: HL = the address after them, carry = set on an error or when MODE was pressed, zero = set when the checksum is
;;   right or ignored
;; Keeps: D, E
;; Also: RHED1 (SOLSM78)
ReadChecked = $C744

.endscope

.scope Tape continued
.scope ReadChecked

;; Reads a byte.
;; Also: RHED2 (SOLSM78)
NextByte = $C746

.endscope
.endscope

.scope Tape continued

;; Waits for a byte from the tape, or until MODE is pressed.
;; Out: carry = set when MODE was pressed
;; Keeps: B, C, D, E, H, L
;; Also: STAT (SOLSM78)
WaitForByte = $C75D

;; Reads a byte from the tape.
;; Out: A = the byte, carry = set on an error in it or when MODE was pressed
;; Keeps: B, C, D, E, H, L
;; Also: TAPIN (SOLSM78)
ReadByte = $C76F

.endscope

.scope Tape continued
.scope ReadByte

;; Takes the byte, and what the hardware says about it.
;; Also: TREDY (SOLSM78)
Take = $C773

.endscope
.endscope

.scope Tape continued

;; Writes a block for a file: <WriteBlock>, to the recorder <TapeUnit> names, at <TapeSpeed>.
;; In: HL = the address of the `TapeHeader`
;; Out: carry = clear
;; Also: WFBLK (SOLSM78)
WriteFileBlock = $C77C

;; Writes a header and the memory it describes to a tape, and stops the recorders.
;; In: A = the recorder's motor and the speed, for <TapeControl>, HL = the address of the `TapeHeader`
;; Out: carry = clear
;; Also: WTAPE (SOLSM78)
WriteBlock = $C77F

;; Writes a block's data to the tape after its header, and stops the recorders.
;; In: HL = the data's address, DE = its size
;; Out: carry = clear
;; Also: WRLO1 (SOLSM78)
WriteData = $C790

.endscope

.scope Tape continued
.scope WriteData

;; Writes the next run of bytes.
;; Also: WTAP2 (SOLSM78)
NextRun = $C791

.endscope
.endscope

.scope Tape continued

;; Writes a byte to the tape, once the last one has gone, and adds it to the checksum.
;; In: A = the byte, C = the checksum
;; Out: A = the new checksum, C = the new checksum
;; Keeps: B, D, E, H, L
;; Also: WRTAP (SOLSM78)
WriteByte = $C79D

.endscope

.scope Tape continued
.scope WriteByte

;; Waits until the tape can take a byte.
;; Also: WRWAT (SOLSM78)
Wait = $C79E

.endscope
.endscope

.scope Tape continued

;; Adds a byte to a checksum: the new one is the complement of the byte less the old one.
;; In: A = the byte, C = the checksum
;; Out: A = the new checksum, C = the new checksum
;; Keeps: B, D, E, H, L
;; Also: DOCRC (SOLSM78)
AddToChecksum = $C7A8

;; Starts a recorder, and writes a header: 50 zeros, a 1, the header and its checksum.
;; In: A = the recorder's motor and the speed, for <TapeControl>, HL = the address of the `TapeHeader`
;; Also: WHEAD (SOLSM78)
WriteHeader = $C7AF

.endscope

.scope Tape continued
.scope WriteHeader

;; Writes a zero.
;; Also: NULOP (SOLSM78)
NextZero = $C7B4

.endscope
.endscope

.scope Tape continued

;; Writes bytes to the tape, and their checksum.
;; In: HL = the bytes, B = how many, 0 for 256
;; Out: HL = the address after them
;; Keeps: D, E
;; Also: WTBL (SOLSM78)
WriteChecked = $C7C3

.endscope

.scope Tape continued
.scope WriteChecked

;; Writes a byte.
;; Also: WLOOP (SOLSM78)
NextByte = $C7C5

.endscope
.endscope

.scope Tape continued

;; Compares the names in two headers.
;; In: DE = one header, HL = the other
;; Out: zero = set when they are the same
;; Keeps: C
;; Also: DHCMP (SOLSM78)
CompareNames = $C7D2

.endscope

.scope Tape continued
.scope CompareNames

;; Compares a character.
;; Also: DHLOP (SOLSM78)
NextCharacter = $C7D4

.endscope
.endscope

.scope Tape continued

;; Puts the recorder and speed for files together, for <TapeControl>.
;; Out: A = the recorder's motor and the speed
;; Keeps: B, C, D, E, H, L
;; Also: GTUNT (SOLSM78)
FileSettings = $C7DE

.endscope

.scope Tape continued
.scope FileSettings

;; Adds recorder 2's motor bit, which makes recorder 1's when it is the second time.
;; Also: GTUN2 (SOLSM78)
Recorder2 = $C7EA

.endscope
.endscope

.scope Tape continued

;; Starts a recorder to write, and waits a little longer than to read, so that a read finds the start of the block.
;; In: A = the recorder's motor and the speed, for <TapeControl>
;; Keeps: C, H, L
;; Also: WTON (SOLSM78)
StartForWriting = $C7ED

;; Starts a recorder, and waits for its tape to reach its speed.
;; In: A = the recorder's motor and the speed, for <TapeControl>, B = how long to wait, as in <Delay>
;; Keeps: C, H, L
;; Also: TON (SOLSM78)
StartMotor = $C7EF

;; Waits for about a second for each count in B: 0.96 seconds at the Sol's standard 2.045 MHz, with the wait state the
;; Sol adds to each access to this ROM.
;; In: B = the count
;; Keeps: C, H, L
;; Also: DELAY (SOLSM78)
Delay = $C7F1

.endscope

.scope Tape continued
.scope Delay

;; Counts DE down through all its values, 24 cycles for each and 6 wait states.
;; Also: DLOP1 (SOLSM78)
Count = $C7F4

.endscope
.endscope


;; SOLOS's memory, the Sol's 1K of system RAM after the ROM. A restart clears its first 256 bytes.
;; Also: SYSRAM (SOLSM78)
SystemRam = $C800

;; The user's input routine for pseudo port 3, or 0 for none. SET CI sets it.
;; Also: UIPRT (SOLSM78)
UserInputDriver = $C800

;; The user's output routine for pseudo port 3, or 0 for none. SET CO sets it.
;; Also: UOPRT (SOLSM78)
UserOutputDriver = $C802

;; CUTER's default pseudo ports, two bytes that SOLOS doesn't use.
;; Also: DFLTS (SOLSM78)
DefaultPorts = $C804

;; The pseudo port <CharacterIn> reads.
;; Also: IPORT (SOLSM78)
InputPort = $C806

;; The pseudo port <CharacterOut> prints on.
;; Also: OPORT (SOLSM78)
OutputPort = $C807

;; The cursor's column, 0 to 63.
;; Also: NCHAR (SOLSM78)
CursorColumn = $C808

;; The cursor's row on the screen, 0 to 15 from the top.
;; Also: LINE (SOLSM78)
CursorRow = $C809

;; The row of <ScreenMemory> at the top of the screen, 0 to 15: scrolling moves this rather than the characters.
;; Also: BOT (SOLSM78)
TopRow = $C80A

;; How long the display waits after each character, from 0, the fastest, to 255.
;; Also: SPEED (SOLSM78)
DisplaySpeed = $C80B

;; Where the display is in an escape sequence: 0 outside one, <ESCAPE_STARTED> after the ESC, and then the sequence's
;; code while it waits for its value.
;; Also: ESCFL (SOLSM78)
EscapeState = $C80C

;; The tape's speed for the commands and for files: 0 for 1200 baud, or <SLOW_TAPE>.
;; Also: TSPD (SOLSM78)
TapeSpeed = $C80D

;; Two bytes that only CUTER uses.
;; Also: INPTR (SOLSM78)
CuterInputPointer = $C80E

;; How many nulls follow each new line, for a printer that is slow to return its carriage.
;; Also: NUCNT (SOLSM78)
NullCount = $C810

;; $FF to accept tape data whose checksum is wrong. Any other value rejects it.
;; Also: IGNCR (SOLSM78)
IgnoreChecksums = $C811

;; The `TapeHeader` last read from a tape, or the one the commands write.
;; Also: THEAD (SOLSM78)
FileHeader = $C81C

;; The type in <FileHeader>.
;; Also: HTYPE (SOLSM78)
FileType = $C822

;; The size in <FileHeader>.
;; Also: BLOCK (SOLSM78)
FileSize = $C823

;; The load address in <FileHeader>.
;; Also: LOADR (SOLSM78)
FileAddress = $C825

;; The start address in <FileHeader>.
;; Also: XEQAD (SOLSM78)
FileStart = $C827

;; The spare bytes in <FileHeader>.
;; Also: HSPR (SOLSM78)
FileSpare = $C829

;; The `TapeHeader` with the name that GET and XEQ look for.
;; Also: DHEAD (SOLSM78)
WantedHeader = $C82C

;; The user's own commands, which the CUST command adds, in the form of <Commands::Table>.
;;
;; There is no byte for the table's end after a sixth command: the byte there is <TapeUnit>.
;; Also: CUTAB (SOLSM78)
CustomCommands = $C83C

;; The recorder in use. The tape commands keep its motor here, <TAPE_1> or <TAPE_2>, and files keep 0 for file 1 or 1
;; for file 2.
;; Also: FNUMF (SOLSM78)
TapeUnit = $C854

;; File 1's `FileControl`.
;; Also: FCBAS (SOLSM78)
File1Control = $C855

;; File 2's `FileControl`.
;; Also: FCBA2 (SOLSM78)
File2Control = $C85C

;; File 1's buffer of 256 bytes, and then file 2's.
;; Also: FBUF1 (SOLSM78)
FileBuffers = $C863

;; Where the memory SOLOS doesn't use starts, after 81 bytes that only CUTER uses. The stack comes down toward it.
;; Also: USARE (SOLSM78)
UserArea = $CAB4

;; Where the stack starts, growing down through what the rest leaves of the system RAM. The byte itself is never used.
;; Also: SYSTP (SOLSM78)
StackTop = $CBFF

;; The display's 1K of RAM: 16 rows of 64 characters. A character's bit 7 shows it as the cursor.
;; Also: VDMEM (SOLSM78)
ScreenMemory = $CC00

