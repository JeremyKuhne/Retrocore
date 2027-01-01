; rom: $F000-$FFFF sha256=b2c5c61bac3dbd563206ddf4a4bca14db6d95575fe6892e59fff621e5205311f
; data: $F0BC-$F0BC
; data: $F1FE-$F209
; data: $F2F3-$F2F6
; data: $F311-$F370
; data: $F679-$F680
; data: $F7F5-$F7F5
; data: $F874-$F874
; data: $F87A-$F87D
; data: $F8BA-$F8BA
; data: $F930-$F98F
; data: $FE4A-$FE4A
; data: $FED0-$FEE1
; data: $FF68-$FF68
; data: $FF6E-$FFFF
;; The names of the Atari ST's keyboard's ROM, $F000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu HD6301

;; It reached the threshold above 0.
FAR_ABOVE = 1

;; <JoystickMode>: joystick 1's fire button is reported without a pause.
FIRE_WATCHED = 1

;; <ButtonAction>: pressing one reports the position.
ON_PRESS = 1

;; <Port2>: 1 cuts the mouse and the joysticks off from <Port4>, while its pins select columns.
PORTS_OFF = 1

;; The byte that must follow <RESET_COMMAND>.
RESET_CONFIRMED = 1

;; <ButtonChanges>: the right one went down.
RIGHT_PRESSED = 1

;; <MouseMode>: the mouse's movements up count as positive.
Y_FROM_BOTTOM = 1

;; It reached the threshold below 0.
FAR_BELOW = 2

;; <RepeatState>: the computer was told that joystick 0's fire button is down.
FIRE_DOWN = 2

;; <Port2>: the left mouse button or joystick 0's fire button, 0 when it is down.
LEFT_BUTTON = 2

;; <JoystickMode>: they are reported at regular times, and neither the keys nor the mouse are.
MONITORED = 2

;; The keys other than Control, Shift and Alternate that can be down at once.
MOST_KEYS = 2

;; <ButtonAction>: letting go of one does.
ON_RELEASE = 2

;; <MouseButtons>: the right one.
RIGHT_DOWN = 2

;; <ButtonChanges>: it went up.
RIGHT_LET_GO = 2

;; <MouseMode>: joystick 0 is in the mouse's port.
TWO_JOYSTICKS = 2

;; Bits 0 and 1: how many steps the wheel turned.
WHEEL_STEPS = 3

;; <JoystickMode>: joystick 0 gives arrow keys.
ARROWS = 4

;; <ButtonAction>: they are keys.
AS_KEYS = 4

;; <MouseButtons>: the left one.
LEFT_DOWN = 4

;; <ButtonChanges>: the left one went down.
LEFT_PRESSED = 4

;; <Port2>: the right mouse button or joystick 1's fire button, 0 when it is down.
RIGHT_BUTTON = 4

;; The columns 1 to 4, before this one, have one each of Control, the Shifts and Alternate, and 2 to 4 a key in row 0.
FIRST_FULL_COLUMN = 5

;; <CommandState>: the bits that count bytes.
BYTES_LEFT = 7

;; The first command in <CommandRoutines>.
FIRST_COMMAND = 7

;; <JoystickMode>: they are reported when they change.
EVENTS = 8

;; <ButtonChanges>: it went up.
LEFT_LET_GO = 8

;; <CommandState>: the reports are paused.
PAUSED = 8

;; <MouseMode>: the reports aren't paused.
REPORTS_FLOW = 8

;; What <ButtonTicks>, which starts at 1, has counted to when the buttons are looked at again after a change.
BUTTON_TICKS = 10

;; <JoystickMode>: they are reported when the computer asks.
ASKED = 16

;; <MouseMode>: its movements are reported.
MOUSE_MOTION = 16

;; <CommandState>: a break has started, and reports go nowhere until it ends. <ReceiveError> only leaves it set when the
;; break came in the middle of a command.
REPORTS_LOST = 16

;; <RepeatState>: left or right does.
HORIZONTAL_FAST = 32

;; <JoystickMode>: the joysticks are on.
JOYSTICKS_ON = 32

;; <MouseMode>: its position is kept.
MOUSE_POSITION = 32

;; <CommandState>: one of its bytes was lost, so the rest are ignored.
SKIPS_BYTES = 32

;; It reached the most, and lost what was beyond.
HIGHEST = 64

