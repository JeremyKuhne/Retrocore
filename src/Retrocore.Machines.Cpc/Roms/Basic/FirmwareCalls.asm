; retrocore: style=strict

; The addresses of the routines of the firmware that BASIC calls, by the packs and names of our source of the firmware.
; Most are entries of the firmware jump block. Those of the line editor and the arithmetic moved between the models.

;; The entry of the line editor, which the arithmetic follows. Later models have more entries before it.
.if MODEL = 464
LINE_EDITOR = $BD3A
.elseif MODEL = 664
LINE_EDITOR = $BD5B
.else
LINE_EDITOR = $BD5E
.endif

;; Events, timers and ROMs.
.scope Kernel

;; Tests whether a synchronous event waits that has a higher priority than the one that runs.
;; Also: KL_POLL_SYNCHRONOUS (SOFT968)
PollSynchronous = $B921

;; Lets all the background ROMs set themselves up, from the highest number down.
;; Also: KL_ROM_WALK (SOFT968)
WalkRoms = $BCCB

;; Finds an external command: in the tables of `LogExtension`, and then in the foreground ROMs, from ROM 0 on.
;; Also: KL_FIND_COMMAND (SOFT968)
FindCommand = $BCD4

;; Sets a ticker's counts and puts it in the chain, unless it is there.
;; Also: KL_ADD_TICKER (SOFT968)
AddTicker = $BCE9

;; Takes a ticker out of the chain.
;; Also: KL_DEL_TICKER (SOFT968)
DeleteTicker = $BCEC

;; Sets up an `Event` block, with a count of 0.
;; Also: KL_INIT_EVENT (SOFT968)
InitializeEvent = $BCEF

;; Empties the queue of synchronous events, and lets events of any priority run.
;; Also: KL_SYNC_RESET (SOFT968)
ResetSync = $BCF5

;; Takes the first synchronous event out of the queue, if its priority is higher than that of the one that runs.
;; Also: KL_NEXT_SYNC (SOFT968)
NextSync = $BCFB

;; Calls an event's routine.
;; Also: KL_DO_SYNC (SOFT968)
DoSync = $BCFE

;; Ends a synchronous event after its routine: takes one from its count, and puts it in the queue again if it has more.
;; Also: KL_DONE_SYNC (SOFT968)
DoneSync = $BD01

;; Keeps normal synchronous events waiting.
;; Also: KL_EVENT_DISABLE (SOFT968)
DisableEvents = $BD04

;; Lets normal synchronous events run again.
;; Also: KL_EVENT_ENABLE (SOFT968)
EnableEvents = $BD07

;; Gets the time since the computer was started or the time was set.
;; Also: KL_TIME_PLEASE (SOFT968)
GetTime = $BD0D

.endscope

;; The keyboard and the joysticks.
.scope Keyboard

;; Waits for the next character from the keyboard, or from the string of a key that was pressed.
;; Also: KM_WAIT_CHAR (SOFT968)
WaitCharacter = $BB06

;; Gets the next character from the keyboard, or from the string of a key that was pressed, if there is one.
;; Also: KM_READ_CHAR (SOFT968)
ReadCharacter = $BB09

;; Puts a character back, for <ReadCharacter> to give it again.
;; Also: KM_CHAR_RETURN (SOFT968)
ReturnCharacter = $BB0C

;; Gives a token a new string.
;; Also: KM_SET_EXPAND (SOFT968)
SetExpansion = $BB0F

;; Tells if a key is down.
;; Also: KM_TEST_KEY (SOFT968)
TestKey = $BB1E

;; Gets the state of the joysticks.
;; Also: KM_GET_JOYSTICK (SOFT968)
GetJoysticks = $BB24

;; Sets a key's character without shift and control.
;; Also: KM_SET_TRANSLATE (SOFT968)
SetNormalKey = $BB27

;; Sets a key's character with shift.
;; Also: KM_SET_SHIFT (SOFT968)
SetShiftedKey = $BB2D

;; Sets a key's character with control.
;; Also: KM_SET_CONTROL (SOFT968)
SetControlKey = $BB33

