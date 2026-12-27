; retrocore: style=strict

;; The firmware's variables, a scope for each of its packs. The 464 has most of them in other places than the later
;; models, but in the same order within a pack, so they are at distances from a pack's first address.

; The places of the packs' variables.

.if MODEL = 464

;; Where <Kernel::PendingEvents> and the variables after it are.
KERNEL_VARIABLES = $B100
;; Where <Kernel::UpperRom> and the variables after it are.
ROM_VARIABLES = $B1A8
;; Where <Screen::Mode> and the variables after it are.
SCREEN_VARIABLES = $B1C8
;; Where <Text::CurrentStream> and the variables after it are.
STREAM_VARIABLES = $B20C
;; Where <Text::CursorPosition> and the variables after it are.
WINDOW_VARIABLES = $B285
;; Where <Text::Pen> and the variables after it are.
TEXT_VARIABLES = $B28F
;; Where <Graphics::OriginX> and the variables after it are.
GRAPHICS_VARIABLES = $B328
;; Where <Graphics::LineX> and the variables after it are.
LINE_VARIABLES = $B342
;; Where <Keyboard::NormalKeys> and the variables after it are.
KEYBOARD_VARIABLES = $B34C
;; Where <Sound::ActiveChannels> and the variables after it are.
SOUND_VARIABLES = $B552
;; Where <Cassette::MessagesOff> and the variables after it are.
CASSETTE_VARIABLES = $B800
;; Where <Editor::CopyCursorHit> and the variables after it are.
EDITOR_VARIABLES = $B8DC
;; Where <Math::Seed> and the variables after it are.
MATH_VARIABLES = $B8E4

.else

;; Where <Kernel::PendingEvents> and the variables after it are.
KERNEL_VARIABLES = $B82D
;; Where <Screen::Mode> and the variables after it are.
SCREEN_VARIABLES = $B7C3
;; Where <Text::CurrentStream> and the variables after it are.
STREAM_VARIABLES = $B6B5
;; Where <Text::CursorPosition> and the variables after it are.
WINDOW_VARIABLES = $B726
;; Where <Text::Pen> and the variables after it are.
TEXT_VARIABLES = $B72F
;; Where <Graphics::OriginX> and the variables after it are.
GRAPHICS_VARIABLES = $B693
;; Where <Graphics::LineX> and the variables after it are.
LINE_VARIABLES = $B6A5
;; Where <Keyboard::NormalKeys> and the variables after it are.
KEYBOARD_VARIABLES = $B496
;; Where <Sound::ActiveChannels> and the variables after it are.
SOUND_VARIABLES = $B1EE
;; Where <Cassette::MessagesOff> and the variables after it are.
CASSETTE_VARIABLES = $B118
;; Where <Editor::CopyCursorHit> and the variables after it are.
EDITOR_VARIABLES = $B114
;; Where <Math::Seed> and the variables after it are.
MATH_VARIABLES = $B100

.endif

.if MODEL = 664

;; Where <Kernel::UpperRom> and the variables after it are.
ROM_VARIABLES = $B8D5

.elseif MODEL = 6128

;; Where <Kernel::UpperRom> and the variables after it are.
ROM_VARIABLES = $B8D6

.endif

;; The kernel: the start, the interrupts and the events, the memory, and the changes of ROM.
.scope Kernel