;; <JoystickMode>: joystick 1 changed.
JOYSTICK1_CHANGED = 64

;; <MouseMode>: it gives arrow keys.
MOUSE_ARROWS = 64

;; <CommandState>: all its parameters are here.
PARAMETERS_READY = 64

;; <RepeatState>: up or down repeats at the faster rate.
VERTICAL_FAST = 64

;; <WHEEL_WAY> after two steps the other way.
WHEEL_OTHER_WAY = 64

;; Bits 5 and 6: how sure the wheel's direction is, from 0 for one way to <WHEEL_OTHER_WAY> for the other.
WHEEL_WAY = 96

;; What <TenthTicks> starts at, for a tenth of a second. The tick that finds 0 starts it again, so it takes 101 of the
;; ticks that <TimerInterrupt> counts, which leaves out about one in 65 while there are two joysticks.
TENTH_TICKS = 100

;; <CommandState>: there is a command to run, or to go on with.
COMMAND_READY = 128

;; <JoystickStates>: the fire button is down.
FIRE = 128

;; <JoystickMode>: joystick 0 changed.
JOYSTICK0_CHANGED = 128

;; The bit of a key's code that says it went up.
KEY_UP = 128

;; It reached the least a signed byte holds, and lost what was beyond.
LOWEST = 128

;; <MouseMode>: the mouse is on.
MOUSE_ON = 128

;; <FreeHeldKey> when no key is in <HeldRows>.
NO_KEYS = 128

;; <QueueRoom>: the queue is empty.
QUEUE_EMPTY = 128

;; The command that resets the program, if <RESET_CONFIRMED> follows.
RESET_COMMAND = 128

;; <KeysDown>: the next tick doesn't read a column of keys, as this one did.
SKIPS_KEYS = 128

;; <RepeatState>: up and down are being worked out, not left and right.
VERTICAL = 128

;; Bit 7: they count as negative.
WHEEL_NEGATIVE = 128

;; <WarmMark>'s value.
WARM = 170

;; What is sent after the tests: the program's version. IKBD85 has $F0 for the first release and $F1 for a second.
VERSION = 241

;; The first byte of the answer to <ReadMemory> or an inquiry.
STATUS_REPORT = 246

;; The microseconds from one timer interrupt to the next.
TICK = 1000

;; Which of port 1's pins are outputs: none.
Port1Direction = $00

;; Which of port 2's pins are outputs: <PORTS_OFF>'s.
Port2Direction = $01

;; Port 1: the rows of the keys, 0 where a key of a selected column is down.
Port1 = $02

;; Port 2: <PORTS_OFF>, the two buttons and the serial line.
Port2 = $03

;; Which of port 3's pins are outputs: all.
Port3Direction = $04

;; Which of port 4's pins are outputs: all while the keys are read, and otherwise none.
Port4Direction = $05

;; Port 3: keyboard columns 1 to 7, bits 1 to 7, selected by a 0.
Port3 = $06

;; Port 4: keyboard columns 8 to 15 while the keys are read, and otherwise the switches of the mouse or joystick 0
;; (bits 0 to 3) and joystick 1 (bits 4 to 7).
Port4 = $07

;; The timer's control and status.
TimerStatus = $08

;; The timer's counter, which goes up once a microsecond.
TimerCount = $09

;; The count at which the timer interrupts.
TimerCompare = $0B

;; The serial line's speed and format.
SerialRate = $10

;; The serial line's control and status.
SerialStatus = $11

;; The byte the serial line received.
SerialReceived = $12

;; The byte for the serial line to send.
SerialToSend = $13

;; The first byte of the memory.
MemoryStart = $80

;; The milliseconds to the clock's next second: a word.
SecondCountdown = $80

;; The time: the year, month, day, hour, minute and second, each two decimal digits. A month of 0 stops the clock.
ClockTime = $82

;; The month, in <ClockTime>.
ClockMonth = $83

;; The day, in <ClockTime>.
ClockDay = $84

;; <WARM> while <ClockTime> is worth keeping when the program starts again.
WarmMark = $88

;; The first byte that a reset by command or by a break clears.
FirstCleared = $89

;; What is down: bits 0 and 1 for each of the keys in <HeldRows>, bits 2 to 5 for Control, the left Shift, Alternate and
;; the right Shift, and <SKIPS_KEYS>.
KeysDown = $89

