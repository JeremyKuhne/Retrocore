; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE MEMORY
;;
;; The variables, with the values and bits they have. IntelligentKeyboard.asm describes the program as a whole.

; Memory: 128 bytes, of which a command's address and count, and the stack, have the end.

;; The first byte of the memory.
MemoryStart = $0080

;; The milliseconds to the clock's next second: a word.
SecondCountdown = $0080

;; The time: the year, month, day, hour, minute and second, each two decimal digits. A month of 0 stops the clock.
ClockTime = $0082

;; The month, in <ClockTime>.
ClockMonth = ClockTime + CLOCK_MONTH

;; The day, in <ClockTime>.
ClockDay = ClockTime + CLOCK_DAY

;; <WARM> while <ClockTime> is worth keeping when the program starts again.
WarmMark = $0088

;; <WarmMark>'s value.
WARM = $AA

;; What is down: bits 0 and 1 for each of the keys in <HeldRows>, bits 2 to 5 for Control, the left Shift, Alternate and
;; the right Shift, and <SKIPS_KEYS>.
KeysDown = $0089

;; The first byte that a reset by command or by a break clears.
FirstCleared = KeysDown

;; <KeysDown>: the next tick doesn't read a column of keys, as this one did.
SKIPS_KEYS = $80

;; <KeysDown>: the bits of the keys in <HeldRows>.
HELD_KEYS = $03

;; The column to read: 1 to 15.
ScannedColumn = $008A

;; Where the next key goes in <HeldRows>: 0 or 1, <NO_KEYS> for the first, or <MOST_KEYS> when there is no room.
FreeHeldKey = $008B

;; <FreeHeldKey> when no key is in <HeldRows>.
NO_KEYS = $80

;; A bit for <ScannedColumn>, <Port4>'s in the high byte and <Port3>'s in the low one: a word.
ColumnSelect = $008C

;; The rows of the column that have a key down and aren't dealt with yet.
RowsDown = $008E

;; The row, as a bit, of each key that is down: two bytes.
HeldRows = $008F

;; The column of each: two bytes.
HeldColumns = $0091

;; <ScanColumn>'s: a modifier's bit in <KeysDown> or its code, a new key's row, or whether both held keys are to be
;; looked at.
ScanWork = $0093

;; While the joysticks are monitored, the hundredths of a second between reports.
JoystickRate = $0094

;; While joystick 0 gives arrow keys, the switches that <ArrowsFromJoystick> last found closed. It shares
;; <JoystickRate>.
ClosedSwitches = JoystickRate

;; Joystick 0's times for <ArrowsFromJoystick>, in tenths of a second: the time to the faster repeat, for left and right
;; and then for up and down; the slower repeat's interval for each; and the faster one's. Six bytes.
RepeatTimes = $0095

;; The buttons, <LEFT_BUTTON> and <RIGHT_BUTTON>, once they have settled: 0 for one that is down.
SettledButtons = $009B

;; The buttons as they were when <ButtonTicks> started.
SeenButtons = $009C

;; The ticks since the buttons changed, from 1, or 0 when they haven't.
ButtonTicks = $009D

;; The same for the joysticks.
StickTicks = $009E

;; <Port4>'s switches once they have settled, 1 for one that is closed: joystick 0's in bits 0 to 3 and joystick 1's
;; in bits 4 to 7, each up, down, left and right. While the mouse has joystick 0's port its bits say nothing.
SettledSticks = $009F

;; The switches as they were when <StickTicks> started.
SeenSticks = $00A0

;; <ArrowsFromJoystick>'s state: <VERTICAL>, <VERTICAL_FAST>, <HORIZONTAL_FAST> and <FIRE_DOWN>.
RepeatState = $00A1

;; <RepeatState>: up and down are being worked out, not left and right.
VERTICAL = $80

;; <RepeatState>: up or down repeats at the faster rate.
VERTICAL_FAST = $40

;; <RepeatState>: left or right does.
HORIZONTAL_FAST = $20

;; <RepeatState>: the computer was told that joystick 0's fire button is down.
FIRE_DOWN = $02

;; The ticks to the next tenth of a second, for left and right and for up and down: two bytes.
TenthTicks = $00A2

;; The joysticks' state for a report: each a byte with <FIRE> and the switches in bits 0 to 3.
JoystickStates = $00A4

;; Joystick 1's.
Joystick1State = JoystickStates + 1

;; <JoystickStates>: the fire button is down.
FIRE = $80

;; <WatchFireButton>'s samples of the button so far. It shares <JoystickStates>.
FireSamples = JoystickStates

;; How many samples <FireSamples> has room for.
SamplesLeft = JoystickStates + 1

;; The tenths of a second to the faster repeat, for left and right and for up and down. It shares <JoystickStates>.
FastCountdown = JoystickStates

;; The tenths of a second to the next arrow at the slower rate: two bytes.
SlowCountdown = $00A6