;; The queue of asynchronous events that wait for the end of an interrupt: the first one's block, whose high byte is 0
;; for none.
PendingEvents = KERNEL_VARIABLES
;; The last one of <PendingEvents>.
LastPendingEvent = KERNEL_VARIABLES+2
;; What the interrupt's end has to do: <TICKER_DUE>, <EVENTS_PENDING> and <EVENTS_RUNNING>.
InterruptFlags = KERNEL_VARIABLES+4
;; The program's stack while events run.
SavedStack = KERNEL_VARIABLES+5
;; The stack of <RunPendingEvents>.
EventStack = KERNEL_VARIABLES+7
;; The end of <EventStack>: its first use is below it.
EventStackTop = KERNEL_VARIABLES+$87
;; The time, low half first, in 300ths of a second.
TimeLow = KERNEL_VARIABLES+$87
;; The time's high half.
TimeHigh = KERNEL_VARIABLES+$89
;; The carry of the time, about every 166 days.
TimeOverflow = KERNEL_VARIABLES+$8B
;; The first frame flyback block, or 0.
FrameFlyChain = KERNEL_VARIABLES+$8C
;; The first fast ticker block, or 0.
FastTickerChain = KERNEL_VARIABLES+$8E
;; The first <Ticker>, or 0.
TickerChain = KERNEL_VARIABLES+$90
;; The interrupts until the next fiftieth of a second.
InterruptsToTick = KERNEL_VARIABLES+$92
;; The queue of synchronous events: the first one's block, whose high byte is 0 for none.
SynchronousEvents = KERNEL_VARIABLES+$93
;; The class of the synchronous event that runs, with its priority, or 0; and <EVENTS_DISABLED>.
CurrentPriority = KERNEL_VARIABLES+$95
;; The external command that <FindCommand> looks for.
CommandName = KERNEL_VARIABLES+$96
;; The first four bytes that <LogExtension> was given, or 0.
ExtensionChain = KERNEL_VARIABLES+$A6
.if MODEL = 6128

;; The arrangement of the blocks of RAM, 0 to 7.
RamBanks = $B8D5

.endif

;; The upper ROM's number.
UpperRom = ROM_VARIABLES
;; The foreground program's entry. The byte after it is <ForegroundRom>, so the two are what <Restart18> needs.
ForegroundEntry = ROM_VARIABLES+1
;; The foreground program's ROM.
ForegroundRom = ROM_VARIABLES+3
;; Where the memory of each background ROM starts, by the ROM's number: from 0 on, or on the 464 from 1 on.
BackgroundMemory = ROM_VARIABLES+4

.endscope

;; The machine pack: the gate array, the video chip, the printer, the sound chip, and the starting of programs.
.scope Machine

.if MODEL != 464

;; How many <PrinterTranslations> there are.
PrinterTranslationCount = $B804

;; Pairs of a character and what goes to the printer for it.
PrinterTranslations = $B805

.endif

;; The indirection to <PrintWaiting>, which prints a character. A program can put another jump here.
;; Also: MC_WAIT_PRINTER (SOFT968)
PrintWaitingJump = $BDF1

.endscope

;; The screen pack: addresses, inks and colors, and the moving and filling of parts of the screen.
.scope Screen

;; The screen mode, 0 to 2.
Mode = SCREEN_VARIABLES
.if MODEL = 464

;; The masks of a byte's pixels in the mode, the leftmost first.
PixelMasks = $B1CF

.endif

;; How far into each of its 2K blocks the screen starts.
ScreenOffset = SCREEN_VARIABLES+1
;; The high byte of the screen's address, $C0 or another multiple of $40.
ScreenBase = SCREEN_VARIABLES+3
;; A jump to the routine for the write mode: <FillPixels>, <XorPixels>, <AndPixels> or <OrPixels>.
PixelWriter = SCREEN_VARIABLES+4
;; The frames that the second colors are shown for.
SecondColorTime = SCREEN_VARIABLES+$0F
;; The frames that the first colors are shown for.
FirstColorTime = SCREEN_VARIABLES+$10
;; The gate array's numbers of the second colors, the border's first.
SecondColors = SCREEN_VARIABLES+$11
;; The gate array's numbers of the first colors, the border's first.
FirstColors = SCREEN_VARIABLES+$22
;; 0 if the first colors are shown next, and $FF if the second are.
SecondAreNext = SCREEN_VARIABLES+$33
;; Not 0 if a color has been set and isn't shown yet.
ColorsChanged = SCREEN_VARIABLES+$34
;; The frames until the colors change.
FlashCount = SCREEN_VARIABLES+$35
;; The frame flyback block of <FlashInks>.
FlashEvent = SCREEN_VARIABLES+$36
.if MODEL != 464

