; retrocore: style=strict
;; Macintosh SE ROM: its own low memory
;;
;; The variables that the Macintosh SE's ROM keeps where the Macintosh Plus's has none, or others, and what some of them
;; lead to. The names are those of *Inside Macintosh*, Volume V, appendix D (INSIDEMAC5), where it has one, and
;; otherwise this source's own. Where no size is given, the variable is a long. The rest are in `LowMemory.asm`,
;; `LowMemory128KRom.asm`, `LowMemory256KRom.asm` and `PlusRom.Variables.asm`.

.cpu M68000

;; <WARM_START> while the system runs, for a restart to leave memory alone.
WarmStart = $0CFC

;; What <WarmStart> holds: the letters WLSC.
WARM_START = 'W' << 24 | 'L' << 16 | 'S' << 8 | 'C'

;; What computer this is, a byte that the Macintosh Classic's ROM sets to <CLASSIC_BOX>. The Macintosh SE's ROM leaves
;; it alone.
BoxFlag = $0CB3

;; What <BoxFlag> has in a Macintosh Classic.
CLASSIC_BOX = 11

.if CLASSIC_ROM
;; The address of the Macintosh Classic's <ComputerInfo>, and copies of two longs of it, which programs of later years
;; look at. The Macintosh SE's ROM leaves all three alone.
ComputerInfoAddress = $0DD8

;; The copy of <ComputerField::ADDRESS_FLAGS>.
AddressFlags = $0DD0

;; The copy of <ComputerField::ROM_FLAGS>.
RomFlags = $0DD4
.endif

;; The address of the Apple Desktop Bus's <AdbVariable>.
AdbVariables = $0CF8

;; The addresses of the SCSI controller: its registers, its data with DRQ looked at first, and its data with a wait for
;; DRQ.
ScsiAddress = $0C00
ScsiReadyAddress = $0C04
ScsiHandshakeAddress = $0C08

;; The address of the SCSI Manager's <ScsiVariable>.
ScsiVariables = $0C0C

;; What the SCSI Manager keeps, as offsets.
.enum ScsiVariable
    ;; The addresses of the calls' routines, 24 longs.
    ROUTINES = 0
    ;; The computer's own ID, as a bit: a byte.
    OWN_DEVICE = $60
    ;; Nonzero while a program has the bus: a byte.
    BUSY = $61
    ;; The last reset's result: a word.
    RESULT = $62
    ;; The tick at which the last command ended: a long.
    END_TICKS = $64
    ;; How many bytes this has.
    SIZE = $74
.endenum

;; The address of the <MouseSpeeds>.
MouseSpeedTable = $0D6A

;; How the mouse's movements are scaled, as offsets.
.enum MouseSpeeds
    ;; How many of the last movements count: a word.
    COUNT = 0
    ;; How many of them count at the most: a word.
    MOST = 2
    ;; The seven movements before this one, the latest at the end: words.
    LAST = 4
    ;; How much the last movement goes beyond the mean, halved, for the next one: a word.
    LEFT_OVER = $12
    ;; The mean movements above which the cursor gets one step faster each: eight bytes.
    STEPS = $14
    ;; How many bytes this has.
    SIZE = $1C
.endenum

; Routines of the File Manager that only the Macintosh SE's ROM calls by the system's table.

;; Where <SystemTable> has <CheckOwnVolume>.
CheckOwnVolumeVector = $07B8

;; Where <SystemTable> has <FindCallVolume>.
FindCallVolumeVector = $07BC

;; Where <SystemTable> has <CheckExtents>.
CheckExtentsVector = $07C0

;; Where <SystemTable> has <FindCallFileToWrite>.
FindCallFileToWriteVector = $07C4

;; Where <SystemTable> has <FindExactRecord>.
FindExactRecordVector = $07C8

;; Where <SystemTable> has <SearchTree>.
SearchTreeVector = $07CC

;; Where <SystemTable> has <FindExtentBlocks>.
FindExtentBlocksVector = $07D0

;; Where <SystemTable> has <FindExtent>.
FindExtentVector = $07D4