;; The ticks to the next hundredth of a second, while the joysticks are monitored. It shares <SlowCountdown>.
HundredthTicks = SlowCountdown

;; The hundredths of a second to the next report of monitored joysticks. It shares <SlowCountdown>.
MonitorCountdown = SlowCountdown + 1

;; The tenths of a second to the next arrow at the faster rate: two bytes.
RepeatCountdown = $00A8

;; The buttons that <FollowJoysticks> last put in <JoystickStates>, 1 for one that is down. It shares
;; <RepeatCountdown>.
KnownFire = RepeatCountdown

;; The switches that it last put there. While the joysticks are monitored, the second byte of a report.
KnownSticks = $00A9

;; The rightmost position of the mouse: a word.
RightmostX = $00AA

;; The lowest one, or with <Y_FROM_BOTTOM> the highest: a word.
FarthestY = $00AC

;; The steps of the mouse for a left or right arrow.
ArrowStepsX = $00AE

;; The steps for an up or down arrow.
ArrowStepsY = $00AF

;; The steps from which a movement to a side is reported.
ThresholdX = $00B0

;; The steps from which one up or down is.
ThresholdY = $00B1

;; How far each step to a side moves the mouse's position.
ScaleX = $00B2

;; How far each step up or down does.
ScaleY = $00B3

;; What the buttons do: <ON_PRESS>, <ON_RELEASE> and <AS_KEYS>.
ButtonAction = $00B4

;; <ButtonAction>: pressing one reports the position.
ON_PRESS = $01

;; <ButtonAction>: letting go of one does.
ON_RELEASE = $02

;; <ButtonAction>: they are keys.
AS_KEYS = $04

;; A report of the position: <ButtonChanges> or <UnreportedButtons>, and then <PositionX> and <PositionY>.
PositionRecord = $00B5

;; The mouse's position to the right: a word.
PositionX = $00B6

;; Its position down, or with <Y_FROM_BOTTOM> up: a word.
PositionY = $00B8

;; The bytes in <PositionRecord>.
POSITION_BYTES = 5

;; The mouse's steps to the right since the last left or right arrow.
ArrowMotionX = $00BA

;; Its steps up since the last up or down arrow.
ArrowMotionY = $00BB

;; The mouse's steps to the right that aren't reported: a signed byte.
MotionX = $00BC

;; Its steps down, or with <Y_FROM_BOTTOM> up.
MotionY = $00BD

;; The mouse's two lines for sideways movement, as they last were.
WheelX = $00BE

;; The two for up and down.
WheelY = $00BF

;; The mouse's buttons that are down: <RIGHT_DOWN> and <LEFT_DOWN>.
MouseButtons = $00C0

;; <MouseButtons>: the right one.
RIGHT_DOWN = $02

;; <MouseButtons>: the left one.
LEFT_DOWN = $04

;; What the mouse's buttons did in this round of <MainLoop>: <RIGHT_PRESSED>, <RIGHT_LET_GO>, <LEFT_PRESSED> and
;; <LEFT_LET_GO>.
ButtonChanges = $00C1

;; <ButtonChanges>: the right one went down.
RIGHT_PRESSED = $01

;; <ButtonChanges>: it went up.
RIGHT_LET_GO = $02

;; <ButtonChanges>: the left one went down.
LEFT_PRESSED = $04

;; <ButtonChanges>: it went up.
LEFT_LET_GO = $08

;; What they did since the computer last asked for the position or set it, as in <ButtonChanges>. Only while the
;; position is kept.
UnreportedButtons = $00C2

;; What <ReadWheel> last gave for sideways movement.
WheelStepsX = $00C3

;; What it last gave for up and down.
WheelStepsY = $00C4

;; Work for several routines.
Work1 = $00C5

;; More of it.
Work2 = $00C6

;; More of it.
Work3 = $00C7

;; More of it.
Work4 = $00C8

;; What the mouse does: <MOUSE_ON>, <MOUSE_ARROWS>, <MOUSE_POSITION>, <MOUSE_MOTION>, <REPORTS_FLOW>,
;; <TWO_JOYSTICKS> and <Y_FROM_BOTTOM>.
MouseMode = $00C9

;; <MouseMode>: the mouse is on.
MOUSE_ON = $80

;; <MouseMode>: it gives arrow keys.
MOUSE_ARROWS = $40

;; <MouseMode>: its position is kept.
MOUSE_POSITION = $20

;; <MouseMode>: its movements are reported.
MOUSE_MOTION = $10

;; <MouseMode>: the reports aren't paused.
REPORTS_FLOW = $08

;; <MouseMode>: joystick 0 is in the mouse's port.
TWO_JOYSTICKS = $02

;; <MouseMode>: the mouse's movements up count as positive.
Y_FROM_BOTTOM = $01

;; <MouseMode>: the bits that a command which chooses what the mouse does leaves alone.
MOUSE_KEPT = $0F

