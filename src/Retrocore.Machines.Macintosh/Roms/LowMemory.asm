; retrocore: style=strict
;; The Macintosh system's low-memory globals
;;
;; The variables that the ROM and the System keep below the system heap, by the names and at the addresses of *Inside
;; Macintosh*, Volume III's appendix D (INSIDEMAC3) and Volume IV's appendix C (INSIDEMAC4). The descriptions are
;; Retrocore's. Where no size is given, the variable is a long, most often the address of what is described or a handle
;; to it. A program should ask the Toolbox for what a routine gives, as later systems move some of these. The 128K
;; ROM's own, from $0B00 to $0BFF, are left out: the 64K ROM's system heap starts at $0B00.

.cpu M68000

; Exceptions, memory and the screen.

;; The screen's pixels to the inch, down: a word.
ScrVRes = $0102

;; The screen's pixels to the inch, across: a word.
ScrHRes = $0104

;; The address after RAM's last byte.
MemTop = $0108

;; The address after the jump table, where the memory above the application's globals ends.
BufPtr = $010C

;; The end of the application's heap zone.
HeapEnd = $0114

;; The heap zone in use, the system's or the application's.
TheZone = $0118

;; The unit table, a handle to each device driver's control entry.
UTableBase = $011C

;; How far the application's heap may grow toward the stack.
ApplLimit = $0130

; Events, time and interrupts.

;; The events that may be posted, a bit for each kind: a word.
SysEvtMask = $0144

;; The event queue's header, 10 bytes.
EventQueue = $014A

;; The random number generator's seed for the system: a long.
RndSeed = $0156

;; Zero keeps the desk accessories from taking events: a byte.
SEvtEnb = $015C

;; The header of the queue of vertical retrace tasks, 10 bytes.
VBLQueue = $0160

;; Vertical retraces since the system started, about 60 a second: a long.
Ticks = $016A

;; Ticks a key is held before it repeats: a word.
KeyThresh = $018E

;; Ticks between a held key's repeats: a word.
KeyRepThresh = $0190

;; Handlers of the VIA's level 1 interrupts, eight addresses.
Lvl1DT = $0192

;; Handlers of the SCC's level 2 interrupts, eight addresses.
Lvl2DT = $01B2

;; The VIA's base address.
;; Also: VIA (INSIDEMAC3)
ViaAddress = $01D4

;; The SCC's base address for reads.
SCCRd = $01D8

;; The SCC's base address for writes.
SCCWr = $01DC

;; 20 bytes for any routine to use for a moment.
Scratch20 = $01E4

; Parameter RAM's copy.

;; Whether the clock chip's parameter RAM held good settings: a byte. The copy starts here.
;; Also: SysParam (INSIDEMAC3)
SPValid = $01F8

;; The AppleTalk node to try first on the modem port: a byte.
SPATalkA = $01F9

;; The AppleTalk node to try first on the printer port: a byte.
SPATalkB = $01FA

;; What each serial port is used for: a byte.
SPConfig = $01FB

;; The modem port's setup: a word.
SPPortA = $01FC

;; The printer port's setup: a word.
SPPortB = $01FE

;; When the alarm goes off: a long.
SPAlarm = $0200

;; The application font's number, less 1: a word.
SPFont = $0204

;; The key repeat's threshold and rate: a byte.
SPKbd = $0206

;; Where the printer is connected: a byte.
SPPrint = $0207

;; The speaker's volume, as set: a byte.
SPVolCtl = $0208

;; The double click's and the caret's times: a byte.
SPClikCaret = $0209

;; The mouse's scaling, the startup drive and the menu's blinks: a byte.
SPMisc2 = $020B

;; Seconds since the start of 1904: a long.
Time = $020C

; Files, sound and the system.

;; The reference number of the startup volume, or of its System Folder's working directory with the 128K ROM: a word.
BootDrive = $0210

;; The volume Standard File shows, its reference number negated: a word.
SFSaveDisk = $0214

;; The Memory Manager's last result, which MemError gives: a word.
MemErr = $0220