;; The graphics pen and the line mask that <SetSolidLine> replaced.
SavedLineStyle = $B802

.endif

.if MODEL = 464

;; Minus the number of pixels in a byte, while <HorizontalLine> draws.
MinusPixels = $B207

.endif

;; The indirection to <ReadPixel>, which gets a pixel's ink.
;; Also: SCR_READ (SOFT968)
ReadJump = $BDE5
;; The indirection to <WritePixels>, which writes pixels in the write mode.
;; Also: SCR_WRITE (SOFT968)
WriteJump = $BDE8
;; The indirection to <Clear>, which clears the screen when the mode is set.
;; Also: SCR_MODE_CLEAR (SOFT968)
ClearJump = $BDEB

.endscope

;; The text pack: eight streams, each with its window, cursor and inks.
.scope Text

;; The control code that prints the shape of the next character, whatever its code is.
CONTROL_GRAPHIC = 1
;; The control code that moves the cursor to a column and a row.
CONTROL_LOCATE = $1F

;; The stream that is selected.
CurrentStream = STREAM_VARIABLES
;; The states of the eight streams, each a copy of the variables from <CursorPosition> to <GraphicCharacters>. The
;; selected stream's is out of date.
StreamStates = STREAM_VARIABLES+1
;; The cursor's row and column on the screen. A selected stream's state starts here.
CursorPosition = WINDOW_VARIABLES
;; 0 if the window is the whole screen.
PartialWindow = WINDOW_VARIABLES+2
;; The window's top row and left column.
WindowStart = WINDOW_VARIABLES+3
;; The window's bottom row and right column.
WindowEnd = WINDOW_VARIABLES+5
;; How many rows the window has rolled down, less those that it has rolled up.
RollCount = WINDOW_VARIABLES+7
.if MODEL != 464

;; The cursor and the display: <CURSOR_DISABLED>, <CURSOR_OFF> and <DISPLAY_OFF>.
Flags = $B72E

.endif

.if MODEL = 464

;; The cursor: <CURSOR_DISABLED> and <CURSOR_OFF>.
Flags = $B28D

;; 0 if the display is off.
DisplayOn = $B28E

.endif

;; The encoded ink of the characters.
Pen = TEXT_VARIABLES
;; The encoded ink behind them. It must follow <Pen>.
Paper = TEXT_VARIABLES+1
;; <DrawOpaque> or <DrawTransparent>.
BackgroundRoutine = TEXT_VARIABLES+2
;; Not 0 if characters go to the graphics cursor.
GraphicCharacters = TEXT_VARIABLES+4
;; The first character of the program's own table, and $FF; or, without a table, a high byte of 0.
UserMatrixFirst = TEXT_VARIABLES+5
;; The address of the program's own table of matrices.
UserMatrixTable = TEXT_VARIABLES+7
;; A character's masks while it is drawn, or its matrix while it is read.
PixelBuffer = TEXT_VARIABLES+9
;; How many characters are in <ControlBuffer>. It must come before it.
ControlCount = TEXT_VARIABLES+$29
;; A control code and the parameters that have come.
ControlBuffer = TEXT_VARIABLES+$2A
;; What the 32 control codes do, as <FirstControls>.
Controls = TEXT_VARIABLES+$34
;; The indirection to <DrawCursor>, for drawing the cursor.
;; Also: TXT_DRAW_CURSOR (SOFT968)
DrawCursorJump = $BDCD
;; The indirection to <DrawCursor>, for taking the cursor away.
;; Also: TXT_UNDRAW_CURSOR (SOFT968)
UndrawCursorJump = $BDD0
;; The indirection to <DrawCharacter>, which puts a character on the screen.
;; Also: TXT_WRITE_CHAR (SOFT968)
WriteCharacterJump = $BDD3
;; The indirection to <RecognizeCharacter>, which finds the character at a place on the screen.
;; Also: TXT_UNWRITE (SOFT968)
ReadCharacterJump = $BDD6
;; The indirection to <OutputNow>, which prints a character or obeys a control code.
;; Also: TXT_OUT_ACTION (SOFT968)
OutputJump = $BDD9