;; Sets if a key repeats.
;; Also: KM_SET_REPEAT (SOFT968)
SetRepeat = $BB39

;; Sets the times for repeating keys.
;; Also: KM_SET_DELAY (SOFT968)
SetDelay = $BB3F

;; Enables the break event.
;; Also: KM_ARM_BREAK (SOFT968)
ArmBreak = $BB45

;; Disables the break event.
;; Also: KM_DISARM_BREAK (SOFT968)
DisarmBreak = $BB48

.if MODEL != 464

;; Reads all characters that there are, and forgets them.
;; Also: KM_FLUSH (SOFT968)
Flush = $BD3D

.endif

.endscope

;; The text pack: characters in windows.
.scope Text

;; Turns the stream's display on, and enables the cursor.
;; Also: TXT_VDU_ENABLE (SOFT968)
EnableDisplay = $BB54

;; Prints a character or obeys a control code, by `OutputJump`.
;; Also: TXT_OUTPUT (SOFT968)
Output = $BB5A

;; Reads the character at the cursor from the screen.
;; Also: TXT_RD_CHAR (SOFT968)
ReadCharacter = $BB60

;; Sets if characters go to the graphics cursor.
;; Also: TXT_SET_GRAPHIC (SOFT968)
SetGraphicCharacters = $BB63

;; Sets the window, and moves the cursor to its top left corner.
;; Also: TXT_WIN_ENABLE (SOFT968)
SetWindow = $BB66

;; Gets the window.
;; Also: TXT_GET_WINDOW (SOFT968)
GetWindow = $BB69

;; Fills the window with the paper, and moves the cursor to its top left corner.
;; Also: TXT_CLEAR_WINDOW (SOFT968)
ClearWindow = $BB6C

;; Moves the cursor.
;; Also: TXT_SET_CURSOR (SOFT968)
SetCursor = $BB75

;; Gets the cursor's place.
;; Also: TXT_GET_CURSOR (SOFT968)
GetCursor = $BB78

;; Enables the cursor, for the program.
;; Also: TXT_CUR_ENABLE (SOFT968)
EnableCursor = $BB7B

;; Disables the cursor, for the program.
;; Also: TXT_CUR_DISABLE (SOFT968)
DisableCursor = $BB7E

;; Turns the cursor on, for the system.
;; Also: TXT_CUR_ON (SOFT968)
TurnCursorOn = $BB81

;; Turns the cursor off, for the system.
;; Also: TXT_CUR_OFF (SOFT968)
TurnCursorOff = $BB84

;; Tells where a character would go with the cursor at some place.
;; Also: TXT_VALIDATE (SOFT968)
ValidateCursor = $BB87

;; Sets the ink that characters are printed with.
;; Also: TXT_SET_PEN (SOFT968)
SetPen = $BB90

;; Sets the ink that is behind the characters.
;; Also: TXT_SET_PAPER (SOFT968)
SetPaper = $BB96

;; Sets if the paper is drawn behind the characters.
;; Also: TXT_SET_BACK (SOFT968)
SetBackground = $BB9F

;; Gets the address of a character's matrix.
;; Also: TXT_GET_MATRIX (SOFT968)
GetMatrix = $BBA5

;; Gives the program's own table of matrices a new place, and copies the present matrices there.
;; Also: TXT_SET_M_TABLE (SOFT968)
SetMatrixTable = $BBAB

;; Gets the program's own table of matrices.
;; Also: TXT_GET_M_TABLE (SOFT968)
GetMatrixTable = $BBAE

;; Selects a stream.
;; Also: TXT_STR_SELECT (SOFT968)
SelectStream = $BBB4

;; Swaps the states of two streams.
;; Also: TXT_SWAP_STREAMS (SOFT968)
SwapStreams = $BBB7

.if MODEL != 464

;; Gets the state of the stream's cursor and display.
;; Also: TXT_ASK_STATE (SOFT968)
GetFlags = $BD40

.endif

.endscope

;; The graphics pack: points and lines.
.scope Graphics