;; What the joysticks do: <JOYSTICK0_CHANGED>, <JOYSTICK1_CHANGED>, <JOYSTICKS_ON> and one of <ASKED>, <EVENTS>,
;; <ARROWS>, <MONITORED> and <FIRE_WATCHED>.
JoystickMode = $00CA

;; <JoystickMode>: joystick 0 changed.
JOYSTICK0_CHANGED = $80

;; <JoystickMode>: joystick 1 changed.
JOYSTICK1_CHANGED = $40

;; <JoystickMode>: the joysticks are on.
JOYSTICKS_ON = $20

;; <JoystickMode>: they are reported when the computer asks.
ASKED = $10

;; <JoystickMode>: they are reported when they change.
EVENTS = $08

;; <JoystickMode>: joystick 0 gives arrow keys.
ARROWS = $04

;; <JoystickMode>: they are reported at regular times, and neither the keys nor the mouse are.
MONITORED = $02

;; <JoystickMode>: joystick 1's fire button is reported without a pause.
FIRE_WATCHED = $01

;; The command that is coming in: <COMMAND_READY>, <PARAMETERS_READY>, <SKIPS_BYTES>, <REPORTS_LOST>, <PAUSED> and in
;; <BYTES_LEFT> the parameters it still needs.
CommandState = $00CB

;; <CommandState>: there is a command to run, or to go on with.
COMMAND_READY = $80

;; <CommandState>: all its parameters are here.
PARAMETERS_READY = $40

;; <CommandState>: one of its bytes was lost, so the rest are ignored.
SKIPS_BYTES = $20

;; <CommandState>: a break has started, and reports go nowhere until it ends. <ReceiveError> only leaves it set when the
;; break came in the middle of a command.
REPORTS_LOST = $10

;; <CommandState>: the reports are paused.
PAUSED = $08

;; <CommandState>: the bits that count bytes.
BYTES_LEFT = $07

;; How many bytes of the command are in <CommandBytes>.
CommandLength = $00CC

;; The command and its parameters: seven bytes.
CommandBytes = $00CD

;; The most bytes it holds.
MOST_COMMAND_BYTES = 7

;; The first parameter.
Parameters = CommandBytes + 1

;; The ticks for which a break has lasted, from 1, or 0 for no break.
BreakTicks = $00D4

;; Where the next byte goes in <ReportQueue>.
QueueEnd = $00D5

;; Where the next byte to send is.
QueueStart = $00D6

;; The room in <ReportQueue>, in bytes, and <QUEUE_EMPTY>.
QueueRoom = $00D7

;; <QueueRoom>: the queue is empty.
QUEUE_EMPTY = $80

;; <QueueEnd> as it was when the computer paused the reports: those before it are still sent. When the
;; queue was full it is also <QueueStart>, so none are.
PauseEnd = $00D8

;; The bytes to send, in a ring.
ReportQueue = $00D9

;; The address that a command to load, read or run memory gives: a word.
MemoryAddress = ReportQueue + QUEUE_SIZE

;; The bytes left to load.
MemoryCount = MemoryAddress + 2

;; The memory's last byte, and the bottom of the stack.
StackBottom = $00FF

;; The first address after the memory.
MemoryEnd = StackBottom + 1

; Where each part of the time is in <ClockTime>.

;; The year's last two digits.
CLOCK_YEAR = 0

;; The month, from 1.
CLOCK_MONTH = 1

;; The day, from 1.
CLOCK_DAY = 2

;; The hour, to 23.
CLOCK_HOUR = 3

;; The minute.
CLOCK_MINUTE = 4

;; The second.
CLOCK_SECOND = 5

;; The bytes of the time.
CLOCK_BYTES = 6

; What ReadWheel gives.

;; Bits 0 and 1: how many steps the wheel turned.
WHEEL_STEPS = $03

;; Bit 7: they count as negative.
WHEEL_NEGATIVE = $80

;; Bits 5 and 6: how sure the wheel's direction is, from 0 for one way to <WHEEL_OTHER_WAY> for the other.
WHEEL_WAY = $60

;; What a step adds to <WHEEL_WAY> or takes from it.
WHEEL_WAY_STEP = $20

;; <WHEEL_WAY> after two steps the other way.
WHEEL_OTHER_WAY = $40

;; All that a wheel is remembered by: <WHEEL_WAY> and <WHEEL_NEGATIVE>.
WHEEL_MEMORY = WHEEL_NEGATIVE | WHEEL_WAY

; What a movement did, in Work2.

;; It reached the least a signed byte holds, and lost what was beyond.
LOWEST = $80

;; It reached the most, and lost what was beyond.
HIGHEST = $40

;; It reached the threshold below 0.
FAR_BELOW = $02

;; It reached the threshold above 0.
FAR_ABOVE = $01

;; The least a signed byte holds.
LEAST = $80

;; The most.
MOST = $7F