;; Where <SystemTable> has <GetBits>.
GetBitsVector = $07D8

;; Where <SystemTable> has <EjectDrive>.
EjectDriveVector = $07DC

;; Where <SystemTable> has a routine that <SerialAStatus>, <ControlSerialA> and those of the other port call first. The
;; ROM's own does nothing.
BeforeSerialCallVector = $06F8

;; A byte of flags for the SCSI disk with the ID 0: <LOOK_FOR_DISK_BIT>.
InnerDiskFlags = $0C2F

;; Of <InnerDiskFlags>, set for <GetNextEventRoutine> to look for the disk. The ROM never sets it itself.
LOOK_FOR_DISK_BIT = 7

;; The Window Manager's port in colors, which this ROM never has.
WMgrCPort = $0D2C

; Variables that the startup sets, and nothing else in the ROM uses.

;; Cleared at the startup: a byte.
Unknown012E = $012E

;; 60 from the startup on: a word.
Unknown0D30 = $0D30

; Variables of the keyboard, the Toolbox and .XPP.

;; The address of the keyboard that was used last: a byte.
LastKeyboard = $0184

;; The message of the event for the key that is held, for <OSEventAvail> to repeat, or 0.
HeldKeyMessage = $0216

;; Two colors, of three words each, that <SetTwoColors> sets and nothing uses.
SecondColor = $0CE8
FirstColor = $0CF0

;; The handles of the first <ColorRecord> of the windows and of the controls. The Macintosh SE's ROM keeps no colors.
AuxWinHead = $0CD0
AuxCtlHead = $0CD4

;; The handle of the menu bar's definition procedure, <MenuBarDefinition>.
MenuBarProcedure = $0D54

;; The rectangle of the menu that was opened last. <FlashMenuBarRoutine> turns its bottom, a word, over whenever it
;; inverts the menu bar.
OpenMenuRectangle = $0D58

;; The handle of <XppMaster>, or -1 before the driver .XPP is opened for the first time.
XppHandle = $0D1C

;; What <XppHandle> leads to, as offsets.
.enum XppMaster
    ;; The address of the driver .XPP's variables, <XppVariable>, or 0 while it isn't open.
    VARIABLES = 0
    ;; The address of a routine that every control call of the driver .XPP calls first, and each part of a command of
    ;; the filing protocol when it is done, or 0.
    XPP_HOOK = 4
    ;; The address of a routine that every control call of the driver .ATP calls first, or 0.
    ATP_HOOK = 8
    ;; How many bytes this has.
    SIZE = 16
.endenum

; The Font Manager's variables.

;; How often <FMSwapFont> has tried to find a font, in steps of 2, a byte: -1 while no request is worked on, 0 for the
;; font that the request wants, and then up to <SYSTEM_FONT_ATTEMPT>. -1 while a font is loaded says that another
;; request came in between.
FontAttempt = $015E

;; The first byte of <FontFamily::FLAGS> of the family <LastFOND>.
FamilyFlags = $0986

;; The state that <LastFOND>'s handle had, as the trap HGetState gives it, to give it back: a byte. The font can't be
;; purged as long as it is in use.
FamilyState = $0903

; TextEdit's variables. Both are where <SystemTable> has the routines of the traps $A0E6 and $A0E7.

;; The routine that <FindCharacter> goes to: <FindCharacterRoutine>.
FindCharacterVector = $0798

;; The routine that <MeasureCharacters> goes to: <MeasureCharactersRoutine>.
TextWidthVector = $079C

; Printing.

;; How to print, a byte, whose low 2 bits have the <PrintRecord::METHOD> of the document that is printed.
PrintMethod = $0946

.if FDHD_ROM

; The vectors for disks in MFM of the Macintosh SE FDHD.

;; The routine that reads a sector's address in MFM, <FindMfmAddress::Find>.
FindMfmAddressVector = $0680

;; The routine that reads a sector's data in MFM, <ReadMfmSector::Read>.
ReadMfmSectorVector = $0684

;; The routine that writes a sector's data in MFM, <WriteMfmSector::Write>.
WriteMfmSectorVector = $0688
.endif