;; Moves the graphics position.
;; Also: GRA_MOVE_ABSOLUTE (SOFT968)
MoveAbsolute = $BBC0

;; Moves the graphics position by a distance.
;; Also: GRA_MOVE_RELATIVE (SOFT968)
MoveRelative = $BBC3

;; Gets the graphics position.
;; Also: GRA_ASK_CURSOR (SOFT968)
GetPosition = $BBC6

;; Sets the origin, and moves the position there.
;; Also: GRA_SET_ORIGIN (SOFT968)
SetOrigin = $BBC9

;; Sets the left and right sides of the window.
;; Also: GRA_WIN_WIDTH (SOFT968)
SetWindowWidth = $BBCF

;; Sets the top and bottom of the window.
;; Also: GRA_WIN_HEIGHT (SOFT968)
SetWindowHeight = $BBD2

;; Fills the window with the paper, and moves the graphics position to the origin.
;; Also: GRA_CLEAR_WINDOW (SOFT968)
ClearWindow = $BBDB

;; Sets the ink to draw with.
;; Also: GRA_SET_PEN (SOFT968)
SetPen = $BBDE

;; Sets the ink of the background, which a point outside the window has too.
;; Also: GRA_SET_PAPER (SOFT968)
SetPaper = $BBE4

;; Draws a point, and moves the graphics position there.
;; Also: GRA_PLOT_ABSOLUTE (SOFT968)
PlotAbsolute = $BBEA

;; Draws a point at a distance from the graphics position, and moves the position there.
;; Also: GRA_PLOT_RELATIVE (SOFT968)
PlotRelative = $BBED

;; Gets a point's ink, and moves the graphics position there.
;; Also: GRA_TEST_ABSOLUTE (SOFT968)
TestAbsolute = $BBF0

;; Gets the ink of a point at a distance from the graphics position, and moves the position there.
;; Also: GRA_TEST_RELATIVE (SOFT968)
TestRelative = $BBF3

;; Draws a line from the graphics position to a point, and moves the position there.
;; Also: GRA_LINE_ABSOLUTE (SOFT968)
LineAbsolute = $BBF6

;; Draws a line from the graphics position to a point at a distance from it, and moves the position there.
;; Also: GRA_LINE_RELATIVE (SOFT968)
LineRelative = $BBF9

.if MODEL != 464

;; Sets the ways to draw to their start: the ink replaces what is there, the paper is drawn, lines have no gaps and
;; their first points are drawn.
;; Also: GRA_DEFAULT (SOFT968)
SetDefaults = $BD43

;; Sets if the paper is drawn, in lines and behind characters.
;; Also: GRA_SET_BACK (SOFT968)
SetBackground = $BD46

;; Sets if the first point of a line is drawn.
;; Also: GRA_SET_FIRST (SOFT968)
SetFirstPoint = $BD49

;; Sets which pixels of a line are drawn with the pen.
;; Also: GRA_SET_LINE_MASK (SOFT968)
SetLineMask = $BD4C

;; Fills an area, from the graphics position to a border of the pen's or the new ink.
;; Also: GRA_FILL (SOFT968)
Fill = $BD52

.endif

.endscope

;; The screen pack: modes and inks.
.scope Screen

;; Sets the mode, and clears the screen.
;; Also: SCR_SET_MODE (SOFT968)
SetMode = $BC0E

;; Sets an ink's colors.
;; Also: SCR_SET_INK (SOFT968)
SetInk = $BC32

;; Sets the border's colors.
;; Also: SCR_SET_BORDER (SOFT968)
SetBorder = $BC38

;; Sets how long the flashing inks show their colors.
;; Also: SCR_SET_FLASHING (SOFT968)
SetFlashing = $BC3E

;; Sets how `WritePixels` puts an ink on the screen.
;; Also: SCR_ACCESS (SOFT968)
SetAccess = $BC59

.endscope

;; Files, on the tape or, when AMSDOS has taken these entries, on a disk.
.scope Cassette