;; The speaker's volume now, in the low three bits: a byte.
SdVolume = $0260

;; The four-tone synthesizer's record.
SoundPtr = $0262

;; The free-form synthesizer's buffer.
SoundBase = $0266

;; The amplitude in the 740-byte sound buffer: a byte.
SoundLevel = $027F

;; The square wave synthesizer's count: a word.
CurPitch = $0280

;; What has serial port B now: a byte.
PortBUse = $0291

;; The system's heap zone.
SysZone = $02A6

;; The application's heap zone.
ApplZone = $02AA

;; The ROM's first address, which the trap table's ROM entries are offsets from.
ROMBase = $02AE

;; What the trap table's RAM entries are offsets from.
RAMBase = $02B2

;; The table the system error alert is drawn from.
DSAlertTab = $02BA

;; Handlers of the SCC's external and status interrupts, four addresses.
ExtStsDT = $02BE

;; AppleTalk's variables.
ABusVars = $02D8

;; The Finder's file name, a length byte and up to 15 characters.
FinderName = $02E0

;; The most ticks between a double click's clicks: a long.
DoubleTime = $02F0

;; Ticks between the caret's blinks: a long.
CaretTime = $02F4

;; Zero stops GetNextEvent from acting on Command-Shift-number: a byte.
ScrDmpEnb = $02F8

;; The file tags of the last block read: the file's number, a long.
BufTgFNum = $02FC

;; The file tags' flags, with $02 for a resource fork: a word.
BufTgFFlg = $0300

;; The file tags' block number in the file: a word.
BufTgFBkNum = $0302

;; The file tags' time of last change: a long.
BufTgDate = $0304

;; The header of the queue of drives, 10 bytes.
DrvQHdr = $0308

;; The constant $00FFFFFF, the mask of an address's bits.
Lo3Bytes = $031A

;; The least room to leave the stack: a long.
MinStack = $031E

;; The room the stack is given at first: a long.
DefltStack = $0322

;; The handle a grow zone function must leave where it is.
GZRootHnd = $0328

;; The file control blocks.
FCBSPtr = $034E

;; The default volume's control block.
DefVCBPtr = $0352

;; The header of the queue of volume control blocks, 10 bytes.
VCBQHdr = $0356

;; The header of the queue of File Manager calls, 10 bytes.
FSQHdr = $0360

;; The directory last opened, by its ID: a long.
CurDirStore = $0398

;; The hook of a file system other than the ROM's.
ToExtFS = $03F2

;; The bytes in a file control block, or -1 without the hierarchical file system: a word.
FSFCBLen = $03F6

;; The system error alert's rectangle, 8 bytes.
DSAlertRect = $03F8

; The application and its input.

;; The screen buffer's address.
ScrnBase = $0824

;; Whether events are being recorded or played back: a word.
JournalFlag = $08DE

;; A handle to a list of the font width tables used lately.
WidthListHand = $08E4

;; The journaling driver's reference number: a word.
JournalRef = $08E8

;; The mouse speed above which the pointer moves twice as far: a word.
CrsrThresh = $08EC

;; A driver's way to its next byte to send, the Fetch routine's address.
JFetch = $08F4

;; A driver's way to keep a byte received, the Stash routine's address.
JStash = $08F8

;; A driver's way to finish a request, the IODone routine's address.
JIODone = $08FC

;; The application's resource file: a word.
CurApRefNum = $0900

;; What A5 holds, between the application's globals and its parameters.
CurrentA5 = $0904

;; Where the stack starts, just under the application's globals.
CurStackBase = $0908

;; The application's name, a length byte and up to 31 characters.
CurApName = $0910

;; How far the jump table is past where A5 points: a word.
CurJTOffset = $0934

;; The screen and sound buffers Launch or Chain was asked for: a word.
CurPageOption = $0936

;; The Printing Manager's last result: a word.
PrintErr = $0944

; Scrap and fonts.

;; The desk scrap's size: a long.
ScrapSize = $0960

;; A handle to the desk scrap, when it is in memory.
ScrapHandle = $0964