;; The column to read: 1 to 15.
ScannedColumn = $8A

;; Where the next key goes in <HeldRows>: 0 or 1, <NO_KEYS> for the first, or <MOST_KEYS> when there is no room.
FreeHeldKey = $8B

;; A bit for <ScannedColumn>, <Port4>'s in the high byte and <Port3>'s in the low one: a word.
ColumnSelect = $8C

;; The rows of the column that have a key down and aren't dealt with yet.
RowsDown = $8E

;; The row, as a bit, of each key that is down: two bytes.
HeldRows = $8F

;; The column of each: two bytes.
HeldColumns = $91

;; <ScanColumn>'s: a modifier's bit in <KeysDown> or its code, a new key's row, or whether both held keys are to be
;; looked at.
ScanWork = $93

;; While joystick 0 gives arrow keys, the switches that <ArrowsFromJoystick> last found closed. It shares
;; <JoystickRate>.
ClosedSwitches = $94

;; While the joysticks are monitored, the hundredths of a second between reports.
JoystickRate = $94

;; Joystick 0's times for <ArrowsFromJoystick>, in tenths of a second: the time to the faster repeat, for left and right
;; and then for up and down; the slower repeat's interval for each; and the faster one's. Six bytes.
RepeatTimes = $95

;; The buttons, <LEFT_BUTTON> and <RIGHT_BUTTON>, once they have settled: 0 for one that is down.
SettledButtons = $9B

;; The buttons as they were when <ButtonTicks> started.
SeenButtons = $9C

;; The ticks since the buttons changed, from 1, or 0 when they haven't.
ButtonTicks = $9D

;; The same for the joysticks.
StickTicks = $9E

;; <Port4>'s switches once they have settled, 1 for one that is closed: joystick 0's in bits 0 to 3 and joystick 1's
;; in bits 4 to 7, each up, down, left and right. While the mouse has joystick 0's port its bits say nothing.
SettledSticks = $9F

;; The switches as they were when <StickTicks> started.
SeenSticks = $A0

;; <ArrowsFromJoystick>'s state: <VERTICAL>, <VERTICAL_FAST>, <HORIZONTAL_FAST> and <FIRE_DOWN>.
RepeatState = $A1

;; The ticks to the next tenth of a second, for left and right and for up and down: two bytes.
TenthTicks = $A2

;; The tenths of a second to the faster repeat, for left and right and for up and down. It shares <JoystickStates>.
FastCountdown = $A4

;; <WatchFireButton>'s samples of the button so far. It shares <JoystickStates>.
FireSamples = $A4

;; The joysticks' state for a report: each a byte with <FIRE> and the switches in bits 0 to 3.
JoystickStates = $A4

;; Joystick 1's.
Joystick1State = $A5

;; How many samples <FireSamples> has room for.
SamplesLeft = $A5

;; The ticks to the next hundredth of a second, while the joysticks are monitored. It shares <SlowCountdown>.
HundredthTicks = $A6

;; The tenths of a second to the next arrow at the slower rate: two bytes.
SlowCountdown = $A6

;; The hundredths of a second to the next report of monitored joysticks. It shares <SlowCountdown>.
MonitorCountdown = $A7

;; The buttons that <FollowJoysticks> last put in <JoystickStates>, 1 for one that is down. It shares
;; <RepeatCountdown>.
KnownFire = $A8

;; The tenths of a second to the next arrow at the faster rate: two bytes.
RepeatCountdown = $A8

;; The switches that it last put there. While the joysticks are monitored, the second byte of a report.
KnownSticks = $A9

;; The rightmost position of the mouse: a word.
RightmostX = $AA

;; The lowest one, or with <Y_FROM_BOTTOM> the highest: a word.
FarthestY = $AC

;; The steps of the mouse for a left or right arrow.
ArrowStepsX = $AE

;; The steps for an up or down arrow.
ArrowStepsY = $AF

;; The steps from which a movement to a side is reported.
ThresholdX = $B0

;; The steps from which one up or down is.
ThresholdY = $B1

;; How far each step to a side moves the mouse's position.
ScaleX = $B2

;; How far each step up or down does.
ScaleY = $B3

;; What the buttons do: <ON_PRESS>, <ON_RELEASE> and <AS_KEYS>.
ButtonAction = $B4