;; Sets the speed for writing.
;; Also: CAS_SET_SPEED (SOFT968)
SetSpeed = $BC68

;; Turns the messages on or off.
;; Also: CAS_NOISY (SOFT968)
SetMessages = $BC6B

;; Opens a file for reading, and reads its first block.
;; Also: CAS_IN_OPEN (SOFT968)
OpenInput = $BC77

;; Closes the file for reading.
;; Also: CAS_IN_CLOSE (SOFT968)
CloseInput = $BC7A

;; Closes the file for reading, whatever its state is.
;; Also: CAS_IN_ABANDON (SOFT968)
AbandonInput = $BC7D

;; Reads the next character of a file.
;; Also: CAS_IN_CHAR (SOFT968)
ReadCharacter = $BC80

;; Reads a whole file into the memory.
;; Also: CAS_IN_DIRECT (SOFT968)
ReadFile = $BC83

;; Puts the last character back, for <ReadCharacter> to give it again.
;; Also: CAS_RETURN (SOFT968)
ReturnCharacter = $BC86

;; Tells if the file for reading has another character.
;; Also: CAS_TEST_EOF (SOFT968)
TestEndOfFile = $BC89

;; Opens a file for writing.
;; Also: CAS_OUT_OPEN (SOFT968)
OpenOutput = $BC8C

;; Writes the last block of the file for writing, and closes it.
;; Also: CAS_OUT_CLOSE (SOFT968)
CloseOutput = $BC8F

;; Closes the file for writing, without writing what is still in the buffer.
;; Also: CAS_OUT_ABANDON (SOFT968)
AbandonOutput = $BC92

;; Writes a character to a file.
;; Also: CAS_OUT_CHAR (SOFT968)
WriteCharacter = $BC95

;; Writes a whole file from the memory.
;; Also: CAS_OUT_DIRECT (SOFT968)
WriteFile = $BC98

;; Shows the names of all files on the tape, until the escape key is pressed.
;; Also: CAS_CATALOG (SOFT968)
ShowCatalog = $BC9B

.endscope

;; The sound pack.
.scope Sound

;; Sets the sound up: no channel sounds and all queues are empty.
;; Also: SOUND_RESET (SOFT968)
Initialize = $BCA7

;; Puts a sound into the queues of its channels, if all of them have space, and starts it in the channels that do
;; nothing.
;; Also: SOUND_QUEUE (SOFT968)
QueueSound = $BCAA

;; Gets the state of a channel, and turns its event off.
;; Also: SOUND_CHECK (SOFT968)
GetStatus = $BCAD

;; Sets the event that is kicked when a channel's queue has space, or kicks it now if it has.
;; Also: SOUND_ARM_EVENT (SOFT968)
ArmEvent = $BCB0

;; Lets the sounds that wait with the hold bit go on.
;; Also: SOUND_RELEASE (SOFT968)
ReleaseChannels = $BCB3

;; Stops all sounds where they are.
;; Also: SOUND_HOLD (SOFT968)
Hold = $BCB6

;; Lets the sounds that <Hold> has stopped go on.
;; Also: SOUND_CONTINUE (SOFT968)
Continue = $BCB9

;; Sets a volume envelope.
;; Also: SOUND_AMPL_ENVELOPE (SOFT968)
SetVolumeEnvelope = $BCBC

;; Sets a tone envelope.
;; Also: SOUND_TONE_ENVELOPE (SOFT968)
SetToneEnvelope = $BCBF

.endscope

;; The hardware.
.scope Machine

;; Loads a program and starts it.
;; Also: MC_BOOT_PROGRAM (SOFT968)
BootProgram = $BD13

;; Waits for the frame flyback, or returns at once in it.
;; Also: MC_WAIT_FLYBACK (SOFT968)
WaitFlyback = $BD19

;; Prints a character.
;; Also: MC_PRINT_CHAR (SOFT968)
PrintCharacter = $BD2B

.endscope

;; The line editor.
.scope Editor

;; Edits a line.
Edit = LINE_EDITOR

.endscope

;; The arithmetic with real numbers, and with integers on the 464.
.scope Math

