; retrocore: style=strict

; The addresses of the firmware jump block's entries that the disk ROM uses, by the packs and names of our source of the
; firmware.

;; Events, timers and ROMs.
.scope Kernel

;; Gets the number of the upper ROM in use.
;; Also: KL_CURR_SELECTION (SOFT968)
GetCurrentRom = $B912

;; Copies bytes from the RAM as LDIR does, also from under the ROMs.
;; Also: KL_LDIR (SOFT968)
CopyUp = $B91B

;; Copies bytes from the RAM as LDDR does, also from under the ROMs.
;; Also: KL_LDDR (SOFT968)
CopyDown = $B91E

;; Sets a ticker's counts and puts it in the chain, unless it is there.
;; Also: KL_ADD_TICKER (SOFT968)
AddTicker = $BCE9

;; Takes a ticker out of the chain.
;; Also: KL_DEL_TICKER (SOFT968)
DeleteTicker = $BCEC

;; Sets up an `Event` block, with a count of 0.
;; Also: KL_INIT_EVENT (SOFT968)
InitializeEvent = $BCEF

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

;; Gets the state of the joysticks.
;; Also: KM_GET_JOYSTICK (SOFT968)
GetJoysticks = $BB24

.endscope

;; The text pack: characters in windows.
.scope Text

;; Prints a character or obeys a control code, by `OutputJump`.
;; Also: TXT_OUTPUT (SOFT968)
Output = $BB5A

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

;; Draws the cursor, after moving it into the window.
;; Also: TXT_PLACE_CURSOR (SOFT968)
PlaceCursor = $BB8A

;; Draws the cursor again, which removes it.
;; Also: TXT_REMOVE_CURSOR (SOFT968)
RemoveCursor = $BB8D

;; Gets the ink that is behind the characters.
;; Also: TXT_GET_PAPER (SOFT968)
GetPaper = $BB99

.endscope

;; The graphics pack: points and lines.
.scope Graphics

;; Moves the graphics position.
;; Also: GRA_MOVE_ABSOLUTE (SOFT968)
MoveAbsolute = $BBC0

;; Sets the origin, and moves the position there.
;; Also: GRA_SET_ORIGIN (SOFT968)
SetOrigin = $BBC9

;; Sets the top and bottom of the window.
;; Also: GRA_WIN_HEIGHT (SOFT968)
SetWindowHeight = $BBD2

;; Fills the window with the paper, and moves the graphics position to the origin.
;; Also: GRA_CLEAR_WINDOW (SOFT968)
ClearWindow = $BBDB

;; Sets the ink to draw with.
;; Also: GRA_SET_PEN (SOFT968)
SetPen = $BBDE

;; Draws a point, and moves the graphics position there.
;; Also: GRA_PLOT_ABSOLUTE (SOFT968)
PlotAbsolute = $BBEA

;; Draws a line from the graphics position to a point, and moves the position there.
;; Also: GRA_LINE_ABSOLUTE (SOFT968)
LineAbsolute = $BBF6

.endscope

;; The screen pack: modes and inks.
.scope Screen

;; Sets the mode, and clears the screen.
;; Also: SCR_SET_MODE (SOFT968)
SetMode = $BC0E

;; Gets the mode.
;; Also: SCR_GET_MODE (SOFT968)
GetMode = $BC11

;; Makes a screen byte whose pixels all have an ink.
;; Also: SCR_INK_ENCODE (SOFT968)
EncodeInk = $BC2C

;; Sets an ink's colors.
;; Also: SCR_SET_INK (SOFT968)
SetInk = $BC32

;; Gets an ink's two colors.
;; Also: SCR_GET_INK (SOFT968)
GetInk = $BC35

;; Fills a box of characters with a screen byte.
;; Also: SCR_FILL_BOX (SOFT968)
FillBox = $BC44

;; Moves the whole screen by a line of characters.
;; Also: SCR_HW_ROLL (SOFT968)
HardwareRoll = $BC4D

;; Moves a part of the screen by a line of characters.
;; Also: SCR_SW_ROLL (SOFT968)
SoftwareRoll = $BC50

;; Sets how pixels are combined with the screen.
;; Also: SCR_ACCESS (SOFT968)
SetAccess = $BC59

.endscope

;; The entries for files, which AMSDOS changes.
.scope Cassette

;; Opens a file for reading, and reads its first block.
;; Also: CAS_IN_OPEN (SOFT968)
OpenInput = $BC77

;; Opens a file for writing.
;; Also: CAS_OUT_OPEN (SOFT968)
OpenOutput = $BC8C

;; Shows the names of all files on the tape, until the escape key is pressed.
;; Also: CAS_CATALOG (SOFT968)
ShowCatalog = $BC9B

.endscope

;; The sound queues.
.scope Sound

;; Puts a sound into the queues of its channels, if all of them have space, and starts it in the channels that do
;; nothing.
;; Also: SOUND_QUEUE (SOFT968)
QueueSound = $BCAA

;; Lets the sounds that wait with the hold bit go on.
;; Also: SOUND_RELEASE (SOFT968)
ReleaseChannels = $BCB3

;; Sets a volume envelope.
;; Also: SOUND_AMPL_ENVELOPE (SOFT968)
SetVolumeEnvelope = $BCBC

;; Sets a tone envelope.
;; Also: SOUND_TONE_ENVELOPE (SOFT968)
SetToneEnvelope = $BCBF

.endscope

;; Machine pack: programs and the printer.
.scope Machine

;; Starts a program, with the firmware set up afresh.
;; Also: MC_START_PROGRAM (SOFT968)
StartProgram = $BD16

;; Sends a character to the printer, unless it is busy for too long.
;; Also: MC_PRINT_CHAR (SOFT968)
PrintCharacter = $BD2B

;; Tells if the printer is busy.
;; Also: MC_BUSY_PRINTER (SOFT968)
TestPrinterBusy = $BD2E

.endscope