;; A report of the position: <ButtonChanges> or <UnreportedButtons>, and then <PositionX> and <PositionY>.
PositionRecord = $B5

;; The mouse's position to the right: a word.
PositionX = $B6

;; Its position down, or with <Y_FROM_BOTTOM> up: a word.
PositionY = $B8

;; The mouse's steps to the right since the last left or right arrow.
ArrowMotionX = $BA

;; Its steps up since the last up or down arrow.
ArrowMotionY = $BB

;; The mouse's steps to the right that aren't reported: a signed byte.
MotionX = $BC

;; Its steps down, or with <Y_FROM_BOTTOM> up.
MotionY = $BD

;; The mouse's two lines for sideways movement, as they last were.
WheelX = $BE

;; The two for up and down.
WheelY = $BF

;; The mouse's buttons that are down: <RIGHT_DOWN> and <LEFT_DOWN>.
MouseButtons = $C0

;; What the mouse's buttons did in this round of <MainLoop>: <RIGHT_PRESSED>, <RIGHT_LET_GO>, <LEFT_PRESSED> and
;; <LEFT_LET_GO>.
ButtonChanges = $C1

;; What they did since the computer last asked for the position or set it, as in <ButtonChanges>. Only while the
;; position is kept.
UnreportedButtons = $C2

;; What <ReadWheel> last gave for sideways movement.
WheelStepsX = $C3

;; What it last gave for up and down.
WheelStepsY = $C4

;; Work for several routines.
Work1 = $C5

;; More of it.
Work2 = $C6

;; More of it.
Work3 = $C7

;; More of it.
Work4 = $C8

;; What the mouse does: <MOUSE_ON>, <MOUSE_ARROWS>, <MOUSE_POSITION>, <MOUSE_MOTION>, <REPORTS_FLOW>,
;; <TWO_JOYSTICKS> and <Y_FROM_BOTTOM>.
MouseMode = $C9

;; What the joysticks do: <JOYSTICK0_CHANGED>, <JOYSTICK1_CHANGED>, <JOYSTICKS_ON> and one of <ASKED>, <EVENTS>,
;; <ARROWS>, <MONITORED> and <FIRE_WATCHED>.
JoystickMode = $CA

;; The command that is coming in: <COMMAND_READY>, <PARAMETERS_READY>, <SKIPS_BYTES>, <REPORTS_LOST>, <PAUSED> and in
;; <BYTES_LEFT> the parameters it still needs.
CommandState = $CB

;; How many bytes of the command are in <CommandBytes>.
CommandLength = $CC

;; The command and its parameters: seven bytes.
CommandBytes = $CD

;; The first parameter.
Parameters = $CE

;; The ticks for which a break has lasted, from 1, or 0 for no break.
BreakTicks = $D4

;; Where the next byte goes in <ReportQueue>.
QueueEnd = $D5

;; Where the next byte to send is.
QueueStart = $D6

;; The room in <ReportQueue>, in bytes, and <QUEUE_EMPTY>.
QueueRoom = $D7

;; <QueueEnd> as it was when the computer paused the reports: those before it are still sent. When the
;; queue was full it is also <QueueStart>, so none are.
PauseEnd = $D8

;; The bytes to send, in a ring.
ReportQueue = $D9

;; The address that a command to load, read or run memory gives: a word.
MemoryAddress = $EE

;; The bytes left to load.
MemoryCount = $F0

;; The memory's last byte, and the bottom of the stack.
StackBottom = $FF

;; The first address after the memory.
MemoryEnd = $0100

;; Starts the program at power-on: waits for the line to be idle, tests the memory and the ROM, reports a key that is
;; stuck, sends <VERSION>, clears the memory, sets the modes to their defaults and goes to <MainLoop>.
;;
;; A test that fails starts over, without end, so a faulty controller is silent. IKBD85 says that the codes of all the
;; stuck keys are sent, but only the first one found is.
Reset = $F000

;; Goes round without end: runs a command that is ready, follows the mouse if it is on, and then the joysticks.
MainLoop = $F13A

;; Reads the buttons and <Port4>'s switches. When the buttons change, they are looked at again when <ButtonTicks> has
;; counted to <BUTTON_TICKS>, and a button that still is as it was when they changed has settled.
;; Out: A = the switches, 0 for one that is closed, SettledButtons = the buttons
ReadInputs = $F186