;; Copies a real number.
Copy = LINE_EDITOR+3

;; Makes a real number of an integer.
FromInteger = LINE_EDITOR+6

;; Makes a real number of an integer of four bytes, in its place.
FromLong = LINE_EDITOR+9

;; Makes an integer of a real number, rounded to the nearest one.
ToInteger = LINE_EDITOR+12

;; Makes an integer of four bytes of a real number, in its place, rounded to the nearest one.
Round = LINE_EDITOR+15

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
Truncate = LINE_EDITOR+18

;; Makes an integer of four bytes of a real number, in its place, rounded down: to the next lower one if it is
;; negative.
Floor = LINE_EDITOR+21

;; Makes an integer of up to nine digits and a power of ten of a real number, for printing it.
ToDecimal = LINE_EDITOR+24

;; Multiplies a real number by a power of ten.
MultiplyByPowerOfTen = LINE_EDITOR+27

;; Adds two real numbers.
Add = LINE_EDITOR+30

;; Subtracts the other way round.
SubtractFrom = LINE_EDITOR+36

;; Multiplies two real numbers.
Multiply = LINE_EDITOR+39

;; Divides a real number by another.
Divide = LINE_EDITOR+42

;; Compares two real numbers.
Compare = LINE_EDITOR+48

;; Changes the sign of a real number.
Negate = LINE_EDITOR+51

;; Gives the sign of a real number.
GetSign = LINE_EDITOR+54

;; Sets the unit for the angles.
SetAngleUnit = LINE_EDITOR+57

;; Gives the number pi.
SetPi = LINE_EDITOR+60

;; Gives the square root of a number, as its power of 0.5.
SquareRoot = LINE_EDITOR+63

;; Raises a number to a power.
Power = LINE_EDITOR+66

;; Gives the natural logarithm.
Log = LINE_EDITOR+69

;; Gives the logarithm to the base 10.
Log10 = LINE_EDITOR+72

;; Gives e to the power of a number.
Exp = LINE_EDITOR+75

;; Gives the sine of an angle.
Sine = LINE_EDITOR+78

;; Gives the cosine of an angle.
Cosine = LINE_EDITOR+81

;; Gives the tangent of an angle, as the sine divided by the cosine.
Tangent = LINE_EDITOR+84

;; Gives the angle for a tangent.
Arctangent = LINE_EDITOR+87

;; Makes a real number of an integer of five bytes, with the higher four in the number's place.
FromFiveBytes = LINE_EDITOR+90

;; Starts the random numbers from their first one again.
ResetRandom = LINE_EDITOR+93

;; Starts the random numbers from a given number.
SeedRandom = LINE_EDITOR+96

.if MODEL = 464

;; Splits an integer for printing it, as <ToDecimal> does it for a real number.
SplitInteger = $BDA3

;; The same for an integer without a sign.
SplitUnsigned = $BDA6

;; Gives an integer its sign.
JoinInteger = $BDA9

;; Adds two integers.
AddIntegers = $BDAC

;; Subtracts an integer the other way round.
SubtractIntegerFrom = $BDB2

;; Multiplies two integers.
MultiplyIntegers = $BDB5

;; Divides an integer by another, and drops the fraction.
DivideIntegers = $BDB8

;; Gives what is left of an integer divided by another.
Modulo = $BDBB

;; Multiplies two integers without signs.
MultiplyUnsigned = $BDBE

;; Divides two integers without signs.
DivideUnsigned = $BDC1

;; Compares two integers.
CompareIntegers = $BDC4

;; Changes the sign of an integer.
NegateInteger = $BDC7

;; Gives the sign of an integer.
SignOfInteger = $BDCA

;; Gives the next random number, from 0 up to 1.
Random = LINE_EDITOR+99

;; Gives the last random number again.
LastRandom = LINE_EDITOR+102

.else

;; Gives the next random number, from 0 up to 1.
Random = LINE_EDITOR+33

;; Gives the last random number again.
LastRandom = LINE_EDITOR+45

.endif

.endscope