;; Changes each time the scrap is emptied: a word.
ScrapCount = $0968

;; Whether the scrap is in memory or on disk: a word.
ScrapState = $096A

;; The address of the scrap file's name, which starts with its length.
ScrapName = $096C

;; A handle to the system font's record.
ROMFont0 = $0980

;; The application font's number: a word.
ApFontID = $0984

; Windows.

;; 8 bytes for a Toolbox routine to use for a moment.
ToolScratch = $09CE

;; The front window, the first in the list.
WindowList = $09D6

;; Whether to post update events: a word.
SaveUpdate = $09DA

;; Whether to clear a window to white before its update event: a word.
PaintWhite = $09DC

;; The Window Manager's port, the whole screen.
WMgrPort = $09DE

;; A handle to a window's structure region as it was.
OldStructure = $09E6

;; A handle to a window's content region as it was.
OldContent = $09EA

;; A handle to the desktop's region.
GrayRgn = $09EE

;; A handle to a window's visible region, kept while it is updated.
SaveVisRgn = $09F2

;; A routine to call while a window, a region or a control is dragged.
DragHook = $09F6

;; 8 bytes for any routine to use for a moment.
Scratch8 = $09FA

;; The constant $00010001, the point (1,1).
OneOne = $0A02

;; The constant $FFFFFFFF.
MinusOne = $0A06

; Menus and the desktop.

;; A handle to the menu bar's list of menus.
MenuList = $0A1C

;; The menu of the desk accessory the menu bar belongs to, or 0: a word.
MBarEnable = $0A20

;; How many times a chosen item blinks: a word.
MenuFlash = $0A24

;; The menu whose title is highlighted: a word.
TheMenu = $0A26

;; A routine that the Menu Manager calls before it draws a menu.
MBarHook = $0A2C

;; A routine that the Menu Manager calls over and over while the button is down.
MenuHook = $0A30

;; The pattern a dragged outline is drawn in, 8 bytes.
DragPattern = $0A34

;; The desktop's pattern, 8 bytes.
DeskPattern = $0A3C

; Resources.

;; A handle to the resource map of the file opened last.
TopMapHndl = $0A50

;; A handle to the System file's resource map.
SysMapHndl = $0A54

;; The System file's reference number: a word.
SysMap = $0A58

;; The current resource file's reference number: a word.
CurMap = $0A5A

;; Whether to read resources into memory: a word.
ResLoad = $0A5E

;; The Resource Manager's last result: a word.
ResErr = $0A60

;; Nonzero stops fonts from being scaled: a byte.
FScaleDisable = $0A63

;; The window to be sent an activate event.
CurActivate = $0A64

;; The window to be sent a deactivate event.
CurDeactive = $0A68

;; A routine that paints the desktop, or answers a click on it.
DeskHook = $0A6C

;; TextEdit's routine to draw, measure and find characters.
TEDoText = $0A70

;; TextEdit's routine to work out where lines start again.
TERecal = $0A74

;; 12 bytes for the application's own use.
ApplScratch = $0A78

;; A window that never counts as the front one.
GhostWindow = $0A84

; Alerts and packages.

;; What to run when the user chooses Resume after a system error.
ResumeProc = $0A8C

;; The last alert's resource ID: a word.
ANumber = $0A98

;; The last alert's stage, 0 to 3: a word.
ACount = $0A9A

;; The routine that sounds an alert.
DABeeper = $0A9C

;; Handles to the four strings that a program has set for its alerts, 16 bytes.
DAStrings = $0AA0

;; TextEdit's scrap's size: a word, in a long's space.
TEScrpLength = $0AB0

;; A handle to TextEdit's scrap.
TEScrpHandle = $0AB4

;; The System file's name, a length byte and up to 19 characters.
SysResName = $0AD8

;; A handle to what the Finder gives the application, the files to open or print.
AppParmHandle = $0AEC

;; The last system error's number: a word.
DSErrCode = $0AF0

;; A routine to call when a Resource Manager call fails.
ResErrProc = $0AF2

;; The font of dialogs and alerts: a word.
DlgFont = $0AFA