;; Reads a column of keys, the end of every second <TimerInterrupt>, and queues a code for each key that went down or
;; up. The mouse and the joysticks are cut off meanwhile, as <Port4> then selects columns.
;;
;; Control, the Shifts and Alternate each have a bit in <KeysDown>, so all of them can be down at once. Of the other
;; keys only <MOST_KEYS> can: a third one goes unnoticed until one of the two is let go.
ScanColumn = $F1B7

;; Works out where the next key goes in <HeldRows>.
;; In: B = <KeysDown>
;; Out: B = <FreeHeldKey>, FreeHeldKey = the place
;; Keeps: A
FindRoom = $F2E8

;; Gives the code of a key in <ScannedColumn>.
;; In: A = its row, as a bit
;; Out: A = the code
KeyCode = $F2F7

;; Follows the mouse: works out its steps and what its buttons did, and hands them on by <MouseMode>. <MainLoop> goes
;; on at its AfterMouse from there.
;; In: A = <Port4>'s switches
FollowMouse = $F371

;; Works out how far one of the mouse's wheels turned from its two lines, of which one changes at each step.
;;
;; The first step after a wheel turns around doesn't count. But if it turns back at once the step back does, so a wheel
;; that trembles on an edge moves on in its last direction. When both lines changed, two steps have gone by, and they
;; are taken to be in the last direction.
;; In: A = the lines, X = where they are kept (<WheelX> or <WheelY>), B = what this last gave for the wheel,
;;   Work4 = 0 for <WheelX> and 1 for <WheelY>
;; Out: A = the steps (<WHEEL_STEPS>, with <WHEEL_NEGATIVE> and <WHEEL_WAY>)
ReadWheel = $F3E3

;; Moves the mouse's position, and reports it if a button did what <ButtonAction> asks for. Goes back to <MainLoop>.
MovePosition = $F439

;; Moves one coordinate of the mouse's position, from 0 to a limit.
;;
;; A step moves it by the scale. IKBD85 describes the scale the other way round, as the steps that move it by 1. The
;; second of two steps moves it by the new coordinate's high byte instead, which is in A by then.
;; In: B = the wheel's steps (from <ReadWheel>), X = the coordinate, A = its scale, <Work1> and <Work2> = the limit
MoveCoordinate = $F488

;; Adds the mouse's steps to those that aren't reported, and reports them when there are enough. Goes back to
;; <MainLoop>.
;;
;; While the reports flow, that is when a movement has reached its threshold and the queue is empty, when it can't grow,
;; or when a button changed. While they are paused, only a movement that can't grow or a button gives one. When the
;; buttons are keys (<AS_KEYS>) a change of one gives a key's code and no report. While the reports are paused and a
;; movement has reached its threshold, it gives a report and then the code.
ReportMotion = $F4BA

;; Adds the mouse's steps to those since the last arrow, and says whether they reach the next.
;; In: B = the wheel's steps (from <ReadWheel>), X = <ArrowMotionX> or <ArrowMotionY>, Work1 = the steps for an arrow
;; Out: Work2 = <LOWEST>, <HIGHEST>, <FAR_BELOW> and <FAR_ABOVE>, as they apply
AddArrowMotion = $F5A8

;; Turns the mouse's movements into arrow keys, one each time it has gone as far as the computer asked, and its buttons
;; into keys. Goes back to <MainLoop>.
SendArrows = $F5EB

;; Sends the mouse's buttons that changed as keys. Goes back to <MainLoop>.
SendButtons = $F62B

;; Sends a key of the mouse's: an arrow going down and up, or a button's code.
;; In: B = the key: UP, DOWN, RIGHT, LEFT, LEFT_PRESS, RIGHT_PRESS, LEFT_RELEASE or RIGHT_RELEASE
SendMouseKey = $F656

.scope SendMouseKey

;; The codes.
Codes = $F679

.endscope


;; Follows the joysticks: takes a change once the switches have settled, and then does what <JoystickMode> says. Goes
;; back to <MainLoop>.
;; In: A = <Port4>'s switches, 0 for one that is closed
FollowJoysticks = $F681

;; Turns joystick 0's switches into arrow keys that repeat, by <RepeatTimes>, and its fire button into the left
;; button's key. Goes back to <MainLoop>.
;;
;; An arrow is sent when a switch closes, and again at the slower rate until the time to the faster one has passed. It
;; works out left and right first, with X as 0, and then up and down with X as 1. IKBD85 gives joystick 1's button a
;; key too, but nothing here looks at joystick 1.
ArrowsFromJoystick = $F7A6