.endscope

;; The graphics pack: points, lines, fills and the characters at the graphics cursor.
.scope Graphics

;; The origin's x, in points from the screen's left.
OriginX = GRAPHICS_VARIABLES
;; The origin's y, in points from the screen's bottom.
OriginY = GRAPHICS_VARIABLES+2
;; The graphics position's x, from the origin.
PositionX = GRAPHICS_VARIABLES+4
;; The graphics position's y, from the origin.
PositionY = GRAPHICS_VARIABLES+6
;; The window's left column, in pixels.
WindowLeft = GRAPHICS_VARIABLES+8
;; The window's right column, in pixels.
WindowRight = GRAPHICS_VARIABLES+$0A
;; The window's top line, counted from the screen's bottom.
WindowTop = GRAPHICS_VARIABLES+$0C
;; The window's bottom line, counted from the screen's bottom.
WindowBottom = GRAPHICS_VARIABLES+$0E
;; The encoded ink to draw with.
Pen = GRAPHICS_VARIABLES+$10
;; The encoded ink of the background.
Paper = GRAPHICS_VARIABLES+$11
;; The x where the next run of a line starts.
LineX = LINE_VARIABLES
.if MODEL != 464

;; Where the last region in the buffer of <Fill> ends.
FillEntry = $B6A5

.endif

;; The y where the next run of a line starts.
LineY = LINE_VARIABLES+2
.if MODEL != 464

;; The bytes that are free in the buffer of <Fill>.
FillSpace = $B6A7

.endif

.if MODEL = 464

;; The matrix of the character that <WriteCharacter> draws.
CharacterMatrix = $B33A

;; What the other coordinate changes by from run to run, 1 or -1.
LineStep = $B33A

;; The points in each run of a line, or one less than that.
LineRunPoints = $B33C

;; How many of the runs have a point more.
LineRemainder = $B33E

;; The number of runs.
LineRuns = $B340

;; $FF if the runs are horizontal, 0 if they are vertical.
LineIsWide = $B346

.endif

.if MODEL != 464

;; The shorter side less the longer one: what a run's first point adds to the error.
LineErrorStep = $B6A9

;; $FF, or 0 if the buffer of <Fill> had no space for a region.
FillComplete = $B6A9

;; The encoded ink that <Fill> fills with.
FillInk = $B6AA

;; The shorter one of a line's width and height.
LineShortSide = $B6AB

;; The direction of <Fill>: $FF for the right and 0 for the left.
FillGoesRight = $B6AB

;; The upper end of the column before.
FillUpperEnd = $B6AC

;; Bit 7 is 1 if x gets larger from run to run.
LineXSign = $B6AD

;; Bit 7 is 1 if y gets larger from run to run.
LineYSign = $B6AE

;; The lower end of what <FillColumn> has filled.
FillRunStart = $B6AE

;; $FF if the runs are horizontal, 0 if they are vertical.
LineIsWide = $B6AF

;; The points of a line that are still to be drawn.
LinePoints = $B6B0

;; The upper end of what <FillColumn> has filled.
FillRunEnd = $B6B0

;; 0 if the first point of a line is not drawn.
DrawFirstPoint = $B6B2

;; Which pixels of a line are drawn with the pen, the next one's in bit 7.
LineMask = $B6B3

;; Not 0 if the paper isn't drawn.
KeepBackground = $B6B4

.endif

;; The indirection to <Plot>, which draws a point.
;; Also: GRA_PLOT (SOFT968)
PlotJump = $BDDC
;; The indirection to <Test>, which gets a point's ink.
;; Also: GRA_TEST (SOFT968)
TestJump = $BDDF
;; The indirection to <Line>, which draws a line.
;; Also: GRA_LINE (SOFT968)
LineJump = $BDE2