;; Takes one sample of joystick 1's fire button, 1 when it is down, and sends each eight as a byte, the first in bit 7.
;; Nothing is taken until the queue is empty. Goes back to <MainLoop>.
WatchFireButton = $F8A2

;; Runs the command in <CommandBytes>, or goes on with one that waited for its parameters. One that is neither
;; $80 nor in <CommandRoutines> is ignored. So is an inquiry while the reports are paused, or the joysticks monitored.
RunCommand = $F8D4

;; Ends a command, and a pause of the reports with it. It is also the command that only does that ($11).
ResumeReports = $F91B

;; Ends a command, so that the next byte starts another.
CommandDone = $F929

;; The routines of commands $07 to $22 and then of inquiries $87 to $9A, each a word with its high byte first, and 0
;; for none.
CommandRoutines = $F930

;; Starts the program again, keeping the time ($80, and then <RESET_CONFIRMED>). Another byte than that is ignored.
;;
;; But <NeedParameters> leaves the parameters' count in <BYTES_LEFT>, and nothing here clears it. If the next
;; command takes any it runs at its first byte, with what earlier commands left in <CommandBytes>.
ResetCommand = $F990

;; Pauses the reports ($13) after those that are in the queue. The next command to run ends the pause, but not an
;; inquiry, <LoadMemory>, another $13, or one that is refused.
PauseReports = $F9AF

;; Reports the joysticks when they change ($14).
SetJoystickEvents = $F9C1

;; Reports the joysticks when the computer asks ($15).
SetJoystickAsked = $F9C5

;; Reports both joysticks now ($16), while they are reported when they change or when asked.
AskJoysticks = $F9CC

;; Reports both joysticks at regular times, and neither the keys nor the mouse ($17, and the hundredths of a second
;; between reports).
MonitorJoysticks = $F9F3

;; Reports joystick 1's fire button without a pause ($18). Keys are reported too, as <TimerInterrupt>'s test for this
;; mode doesn't work.
SetFireWatch = $FA12

;; Turns joystick 0 into arrow keys ($19, and the six bytes of <RepeatTimes>).
SetJoystickArrows = $FA21

;; Turns the joysticks off ($1A).
TurnJoysticksOff = $FA41

;; Forgets what the joysticks did, and gives joystick 0 the mouse's port.
StartJoysticks = $FA47

;; Sets the time ($1B, and the six bytes of <ClockTime>).
;;
;; A byte with a digit above 9 leaves its part of the time as it is.
SetClock = $FA5B

;; Reports the time ($1C).
AskClock = $FA95

;; Sets what the mouse's buttons do ($07, and <ButtonAction>).
SetButtonAction = $FAA4

;; Reports the mouse's movements ($08).
SetMotionReports = $FAB9

;; Keeps the mouse's position ($09, and the bytes of <RightmostX> and <FarthestY>).
;;
;; IKBD85 says that this also resets the position, but the position stays as it was.
SetMousePosition = $FACB

;; Turns the mouse's movements into arrow keys ($0A, <ArrowStepsX> and <ArrowStepsY>).
SetMouseArrows = $FAE8

;; Sets how far the mouse must go for a report ($0B, <ThresholdX> and <ThresholdY>).
SetThreshold = $FB0B

;; Sets how far a step moves the mouse's position, as <MoveCoordinate> has it ($0C, <ScaleX> and <ScaleY>).
SetScale = $FB25

;; Reports the mouse's position ($0D), if it is kept, and what the buttons did since this was last asked.
AskPosition = $FB39

;; Sets the mouse's position ($0E, a byte of 0, and the bytes of <PositionX> and <PositionY>), and keeps it from then
;; on, whatever the mouse did before. While joystick 0 has the mouse's port the mouse isn't followed.
LoadPosition = $FB5F

;; Counts the mouse's movements up as positive ($0F).
SetBottomOrigin = $FB7C

;; Counts its movements down as positive ($10).
SetTopOrigin = $FB82

;; Turns the mouse off ($12).
TurnMouseOff = $FB88

;; Notes how the mouse's lines and buttons are, so that only what they do from now on counts.
NoteMouse = $FB8E