.endscope

;; The keyboard: its scan, the joysticks, the tables of what the keys give, and the expansion strings.
.scope Keyboard

;; The characters of the keys without shift and control. The four tables must follow each other.
NormalKeys = KEYBOARD_VARIABLES
;; The characters of the keys with shift.
ShiftedKeys = KEYBOARD_VARIABLES+$50
;; The characters of the keys with control.
ControlKeys = KEYBOARD_VARIABLES+$A0
;; Which keys repeat: a byte for each row.
RepeatingKeys = KEYBOARD_VARIABLES+$F0
;; The strings of the tokens, each after its length, unless a program gives them another place.
ExpansionBuffer = KEYBOARD_VARIABLES+$FA
;; The number of the next character of a token's string that is being read, and then the token, or 0 for none.
ExpansionPosition = KEYBOARD_VARIABLES+$192
;; The character that was put back, or <NO_CHARACTER>.
ReturnedCharacter = KEYBOARD_VARIABLES+$194
;; Where the strings are.
ExpansionStart = KEYBOARD_VARIABLES+$195
;; The end of the space for them.
ExpansionLimit = KEYBOARD_VARIABLES+$197
;; The end of the last string.
ExpansionEnd = KEYBOARD_VARIABLES+$199
;; $FF if the shift lock is on, or 0.
ShiftLock = KEYBOARD_VARIABLES+$19B
;; $FF if the caps lock is on, or 0. It must follow <ShiftLock>.
CapsLock = KEYBOARD_VARIABLES+$19C
;; The scans between a key's repeats.
RepeatSpeed = KEYBOARD_VARIABLES+$19D
;; The scans before a key repeats.
RepeatDelay = KEYBOARD_VARIABLES+$19E
;; The keys that are down, a byte for each row with a 1 for each. In <SHIFT_ROW>, <ScanKeys> sets the
;; shift and control keys that are down before it compares the rows, so that they are never new.
KeyRows = KEYBOARD_VARIABLES+$19F
;; The rows as they were last read, with a 0 for a key that is down.
RowsRead = KEYBOARD_VARIABLES+$1A9
;; The keys that are down in the scan that is being done.
RowsNow = KEYBOARD_VARIABLES+$1B3
;; The scans until the last key repeats.
RepeatCount = KEYBOARD_VARIABLES+$1BD
;; The row and the bit of the last key.
RepeatKey = KEYBOARD_VARIABLES+$1BE
;; Not 0 if the break event is enabled.
BreakIsArmed = KEYBOARD_VARIABLES+$1C0
;; The break event's block.
BreakEvent = KEYBOARD_VARIABLES+$1C1
;; The keys that have been pressed: the row, with <SHIFT_DOWN> and <CONTROL_DOWN>, and the bit of each.
KeyBuffer = KEYBOARD_VARIABLES+$1C8
;; The free entries of <KeyBuffer>, plus 1.
FreeKeysPlus1 = KEYBOARD_VARIABLES+$1F0
;; The entry of the last key that was put into the buffer. It must follow <FreeKeysPlus1>.
PutEntry = KEYBOARD_VARIABLES+$1F1
;; The keys in the buffer, plus 1.
KeysPlus1 = KEYBOARD_VARIABLES+$1F2
;; The entry of the last key that was taken out. It must follow <KeysPlus1>.
GetEntry = KEYBOARD_VARIABLES+$1F3
;; The keys in the buffer.
KeysWaiting = KEYBOARD_VARIABLES+$1F4
;; The address of the characters without shift and control.
NormalTable = KEYBOARD_VARIABLES+$1F5
;; The address of the characters with shift.
ShiftedTable = KEYBOARD_VARIABLES+$1F7
;; The address of the characters with control.
ControlTable = KEYBOARD_VARIABLES+$1F9
;; The address of the table of repeating keys.
RepeatTable = KEYBOARD_VARIABLES+$1FB
;; The indirection to <TestBreak>, which looks for a break.
;; Also: KM_TEST_BREAK (SOFT968)
TestBreakJump = $BDEE
.if MODEL != 464