;; Gives the mouse its port, and forgets what joystick 0 did there. If the joysticks gave arrows or were monitored,
;; joystick 1 goes back to being reported when it changes.
GiveMousePort = $FBAF

;; Puts bytes in the microcomputer's memory ($20, <MemoryAddress>, their count, and the bytes).
;;
;; It takes them itself, with the timer's interrupts off, and gives up when one is about 82 milliseconds late. IKBD85
;; allows 20.
;;
;; A byte of 0 is never loaded: <CommandLength> is 0 before each byte, so <ReceiveByte> takes a 0 for no command, and
;; the bytes after it go one place too early.
;;
;; It returns without <CommandDone>, so <CommandLength> isn't cleared: it is 1 after the last byte, and the byte that
;; comes next is taken as the second one of a command whose first is that last byte. With a count of 0 the command stays
;; in <CommandBytes> and runs again at each byte, until there is no room for more. Then only a
;; break that resets the program or power-on helps.
LoadMemory = $FBD4

;; Reports six bytes of the microcomputer's memory ($21, and <MemoryAddress>).
ReadMemory = $FC16

;; Calls a routine in the microcomputer's memory ($22, and <MemoryAddress>), with the timer's interrupts off.
RunMemory = $FC3B

;; Tells what the buttons do ($87).
TellButtonAction = $FC59

;; Tells what the mouse does ($88 to $8A).
TellMouseMode = $FC62

;; Tells the thresholds ($8B).
TellThreshold = $FC83

;; Tells the scales ($8C).
TellScale = $FC8C

;; Tells which way up and down count ($8F and $90).
TellOrigin = $FC95

;; Tells whether the mouse is on ($92).
TellMouseOn = $FCA2

;; Tells what the joysticks do ($94, $95 and $99).
TellJoystickMode = $FCAE

;; Tells whether the joysticks are on ($9A).
TellJoysticksOn = $FCC9

;; Sends an inquiry's answer that is one byte.
;; In: A = the byte
SendShortAnswer = $FCD5

;; Sends an inquiry's answer: <STATUS_REPORT>, the command, its parameters and zeros, eight bytes in all.
;; In: A = the command, X = its parameters, B = their count and 1 more
SendAnswer = $FCD7

;; Checks whether a command's parameters have come. If not, <RunCommand> comes to the command again when they have.
;; It turns the serial line's interrupts for received bytes off, and the caller or <CommandDone> turns them on again.
;; In: B = the command's bytes, itself included
;; Out: carry = set if they have, with <CommandState>'s <BYTES_LEFT> the parameters' count, and clear if not
NeedParameters = $FCFE

;; Copies a command's parameters.
;; In: X = where to, <CommandState>'s <BYTES_LEFT> = their count, at least 1
;; Out: X = after them, B = their count, <CommandState>'s <BYTES_LEFT> = 0
TakeParameters = $FD1E

;; Puts a report in the queue, if it has room for all of it, and starts to send it if nothing is being sent. The caller
;; has turned interrupts off, or is one.
;; In: A = the first byte, X = the others, B = their count
;; Out: carry = set if it went in the queue and clear if there wasn't room. While reports are lost it doesn't say.
QueueReport = $FD34

;; Sends the next byte of the queue, if the serial line has room for it and the reports aren't paused at it.
SendByte = $FD68

;; The timer's interrupt, each <TICK>: keeps the time, resets the program after a long break, counts the waits, and
;; every second time reads a column of keys.
TimerInterrupt = $FD9D

;; The serial line's interrupt: takes a byte that came, deals with an error, or sends the queue's next byte.
SerialInterrupt = $FEE2

;; Puts the byte that came in <CommandBytes>, and says when there is a command to run. A 0 where a command would be is
;; no command.
ReceiveByte = $FF04

;; Deals with a byte that was lost or that has no stop bit. If the line isn't idle this is taken to be a break, and
;; <TimerInterrupt> starts to count its ticks. The rest of a command that was coming in is ignored.
ReceiveError = $FF40

;; A byte that makes the ROM add up to what <Reset> expects.
SumByte = $FF6E

;; What the ROM has where the program doesn't use it, and its sum doesn't count it.
Unused = $FF6F

;; The addresses at which interrupts and power-on start the microcomputer, each a word with its high byte first. Those
;; of the interrupts that aren't used start the program again.
Vectors = $FFF0