;; The indirection to <ScanKeys>, which reads the keyboard.
;; Also: KM_SCAN_KEYS (SOFT968)
ScanKeysJump = $BDF4

.endif

.endscope

;; The sound pack: the channels' queues and the envelopes.
.scope Sound

.if MODEL = 464

;; The channels whose sound has ended while <ContinueSounds> runs, and that have another one waiting.
EndedChannels = $B550

.endif

.if MODEL != 464

;; The channels that <Hold> has stopped.
HeldChannels = $B1ED

.endif

.if MODEL = 464

;; The channels that <Hold> has stopped, and those that have just started a sound.
HeldChannels = $B551

.endif

;; The channels that sound.
ActiveChannels = SOUND_VARIABLES
;; The interrupts until the pauses are counted.
TickCount = SOUND_VARIABLES+1
;; Not 0 while <SoundEvent> is waiting or running, or on the 664 and 6128 something else changes the channels.
EventIsBusy = SOUND_VARIABLES+2
;; The event block of <ContinueSounds>.
SoundEvent = SOUND_VARIABLES+3
;; The three <Channel>s, with their queues.
Channels = SOUND_VARIABLES+$0A
;; What the sound chip's mixer register has.
MixerBits = SOUND_VARIABLES+$C7
;; The 15 volume envelopes.
VolumeEnvelopes = SOUND_VARIABLES+$C8
;; The 15 tone envelopes.
ToneEnvelopes = SOUND_VARIABLES+$1B8

.endscope

;; The cassette pack: files, records and bits on tape.
.scope Cassette

;; 0 if the messages are on.
MessagesOff = CASSETTE_VARIABLES
;; Not 0 if a file's line on the screen has gone on in the next one.
LineIsOver = CASSETTE_VARIABLES+1
;; The file for reading: its state: 0 for closed, or <FILE_OPENED> and so on.
InputState = CASSETTE_VARIABLES+2
;; The file for reading: its buffer.
InputBuffer = CASSETTE_VARIABLES+3
;; The file for reading: its position in the buffer.
InputPosition = CASSETTE_VARIABLES+5
;; The file for reading: its name. The header starts here.
InputName = CASSETTE_VARIABLES+7
;; The file for reading: its block number, from 1.
InputBlock = CASSETTE_VARIABLES+$17
;; The file for reading: its mark of the last block: not 0 for it.
InputLast = CASSETTE_VARIABLES+$18
;; The file for reading: its type.
InputType = CASSETTE_VARIABLES+$19
;; The file for reading: its length of the data in the block.
InputLength = CASSETTE_VARIABLES+$1A
;; The file for reading: its address of the data.
InputLocation = CASSETTE_VARIABLES+$1C
;; The file for reading: its mark of the first block: not 0 for it.
InputFirst = CASSETTE_VARIABLES+$1E
;; The file for reading: its length of the whole file.
InputTotal = CASSETTE_VARIABLES+$1F
;; The file for reading: its address where the program starts.
InputEntry = CASSETTE_VARIABLES+$21
;; The file for reading: its bytes of the header that a program can use.
InputSpare = CASSETTE_VARIABLES+$23
;; The file for writing: its state: 0 for closed, or <FILE_OPENED> and so on.
OutputState = CASSETTE_VARIABLES+$47
;; The file for writing: its buffer.
OutputBuffer = CASSETTE_VARIABLES+$48
;; The file for writing: its position in the buffer.
OutputPosition = CASSETTE_VARIABLES+$4A
;; The file for writing: its name. The header starts here.
OutputName = CASSETTE_VARIABLES+$4C
;; The file for writing: its block number, from 1.
OutputBlock = CASSETTE_VARIABLES+$5C
;; The file for writing: its mark of the last block: not 0 for it.
OutputLast = CASSETTE_VARIABLES+$5D
;; The file for writing: its type.
OutputType = CASSETTE_VARIABLES+$5E
;; The file for writing: its length of the data in the block.
OutputLength = CASSETTE_VARIABLES+$5F
;; The file for writing: its address of the data.
OutputLocation = CASSETTE_VARIABLES+$61
;; The file for writing: its mark of the first block: not 0 for it.
OutputFirst = CASSETTE_VARIABLES+$63
;; The file for writing: its length of the whole file.
OutputTotal = CASSETTE_VARIABLES+$64
;; The file for writing: its address where the program starts.
OutputEntry = CASSETTE_VARIABLES+$66
;; The file for writing: its bytes of the header that a program can use.
OutputSpare = CASSETTE_VARIABLES+$68
;; The header that was read last: its name. The header starts here.
HeaderRead = CASSETTE_VARIABLES+$8C
;; The header that was read last: its block number, from 1.
BlockRead = CASSETTE_VARIABLES+$9C
;; The header that was read last: its mark of the last block: not 0 for it.
LastRead = CASSETTE_VARIABLES+$9D
;; The header that was read last: its type.
TypeRead = CASSETTE_VARIABLES+$9E
;; The header that was read last: its length of the data in the block.
LengthRead = CASSETTE_VARIABLES+$9F
;; The header that was read last: its address of the data.
LocationRead = CASSETTE_VARIABLES+$A1
;; The header that was read last: its mark of the first block: not 0 for it.
FirstRead = CASSETTE_VARIABLES+$A3
;; The header that was read last: its length of the whole file.
TotalRead = CASSETTE_VARIABLES+$A4
;; The header that was read last: its address where the program starts.
EntryRead = CASSETTE_VARIABLES+$A6
;; The header that was read last: its bytes of the header that a program can use.
SpareRead = CASSETTE_VARIABLES+$A8
;; Which file has used the recorder last: <USES_INPUT>, <USES_OUTPUT> or 0.
TapeUser = CASSETTE_VARIABLES+$CC
;; The byte after the leader of the present record.
SyncByte = CASSETTE_VARIABLES+$CD
;; The level that a bit's first pulse waits for, in bit 7 of the low byte, and in the high byte the time that parts zero
;; bits from one bits.
ReadLevel = CASSETTE_VARIABLES+$CE
;; The length of half of the bit that <WriteBit> writes next, in units of four microseconds.
WriteLength = CASSETTE_VARIABLES+$D0
;; The precompensation, in units of four microseconds.
WritePrecompensation = CASSETTE_VARIABLES+$D1
;; The length of half a zero bit, in units of four microseconds.
WriteZeroLength = CASSETTE_VARIABLES+$D2
;; The checksum of the present piece.
Checksum = CASSETTE_VARIABLES+$D3

.endscope

;; The line editor.
.scope Editor

;; $FF if a character was printed at the copy cursor's place since it was last set to 0.
CopyCursorHit = EDITOR_VARIABLES
;; Not 0 if characters are written over the old ones, and 0 if they are inserted.
Overwriting = EDITOR_VARIABLES+1
;; The copy cursor's row and column, both 0 if there is none.
CopyCursor = EDITOR_VARIABLES+2

.endscope

;; The arithmetic, for BASIC.
.scope Math

;; The low half of the last random number.
Seed = MATH_VARIABLES
;; The high half of the last random number.
SeedHigh = MATH_VARIABLES+2
;; A number that a function needs again.
SavedNumber = MATH_VARIABLES+4
;; What a series gets as its argument, from <SumOddSeries>, and other passing results.
Argument = MATH_VARIABLES+9
;; What <SumSeries> multiplies with, and other passing results.
Factor = MATH_VARIABLES+$0E
;; 0 if angles are in radians, and another number if they are in degrees.
AngleUnit = MATH_VARIABLES+$13

.endscope
