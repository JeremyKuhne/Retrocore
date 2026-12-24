; retrocore: style=strict
;; Macintosh Classic ROM: the network's startup drive ($41D924-$41E309)
;;
;; The Macintosh Classic's ROM can start the computer from a server on the network. Its owner's settings for that are in
;; the clock chip's memory (<NetStartSettings>), and as they come from the factory it is off. The driver `.netBOOT` of
;; this module shows the system one more disk drive, which the ROM's search for a startup disk comes to in its turn.
;; When that reads the drive's startup blocks, `.netBOOT` finds the driver for the kind of network, here
;; `.ATBOOT` (SeRom.AppleTalkStart.asm), and hands the call on. Once the blocks have come, the File Manager is asked to
;; mount the drive's volume, and as a <Drive::FILE_SYSTEM> other than 0 says that the volume isn't one of its own, it
;; calls the hook <ToExtFS>, which <MountNetVolume> is in by then.
;;
;; This and the next three modules are where the Macintosh SE's ROMs have most of the pictures of their makers, and most
;; of it was written in C: hence the arguments on the stack, the last one first, and the results in D0. No document of
;; Apple's about this code is at hand, so its names are this source's.

;; What the clock chip's memory keeps for starting from the network, as offsets from where <CopyNetStartSettings> puts
;; it. <CopySettingsPieces::NetStartSettingsPlaces> says where it is in the clock chip.
.enum NetStartSettings
    ;; What system to ask the server for, which it goes by: a byte.
    SYSTEM = 0
    ;; What kind of network: <APPLETALK_START>, or else a card's: a byte.
    PROTOCOL = 1
    ;; The settings' flags, <NET_START_BIT> and <KEEP_USER_BIT>: a byte.
    FLAGS = 3
    ;; How often to look for a server, in the high four bits, and in the low ones how long each time, in 32 ticks: a
    ;; byte, or 0 for once and 32 ticks.
    LOOKS = 4
    ;; How long to wait for the server's answers, in seconds: a byte, or 0 for two.
    SECONDS = 5
    ;; The digest of the only program that the computer takes from a server, of which 8 bytes count, or <NO_PASSWORD>
    ;; twice to take any one.
    PASSWORD = 6
    ;; The user's name for the server, up to 31 characters with a 0 after them.
    USER = $16
    ;; The server's number, or 0 when none has been chosen: a word. Its digits are the server's name in the network.
    SERVER = $3E
    ;; How many bytes this has.
    SIZE = $48
.endenum

;; The bit of <NetStartSettings::FLAGS> that lets the computer start from the network.
NET_START_BIT = 7

;; The bit of <NetStartSettings::FLAGS> that keeps the user, the server and the password when the start fails.
KEEP_USER_BIT = 6

;; Where <InstallNetStart> reads <NetStartSettings::FLAGS> in the clock chip's memory: one byte from 7 on.
NET_START_FLAGS_PLACE = 1 << 16 | 7

;; The <NetStartSettings::PROTOCOL> of AppleTalk, for `.ATBOOT`.
APPLETALK_START = 1

;; What `.netBOOT` keeps, as offsets from its address, which is at <DeviceEntry::STORAGE>.
.enum NetStartVariable
    ;; The <NetStartSettings::PROTOCOL> that a driver has been found for.
    PROTOCOL = 0
    ;; For a card's driver, the card's slot and the number of its resource: bytes.
    SLOT = 1
    RESOURCE = 2
    ;; The reference number of the network's driver: a word.
    DRIVER = 4
    ;; Its last error: a word.
    ERROR = 6
    ;; What <ToExtFS> was before <MountNetVolume>.
    OLD_HOOK = 8
    ;; A drawing port to close with the driver, or 0. Nothing makes one.
    PORT = $DA
    ;; How many bytes this has.
    SIZE = $DE
.endenum

;; What the drive queue has of the network's drive after a <Drive>: the address of `.netBOOT`'s <NetStartVariable>s, or
;; 0 once the volume is mounted, and how many bytes the entry has, with a <Drive>'s flags before it.
NET_DRIVE_VARIABLES = $10
NET_DRIVE_BYTES = $1A

;; How many bytes of flags the drive queue has before a <Drive>.
DRIVE_FLAGS_BYTES = 4

;; The flags before the entry: the disk is not protected, and is one that cannot be ejected.
NET_DRIVE_FLAGS = $080000

;; As <Drive::FILE_SYSTEM>, the network's: any number but 0.
NET_FILE_SYSTEM = 1

;; The number of blocks that the drive claims to have.
NET_DRIVE_BLOCKS = $4000

;; The first number that the drive may get. <MountNetVolume> only knows this one.
FIRST_NET_DRIVE = 4

;; Where the two drivers go in the unit table, at the first free entry from here on.
NET_START_UNIT = 49
APPLETALK_START_UNIT = 50

;; The byte and the bit of <KeysHeld> for the Control key, which keeps the drive offline.
ControlKeyHeld = KeysHeld + 7
CONTROL_KEY_BIT = 3

;; What the network's driver does for `.netBOOT`, by <IoParam::CONTROL_CODE>.
.enum NetStartCall
    ;; Gets the server's program and the startup blocks, to <IoParam::BUFFER>.
    READ = 1
    ;; Has the server's program make ready to mount its volume.
    PREPARE = 2
    ;; Has it mount the volume: at <IoParam::CONTROL_PARAMETERS> are then the addresses of its <MountedVolume> and of
    ;; its own entry for the drive queue.
    MOUNT = 3
    ;; Gets the address of the driver's <AppleTalkStartVariable>s.
    VARIABLES = 5
.endenum

;; How many bytes a parameter block for a file has, as the C functions of these modules clear it.
FILE_PARAM_BYTES = 80

;; The parameter block of a call of the Slot Manager, as offsets, by *Inside Macintosh*, Volume V, chapter 23. A
;; computer without slots has no Slot Manager.
.enum SlotParam
    ;; The answer: here an address.
    ;; Also: spResult (INSIDEMAC5)
    RESULT = 0
    ;; What kind of resource to look for: four words.
    ;; Also: spCategory (INSIDEMAC5)
    CATEGORY = $28
    ;; Also: spCType (INSIDEMAC5)
    TYPE = $2A
    ;; Also: spDrvrSW (INSIDEMAC5)
    SOFTWARE = $2C
    ;; Which of the four words not to look at, a bit for each: a byte.
    ;; Also: spTBMask (INSIDEMAC5)
    MASK = $30
    ;; The slot: a byte.
    ;; Also: spSlot (INSIDEMAC5)
    SLOT = $31
    ;; The resource's number: a byte.
    ;; Also: spId (INSIDEMAC5)
    ID = $32
    ;; The device on the card: a byte.
    ;; Also: spExtDev (INSIDEMAC5)
    DEVICE = $33
    ;; How many bytes this has.
    SIZE = $38
.endenum

;; As <SlotParam::CATEGORY> and <SlotParam::TYPE>, a card that starts the computer over a network.
SLOT_NET_START = 40
SLOT_NET_START_TYPE = 1

;; As <SlotParam::MASK>, not to look at the last word, the hardware.
SLOT_ANY_HARDWARE = 1

;; Where a call that opens a card's driver has the slot and the resource's number: bytes.
OPEN_SLOT = $22
OPEN_RESOURCE = $23

;; Installs `.netBOOT` if the clock chip's memory says to start from the network. With Command, Option, N and B held
;; down, and nothing else, it turns that off there instead.
;; Out: d0 = 0 if <NET_START_BIT> isn't set, and else what the last trap or the driver's opening left there
;; Keeps: d1-d7, a1-a7
.proc InstallNetStart
    movem.l d1-d7/a0-a7,-[a7]
    clr.w -[a7]
    movea.l a7,a0
    move.l #NET_START_FLAGS_PLACE,d0
    Trap ReadMoreSettings
    move.w [a7]+,d0
    andi.w #1 << (NET_START_BIT + 8),d0
    beq.w Return

    ; The keys that turn it off.
    lea [KeysToTurnOff,pc],a1
    lea [KeysHeld].w,a0
    moveq #3,d0
    NextKeys:
    cmpm.l [a0]+,[a1]+
    dbne d0,NextKeys
    bne.w Install

    ; The word's address goes to A0 as a word, which is right only below $8000.
    clr.w -[a7]
    movea.w a7,a0
    move.l #NET_START_FLAGS_PLACE,d0
    Trap ReadMoreSettings
    andi.w #$FFFF - (1 << (NET_START_BIT + 8)),[a7]
    movea.l a7,a0
    move.l #NET_START_FLAGS_PLACE,d0
    Trap WriteMoreSettings
    tst.w [a7]+
    bra.w Return

    ;; <KeysHeld> with those four keys down: B, N, Command and Option.
    KeysToTurnOff:
    .byte $00, $08, $00, $00, $00, $20, $80, $04, $00, $00, $00, $00, $00, $00, $00, $00
    Install:
    lea [NetStartDriver,pc],a3
    move.w #NET_START_UNIT,d3
    bsr.w InstallStartDriver
    tst.w d0
    Return:
    movem.l [a7]+,d1-d7/a0-a7
    rts
.endproc

;; Installs a driver of the ROM's at a free place in the unit table, and opens it.
;; In: a3 = the driver, a <DriverHeader>, d3 = the first place to look at, a word
;; Out: d0 = 0, or an error, a word, zero = set for 0, d1 = the driver's reference number, a word, when it could be
;;   installed, a0-a2 = changed, and d2-d3, a3 as the driver's opening changes them; else d3 = its place, a word
.proc InstallStartDriver
    lsl.w #2,d3
    movea.l [UTableBase].w,a0
    NextUnit:
    tst.l [0,a0,d3.w]
    beq UnitFound
    addq.w #4,d3
    bra NextUnit
    UnitFound:
    lsr.w #2,d3
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    clr.b [IoParam::PERMISSION,a0]
    move.w d3,d0
    addq.w #1,d0
    neg.w d0
    move.w d0,[IoParam::REFERENCE,a0]
    Trap DrvrInstall

    ; Fills in the entry in the unit table, whose handle is locked for that.
    bne Return
    movea.l [UTableBase].w,a1
    move.w d3,d0
    lsl.w #2,d0
    movea.l [0,a1,d0.w],a2
    movea.l a2,a0
    Trap HLock
    movea.l [a2],a1
    movea.l a3,a2
    move.l a2,[a1]
    move.w [a2]+,[DeviceEntry::FLAGS,a1]
    clr.b [DeviceEntry::STATE,a1]
    move.l [a2]+,[DeviceEntry::DELAY,a1]
    move.w [a2]+,[DeviceEntry::MENU,a1]
    bset #OPENED_BIT,[DeviceEntry::STATE,a1]
    move.w [DriverHeader::OPEN,a3],d1

    ; Opens the driver, whose routine gets the parameter block and the entry as a driver does.
    movea.l a7,a0
    moveq #0,d0
    jsr [0,a3,d1.w]
    move.w [IoParam::REFERENCE,a7],d1
    Return:
    adda.w #IO_PARAM_BYTES,a7
    tst.w d0
    rts
.endproc

;; Installs `.ATBOOT` and opens it, unless it is there already.
;; Out: d0 = its reference number, a word, or 0 if it can't be opened, or, when it was there already, always
;;   <APPLETALK_START_DRIVER>
;; Keeps: d1-d7, a0-a7
.proc InstallAppleTalkStart
    movem.l d1-d7/a0-a7,-[a7]
    lea [AtBootDriver,pc],a3
    move.w #APPLETALK_START_UNIT,d3
    lsl.w #2,d3
    movea.l [UTableBase].w,a0
    move.l [0,a0,d3.w],d0
    beq Install
    movea.l d0,a0
    movea.l [a0],a0
    cmpa.l [a0],a3
    bne Install
    move.w #APPLETALK_START_DRIVER,d1
    bra Installed
    Install:
    move.w #APPLETALK_START_UNIT,d3
    bsr.w InstallStartDriver
    beq Installed
    clr.w d0
    bra.w Return
    Installed:
    move.w d1,d0
    Return:
    movem.l [a7]+,d1-d7/a0-a7
    rts
.endproc

;; The reference number of `.ATBOOT` when it is at <APPLETALK_START_UNIT>.
APPLETALK_START_DRIVER = -1 - APPLETALK_START_UNIT

;; The reference numbers of AppleTalk's drivers `.MPP` and `.XPP`.
MPP_REFERENCE = -10
XPP_REFERENCE = -41

;; What the driver `.netBOOT` takes: calls that read, and control calls.
NET_TAKES = RomDriver::READS | RomDriver::CONTROLS

;; The driver `.netBOOT`, a <DriverHeader>: a drive that starts the computer from the network.
NetStartDriver:
    DriverStart NetStartDriver, NET_TAKES, OpenNetStart, ReadNetStart, RefuseNetStart, NetStartStatus, CloseNetStart
    .byte 8, ".netBOOT", 0
    ; The driver's version.
    .dbyt $0200

;; Opens `.netBOOT`: makes its variables and its entry in the drive queue. When it is open already, nothing is to do.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or <ERROR_OPEN> if there is no memory, a word, d1-d2, a0-a2 = changed
.proc OpenNetStart
    move.l a1,-[a7]
    move.l [DeviceEntry::STORAGE,a1],d1
    bne Opened
    movea.l a0,a2
    move.l #NetStartVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne Failed
    move.l a0,d1
    movea.l [a7],a1
    move.l a0,[DeviceEntry::STORAGE,a1]
    moveq #0,d0
    move.w [IoParam::REFERENCE,a2],d0
    move.l a0,-[a7]
    move.l d0,-[a7]
    jsr [MakeNetDrive,pc]
    addq.l #8,a7
    Opened:
    moveq #0,d0
    addq.l #4,a7
    rts
    Failed:
    movea.l [a7]+,a1
    move.l [DeviceEntry::STORAGE,a1],d1
    beq ReturnError
    movea.l d1,a0
    Trap DisposPtr
    ReturnError:
    move.w #ERROR_OPEN,d0
    rts

    ; Nothing comes here.
    rts
.endproc

;; Closes `.netBOOT`, and with it the network's driver, and takes the drive away.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or as it was if the driver wasn't open, d1-d2, a0 = changed
.proc CloseNetStart
    move.l [DeviceEntry::STORAGE,a1],d1
    beq NetStartStatus
    move.l a1,-[a7]
    move.w [DeviceEntry::REFERENCE,a1],d0
    move.l d0,-[a7]
    move.l d1,-[a7]
    jsr [EndNetStart,pc]
    addq.l #8,a7
    movea.l [a7]+,a1
    clr.l [DeviceEntry::STORAGE,a1]
    tst.l d0
    beq NetStartStatus

    ; <EndNetStart> always gives 0, so that this never comes.
    moveq #ERROR_CLOSE,d0
.endproc

;; The routine for status calls, which does nothing. <CloseNetStart> goes on here to return.
;; Keeps: d0-d7, a0-a6
.proc NetStartStatus
    rts
.endproc

;; The routine for control calls, all of which it refuses.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: d0 = <ERROR_NO_DISK>, a word, d1, a3 = changed
.proc RefuseNetStart
    move.w #ERROR_NO_DISK,d0
    bra ReadNetStart::End
.endproc

;; Reads the startup blocks from the network, whichever blocks the request is for. With the Control key down the drive
;; has no disk.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or <ERROR_NO_DRIVE> or <ERROR_NO_DISK>, a word, or as it came without the driver's variables, d1-d2,
;;   a2-a3 = changed
.proc ReadNetStart
    btst #CONTROL_KEY_BIT,[ControlKeyHeld].w
    beq.w Look
    move.w #ERROR_NO_DISK,d0
    bra.w End
    Look:
    move.l [DeviceEntry::STORAGE,a1],d1
    beq End

    ; While the network's drivers and the server's program take memory, the system's zone can grow by <GrowSystemZone>.
    movem.l a0-a1,-[a7]
    movea.l [SysZone].w,a1
    move.l a1,[TheZone].w
    move.l [Zone::GROW,a1],-[a7]
    lea [GrowSystemZone,pc],a2
    move.l a2,[Zone::GROW,a1]
    move.l a0,-[a7]
    move.l d1,-[a7]
    jsr [GetNetBlocks,pc]
    addq.l #8,a7
    movea.l [SysZone].w,a0
    move.l [a7]+,[Zone::GROW,a0]
    movem.l [a7]+,a0-a1
    End:
    move.w d0,[IoParam::RESULT,a0]
    movea.l [JIODone].w,a3
    jmp [a3]
.endproc

;; Copies the network's settings from the clock chip's memory, or to it.
;; In: 4(a7) = the address of the <NetStartSettings>, 8(a7) = a long whose low word is 0 to write them to the clock
;;   chip, and else to read them
;; Out: d0 = 0, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc CopyNetStartSettings
    link a6,#0
    move.l a3,-[a7]
    movea.l [8,a6],a3
    move.w [$0E,a6],d0
    ext.l d0
    move.l d0,-[a7]
    move.l a3,-[a7]
    jsr [CopySettingsPieces,pc]
    moveq #0,d0
    movea.l [-4,a6],a3
    unlk a6
    rts
.endproc

;; Gets memory for the network's settings, and the settings.
;; In: 4(a7) = the address of a long for the settings' address
;; Out: d0 = 0, or an error, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc GetNetStartSettings
    move.l a3,-[a7]
    movea.l [8,a7],a3
    subq.l #4,a7
    moveq #NetStartSettings::SIZE,d0
    move.l d0,-[a7]
    jsr [NewClearSystemPointer,pc]
    move.l [a7]+,[a3]
    bne HaveMemory
    subq.l #2,a7
    move.w [MemErr].w,[a7]
    move.w [a7]+,d0
    bra Return
    HaveMemory:
    moveq #1,d0
    move.l d0,-[a7]
    move.l [a3],-[a7]
    jsr [CopyNetStartSettings,pc]
    moveq #0,d0
    addq.l #8,a7
    Return:
    movea.l [a7]+,a3
    rts
.endproc

;; The frame of <FindStartCard>.
.enum FindCardFrame
    ;; The call of the Slot Manager.
    CALL = -$38
    ;; What the card's <SlotParam::SOFTWARE> has to be, the low byte of a long.
    PROTOCOL = 11
    ;; Where to put the card's slot, the resource's number and the device: the addresses of bytes.
    SLOT = 12
    RESOURCE = 16
    DEVICE = 20
    ;; Where to put the name of its driver.
    NAME = 24
    ;; Where the registers are kept.
    SAVED = -$44
.endenum

;; Finds a card that can start the computer over a network, and its driver's name. It looks from slot 0 on.
;; In: 4(a7) = the arguments, as <FindCardFrame> has them
;; Out: d0 = 0, or the Slot Manager's error, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc FindStartCard
    link a6,#FindCardFrame::CALL
    movem.l d7/a3-a4,-[a7]
    movea.l [FindCardFrame::RESOURCE,a6],a4
    movea.l [FindCardFrame::SLOT,a6],a3
    moveq #SlotParam::SIZE,d0
    move.l d0,-[a7]
    pea [FindCardFrame::CALL,a6]
    jsr [ClearBytes,pc]
    move.w #SLOT_NET_START,[FindCardFrame::CALL + SlotParam::CATEGORY,a6]
    move.w #SLOT_NET_START_TYPE,[FindCardFrame::CALL + SlotParam::TYPE,a6]
    moveq #0,d0
    move.b [FindCardFrame::PROTOCOL,a6],d0
    move.w d0,[FindCardFrame::CALL + SlotParam::SOFTWARE,a6]
    move.b #SLOT_ANY_HARDWARE,[FindCardFrame::CALL + SlotParam::MASK,a6]
    subq.l #2,a7
    pea [FindCardFrame::CALL,a6]
    jsr [FindSlotType,pc]
    move.w [a7]+,d7
    beq Found
    move.w d7,d0
    bra Return
    Found:
    move.l [FindCardFrame::NAME,a6],[FindCardFrame::CALL,a6]
    subq.l #2,a7
    pea [FindCardFrame::CALL,a6]
    jsr [ReadSlotDriverName,pc]
    move.w [a7]+,d7
    move.b [FindCardFrame::CALL + SlotParam::SLOT,a6],[a3]
    move.b [FindCardFrame::CALL + SlotParam::ID,a6],[a4]
    movea.l [FindCardFrame::DEVICE,a6],a0
    move.b [FindCardFrame::CALL + SlotParam::DEVICE,a6],[a0]
    move.w d7,d0
    Return:
    movem.l [FindCardFrame::SAVED,a6],d7/a3-a4
    unlk a6
    rts
.endproc

;; The frame of <FindNetDriver>.
.enum FindDriverFrame
    ;; The address of the settings, a <NetStartSettings>, or 0.
    SETTINGS = -$7A
    ;; The card's slot, resource and device: bytes.
    SLOT = -$75
    RESOURCE = -$74
    DEVICE = -$73
    ;; The call that opens the driver, an <IoParam>.
    CALL = -$72
    ;; The name of the card's driver.
    NAME = -$22
    ;; The argument: `.netBOOT`'s <NetStartVariable>s.
    VARIABLES = 8
    ;; Where the registers are kept.
    SAVED = -$86
.endenum

;; How much of a call that opens a card's driver is cleared.
OPEN_CARD_BYTES = 36

;; The error that says that this computer has no Slot Manager.
ERROR_NO_SLOTS = -10

;; The Slot Manager's trap, and the one that a trap has whose routine isn't there.
SLOT_MANAGER_TRAP = $A06E
UNIMPLEMENTED_TRAP = $A89F

;; Finds the driver for the kind of network that the settings have, and opens it: `.ATBOOT`, or a card's.
;; In: 4(a7) = the address of `.netBOOT`'s <NetStartVariable>s, d7 = 0, a word, which only a card sets here
;; Out: d0 = 0, or an error, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc FindNetDriver
    link a6,#FindDriverFrame::SETTINGS
    movem.l d7/a3-a4,-[a7]
    lea [FindDriverFrame::NAME,a6],a4
    movea.l [FindDriverFrame::VARIABLES,a6],a3
    moveq #0,d0
    move.l d0,[FindDriverFrame::SETTINGS,a6]
    pea [FindDriverFrame::SETTINGS,a6]
    jsr [GetNetStartSettings,pc]
    movea.l [FindDriverFrame::SETTINGS,a6],a0
    moveq #APPLETALK_START,d0
    cmp.b [NetStartSettings::PROTOCOL,a0],d0
    addq.l #4,a7
    bne NotAppleTalk
    moveq #FILE_PARAM_BYTES,d0
    move.l d0,-[a7]
    pea [FindDriverFrame::CALL,a6]
    jsr [ClearBytes,pc]
    lea [AppleTalkStartName,pc],a0
    move.l a0,[FindDriverFrame::CALL + IoParam::NAME,a6]
    pea [FindDriverFrame::CALL,a6]
    jsr [InstallAppleTalkStart,pc]
    move.w d0,[FindDriverFrame::CALL + IoParam::REFERENCE,a6]
    lea [$0C,a7],a7
    bra.w Opened

    ; Any other kind needs a card, and so the Slot Manager. Its trap leads elsewhere than the one that isn't there.
    NotAppleTalk:
    subq.l #4,a7
    move.w #SLOT_MANAGER_TRAP,-[a7]
    moveq #0,d0
    move.b d0,-[a7]
    jsr [FindNewTrapAddress,pc]
    subq.l #4,a7
    move.w #UNIMPLEMENTED_TRAP,-[a7]
    jsr [FindTrapAddress,pc]
    move.l [a7]+,d0
    cmp.l [a7]+,d0
    beq NoSlots
    move.l a4,-[a7]
    pea [FindDriverFrame::DEVICE,a6]
    pea [FindDriverFrame::RESOURCE,a6]
    pea [FindDriverFrame::SLOT,a6]
    movea.l [FindDriverFrame::SETTINGS,a6],a0
    move.b [NetStartSettings::PROTOCOL,a0],d0
    ext.w d0
    ext.l d0
    move.l d0,-[a7]
    jsr [FindStartCard,pc]
    move.w d0,d7
    lea [$14,a7],a7
    bne End
    moveq #OPEN_CARD_BYTES,d0
    move.l d0,-[a7]
    pea [FindDriverFrame::CALL,a6]
    jsr [ClearBytes,pc]
    move.b [FindDriverFrame::SLOT,a6],[FindDriverFrame::CALL + OPEN_SLOT,a6]
    move.b [FindDriverFrame::RESOURCE,a6],[FindDriverFrame::CALL + OPEN_RESOURCE,a6]
    move.l a4,[FindDriverFrame::CALL + IoParam::NAME,a6]
    subq.l #2,a7
    pea [FindDriverFrame::CALL,a6]
    moveq #0,d0
    move.b d0,-[a7]
    jsr [OpenSlotDriver,pc]
    move.w [a7]+,d7
    move.b [FindDriverFrame::SLOT,a6],[NetStartVariable::SLOT,a3]
    move.b [FindDriverFrame::RESOURCE,a6],[NetStartVariable::RESOURCE,a3]
    addq.l #8,a7
    bra Opened
    NoSlots:
    moveq #ERROR_NO_SLOTS,d7
    bra End
    Opened:
    tst.w d7
    bne CheckReference
    tst.w [FindDriverFrame::CALL + IoParam::REFERENCE,a6]
    bne Keep

    ; A driver without a reference number didn't open.
    CheckReference:
    tst.w d7
    bne End
    moveq #ERROR_OPEN,d7
    bra End
    Keep:
    movea.l [FindDriverFrame::SETTINGS,a6],a0
    move.b [NetStartSettings::PROTOCOL,a0],[a3]
    move.w [FindDriverFrame::CALL + IoParam::REFERENCE,a6],[NetStartVariable::DRIVER,a3]
    End:
    tst.l [FindDriverFrame::SETTINGS,a6]
    beq Return
    move.l [FindDriverFrame::SETTINGS,a6],-[a7]
    jsr [DisposePointer,pc]
    Return:
    move.w d7,d0
    movem.l [FindDriverFrame::SAVED,a6],d7/a3-a4
    unlk a6
    rts

    ;; The name of <AtBootDriver>.
    AppleTalkStartName:
    .byte 7, ".ATBOOT", 0, 0
.endproc

;; The frame of <MakeNetDrive>.
.enum NetDriveFrame
    ;; The address of the settings.
    SETTINGS = -4
    ;; The arguments: `.netBOOT`'s reference number, the low word of a long, and its <NetStartVariable>s.
    REFERENCE = 10
    VARIABLES = 12
    ;; Where the registers are kept.
    SAVED = -16
.endenum

;; Puts the drive in the queue if the settings allow it.
;; In: 4(a7) = the arguments, as <NetDriveFrame> has them
;; Out: d0 = 0, or <ERROR_OPEN>, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc MakeNetDrive
    link a6,#NetDriveFrame::SETTINGS
    movem.l d6-d7/a3,-[a7]
    movea.l [NetDriveFrame::VARIABLES,a6],a3
    pea [NetDriveFrame::SETTINGS,a6]
    jsr [GetNetStartSettings,pc]
    tst.w d0
    addq.l #4,a7
    bne Failed
    tst.l [NetDriveFrame::SETTINGS,a6]
    bne HaveSettings
    Failed:
    moveq #ERROR_OPEN,d0
    bra Return
    HaveSettings:
    movea.l [NetDriveFrame::SETTINGS,a6],a0
    move.b [NetStartSettings::FLAGS,a0],d7
    move.l [NetDriveFrame::SETTINGS,a6],-[a7]
    jsr [DisposePointer,pc]
    ext.w d7
    ext.l d7
    move.l #1 << NET_START_BIT,d0
    and.l d7,d0
    bne Add
    moveq #ERROR_OPEN,d0
    bra Return

    ; The drive's number isn't used.
    Add:
    subq.l #2,a7
    pea [NET_DRIVE_BLOCKS].w
    move.w [NetDriveFrame::REFERENCE,a6],-[a7]
    move.l a3,-[a7]
    jsr [AddNetDrive,pc]
    move.w [a7]+,d6
    moveq #0,d0
    Return:
    movem.l [NetDriveFrame::SAVED,a6],d6-d7/a3
    unlk a6
    rts
.endproc

;; Takes a driver's drive out of the drive queue, and gives back its memory. That fails for this drive: its entry has
;; the four bytes of flags before it, where the block starts.
;; In: 4(a7) = the driver's reference number, the low word of a long
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc RemoveNetDrive
    movem.l d7/a3-a4,-[a7]
    move.w [$12,a7],d7
    movea.w #DrvQHdr,a4
    movea.l [Queue::HEAD,a4],a3
    bra LookAtDrive
    NextDrive:
    movea.l [a3],a3
    LookAtDrive:
    cmpa.l [Queue::TAIL,a4],a3
    beq LookedAtAll
    cmp.w [Drive::DRIVER,a3],d7
    bne NextDrive
    LookedAtAll:
    cmp.w [Drive::DRIVER,a3],d7
    bne Return
    subq.l #2,a7
    move.l a3,-[a7]
    move.l a4,-[a7]
    jsr [RemoveFromQueue,pc]
    move.l a3,-[a7]
    jsr [DisposePointer,pc]
    addq.l #2,a7
    Return:
    movem.l [a7]+,d7/a3-a4
    rts
.endproc

;; The frame of <EndNetStart>.
.enum EndNetFrame
    ;; The call that closes the network's driver.
    CALL = -$50
    ;; The arguments: `.netBOOT`'s <NetStartVariable>s, and its reference number, the low word of a long.
    VARIABLES = 8
    REFERENCE = 14
    ;; Where the registers are kept.
    SAVED = -$58
.endenum

;; Takes the drive away, closes the network's driver, and gives back `.netBOOT`'s variables.
;; In: 4(a7) = the arguments, as <EndNetFrame> has them
;; Out: d0 = 0, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc EndNetStart
    link a6,#EndNetFrame::CALL
    movem.l d7/a3,-[a7]
    movea.l [EndNetFrame::VARIABLES,a6],a3
    move.w [EndNetFrame::REFERENCE,a6],d0
    ext.l d0
    move.l d0,-[a7]
    jsr [RemoveNetDrive,pc]
    tst.w [NetStartVariable::DRIVER,a3]
    addq.l #4,a7
    beq Closed
    moveq #0,d0
    move.l d0,[EndNetFrame::CALL + IoParam::COMPLETION,a6]
    move.w [NetStartVariable::DRIVER,a3],[EndNetFrame::CALL + IoParam::REFERENCE,a6]
    subq.l #2,a7
    pea [EndNetFrame::CALL,a6]
    moveq #0,d1
    move.b d1,-[a7]
    jsr [CallDriverClose,pc]
    move.w [a7]+,d7
    Closed:
    tst.l [NetStartVariable::PORT,a3]
    beq NoPort
    move.l [NetStartVariable::PORT,a3],-[a7]
    Trap ClosePort
    move.l [NetStartVariable::PORT,a3],-[a7]
    jsr [DisposePointer,pc]
    moveq #0,d0
    move.l d0,[NetStartVariable::PORT,a3]
    NoPort:
    move.l a3,-[a7]
    jsr [DisposePointer,pc]
    moveq #0,d0
    movem.l [EndNetFrame::SAVED,a6],d7/a3
    unlk a6
    rts
.endproc

;; The frame of <GetNetBlocks>.
.enum NetBlocksFrame
    ;; The call with <NetStartCall::PREPARE>.
    PREPARE = -$82
    ;; The call with <NetStartCall::READ>.
    READ = -$50
    ;; The arguments: `.netBOOT`'s <NetStartVariable>s, and the request, an <IoParam>.
    VARIABLES = 8
    REQUEST = 12
    ;; Where the registers are kept.
    SAVED = -$8E
.endenum

;; Has the network's driver get the startup blocks, and puts <MountNetVolume> in place.
;; In: 4(a7) = the arguments, as <NetBlocksFrame> has them
;; Out: d0 = 0, or an error, a word: <ERROR_NO_DISK> when the driver gives an error below 0, and <ERROR_NO_DRIVE> for a
;;   request that isn't to read, for no driver, and for the driver's other errors, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc GetNetBlocks
    link a6,#NetBlocksFrame::PREPARE
    movem.l d7/a3-a4,-[a7]
    movea.l [NetBlocksFrame::VARIABLES,a6],a4
    movea.l [NetBlocksFrame::REQUEST,a6],a3
    clr.w d7
    move.w #$FF,d0
    and.w [IoParam::TRAP,a3],d0
    cmpi.w #Traps::Read & $FF,d0
    beq IsRead
    moveq #ERROR_NO_DRIVE,d0
    bra.w Return
    IsRead:
    move.l a4,-[a7]
    jsr [FindNetDriver,pc]
    move.w d0,d7
    addq.l #4,a7
    beq HaveDriver
    moveq #ERROR_NO_DRIVE,d0
    bra.w Return
    HaveDriver:
    move.w [NetStartVariable::DRIVER,a4],[NetBlocksFrame::READ + IoParam::REFERENCE,a6]
    bne HaveReference
    moveq #ERROR_NO_DRIVE,d0
    bra.w Return
    HaveReference:
    move.w #NetStartCall::READ,[NetBlocksFrame::READ + IoParam::CONTROL_CODE,a6]
    moveq #0,d0
    move.l d0,[NetBlocksFrame::READ + IoParam::COMPLETION,a6]
    move.l [IoParam::COUNT,a3],[NetBlocksFrame::READ + IoParam::COUNT,a6]
    move.w [IoParam::POSITION_MODE,a3],[NetBlocksFrame::READ + IoParam::POSITION_MODE,a6]
    move.l [IoParam::POSITION,a3],[NetBlocksFrame::READ + IoParam::POSITION,a6]
    move.l [IoParam::BUFFER,a3],[NetBlocksFrame::READ + IoParam::BUFFER,a6]
    move.l [IoParam::CONTROL_PARAMETERS,a3],[NetBlocksFrame::READ + IoParam::CONTROL_PARAMETERS,a6]
    subq.l #2,a7
    pea [NetBlocksFrame::READ,a6]
    moveq #0,d1
    move.b d1,-[a7]
    jsr [CallDriverControl,pc]
    move.w [a7]+,d7
    bne Done
    move.w #NetStartCall::PREPARE,[NetBlocksFrame::PREPARE + IoParam::CONTROL_CODE,a6]
    move.w [NetStartVariable::DRIVER,a4],[NetBlocksFrame::PREPARE + IoParam::REFERENCE,a6]
    subq.l #2,a7
    pea [NetBlocksFrame::PREPARE,a6]
    moveq #0,d0
    move.b d0,-[a7]
    jsr [CallDriverControl,pc]
    move.w [a7]+,d7
    move.l [ToExtFS].w,[NetStartVariable::OLD_HOOK,a4]
    lea [MountNetVolume,pc],a0
    move.l a0,[ToExtFS].w
    Done:
    tst.w d7
    beq Give
    move.w d7,[NetStartVariable::ERROR,a4]
    ble Negative
    moveq #ERROR_NO_DRIVE,d0
    bra Keep
    Negative:
    moveq #ERROR_NO_DISK,d0
    Keep:
    move.w d0,d7
    Give:
    move.l [NetBlocksFrame::READ + IoParam::ACTUAL,a6],[IoParam::ACTUAL,a3]
    move.w d7,d0
    Return:
    movem.l [NetBlocksFrame::SAVED,a6],d7/a3-a4
    unlk a6
    rts
.endproc

;; How many pieces <CopySettingsPieces::NetStartSettingsPlaces> has.
SETTINGS_PIECES = 5

;; Copies the network's settings between memory and the clock chip.
;; In: 4(a7) = the address of the <NetStartSettings>, 8(a7) = a long, 0 to write them to the clock chip, and else to
;;   read them
;; Out: a0 = the address after the settings, unless there is only the old clock chip, d0-d2, a1 = changed
;; Keeps: d3-d7, a2-a7
.proc CopySettingsPieces
    movea.l [4,a7],a0
    move.l [8,a7],d0
    beq Write
    bsr ReadSettingsPieces
    bra Return
    Write:
    bsr WriteSettingsPieces
    Return:
    rts

    ;; Where the clock chip's memory has the pieces of the <NetStartSettings>, in their order: how many bytes, and from
    ;; where on.
    NetStartSettingsPlaces:
    .dbyt 4, $04
    .dbyt 3, $AB
    .dbyt 1, $BC
    .dbyt 32, $20
    .dbyt 32, $8B
.endproc

;; Reads the network's settings from the clock chip, if it is one with 256 bytes.
;; In: a0 = where to put them
;; Out: a0 = after them, with such a chip, d0-d2, a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ReadSettingsPieces
    moveq #0,d0
    btst #MORE_SETTINGS_BIT + 8,[HardwareFlags].w
    beq Return
    lea [CopySettingsPieces::NetStartSettingsPlaces,pc],a1
    moveq #SETTINGS_PIECES - 1,d1
    NextPiece:
    move.l [a1]+,d0
    move.l d0,d2
    Trap ReadMoreSettings
    swap d2
    adda.w d2,a0
    dbf d1,NextPiece
    Return:
    rts
.endproc

;; Writes the network's settings to the clock chip, if it is one with 256 bytes.
;; In: a0 = the settings
;; Out: a0 = after them, with such a chip, d0-d2, a1 = changed
;; Keeps: d3-d7, a2-a7
.proc WriteSettingsPieces
    moveq #0,d0
    btst #MORE_SETTINGS_BIT + 8,[HardwareFlags].w
    beq Return
    lea [CopySettingsPieces::NetStartSettingsPlaces,pc],a1
    moveq #SETTINGS_PIECES - 1,d1
    NextPiece:
    move.l [a1]+,d0
    move.l d0,d2
    Trap WriteMoreSettings
    swap d2
    adda.w d2,a0
    dbf d1,NextPiece
    Return:
    rts
.endproc

;; The frame of <AddNetDrive>.
.enum AddDriveFrame
    ;; The arguments: <NET_DRIVE_VARIABLES>, the driver's reference number, a word, and the drive's blocks, a long.
    VARIABLES = 8
    REFERENCE = 12
    BLOCKS = 14
    ;; The drive's number, or an error: a word that stays on the stack.
    ANSWER = 18
    ;; What the frame has for a call that this routine doesn't make.
    UNUSED = -IO_PARAM_BYTES
.endenum

;; Adds a drive to the queue, with the first free number from <FIRST_NET_DRIVE> on.
;; In: 4(a7) = the arguments, as <AddDriveFrame> has them
;; Out: a7 = without the arguments, (a7) = the drive's number, or an error, a word, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc AddNetDrive
    link a6,#AddDriveFrame::UNUSED
    lea [DrvQHdr].w,a0
    moveq #FIRST_NET_DRIVE,d0
    LookAtAll:
    movea.l [Queue::HEAD,a0],a1
    NextDrive:
    cmp.w [Drive::NUMBER,a1],d0
    beq Taken
    cmpa.l [Queue::TAIL,a0],a1
    beq NumberFound
    movea.l [a1],a1
    bra NextDrive
    Taken:
    addq.w #1,d0
    bra LookAtAll
    NumberFound:
    move.w d0,[AddDriveFrame::ANSWER,a6]
    moveq #NET_DRIVE_BYTES,d0
    Trap NewPtr, IN_SYSTEM
    beq HaveMemory
    move.w d0,[AddDriveFrame::ANSWER,a6]
    bra Return

    ; The flags come before the entry, whose block count takes a long.
    HaveMemory:
    move.l #NET_DRIVE_FLAGS,[a0]+
    move.w #1,[Drive::KIND,a0]
    move.w #NET_FILE_SYSTEM,[Drive::FILE_SYSTEM,a0]
    move.w [AddDriveFrame::BLOCKS,a6],[Drive::BLOCKS + 2,a0]
    move.w [AddDriveFrame::BLOCKS + 2,a6],[Drive::BLOCKS,a0]
    move.l [AddDriveFrame::VARIABLES,a6],[NET_DRIVE_VARIABLES,a0]
    move.w [AddDriveFrame::ANSWER,a6],d0
    swap d0
    move.w [AddDriveFrame::REFERENCE,a6],d0
    Trap AddDrive

    ; Takes the arguments off the stack.
    Return:
    unlk a6
    movea.l [a7]+,a0
    adda.w #AddDriveFrame::ANSWER - AddDriveFrame::VARIABLES,a7
    jmp [a0]
.endproc

;; Clears bytes: up to 65,536.
;; In: 4(a7) = the address, 8(a7) = how many bytes, a long; for 0 or less none
;; Out: d0-d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc ClearBytes
    movea.l [4,a7],a0
    move.l [8,a7],d0
    ble Return
    subq.l #1,d0
    moveq #0,d1
    NextByte:
    move.b d1,[a0]+
    dbf d0,NextByte
    Return:
    rts
.endproc

;; The hook <ToExtFS> for the network's drive: mounts the volume on the first call to mount one in drive
;; <FIRST_NET_DRIVE>. The network's driver has the server's program do it, and gives the volume's <MountedVolume> and an
;; entry for a drive queue, from which the drive takes its driver and its file system. The volume is then the default
;; one, with its root as the directory. Later calls go where they went before.
;; In: a0 = the request, an <IoParam>
;; Out: d0 = 0, or the driver's error, or -1 when there is no such drive or it isn't `.netBOOT`'s; as it was for another
;;   call, and for another volume that volume, a word
;; Keeps: d1-d7, a0-a7
.proc MountNetVolume
    movem.l d1-d2/a0-a4,-[a7]
    cmpi.b #Traps::MountVol & $FF,[IoParam::TRAP + 1,a0]
    bne.w Return
    move.w [IoParam::VOLUME,a0],d0
    cmpi.w #FIRST_NET_DRIVE,d0
    bne.w Return
    lea [DrvQHdr].w,a2
    movea.l [Queue::HEAD,a2],a1
    NextDrive:
    cmp.w [Drive::NUMBER,a1],d0
    beq DriveFound
    cmpa.l [Queue::TAIL,a2],a1
    beq.w NotOurs
    movea.l [a1],a1
    bra NextDrive
    DriveFound:
    cmpi.w #NET_FILE_SYSTEM,[Drive::FILE_SYSTEM,a1]
    bne.w NotOurs
    move.l [NET_DRIVE_VARIABLES,a1],d0
    movea.l a1,a4
    beq.w NotOurs
    movea.l d0,a2

    ; As <ReadNetStart> does, lets the system's zone grow.
    movea.l [SysZone].w,a0
    move.l a0,[TheZone].w
    move.l [Zone::GROW,a0],-[a7]
    lea [GrowSystemZone,pc],a1
    move.l a1,[Zone::GROW,a0]
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    move.w #NetStartCall::MOUNT,[IoParam::CONTROL_CODE,a0]
    move.w [NetStartVariable::DRIVER,a2],[IoParam::REFERENCE,a0]
    Trap Control
    beq Mounted
    adda.w #IO_PARAM_BYTES,a7
    movea.l [SysZone].w,a0
    move.l [a7]+,[Zone::GROW,a0]
    bra.w Return
    Mounted:
    movea.l [IoParam::CONTROL_PARAMETERS,a0],a1
    move.l a1,[DefVCBPtr].w

    ; The first working directory is the default one's.
    movea.l [WorkingDirectories].w,a3
    move.l a1,[WorkingDirectory::VOLUME + 2,a3]
    moveq #ROOT_DIRECTORY,d0
    move.l d0,[WorkingDirectory::DIRECTORY + 2,a3]
    clr.l [WorkingDirectory::HINT + 2,a3]
    clr.l [WorkingDirectory::OWNER + 2,a3]

    ; The drive's entry takes over from the server's.
    movea.l [IoParam::CONTROL_PARAMETERS + 4,a0],a1
    move.w [Drive::FILE_SYSTEM,a1],[Drive::FILE_SYSTEM,a4]
    move.w [Drive::DRIVER,a1],[Drive::DRIVER,a4]
    move.b [-DRIVE_FLAGS_BYTES + 1,a1],[-DRIVE_FLAGS_BYTES + 1,a4]
    subq.w #DRIVE_FLAGS_BYTES,a1
    movea.l a1,a0
    Trap DisposPtr
    clr.l [NET_DRIVE_VARIABLES,a4]
    move.l [NetStartVariable::OLD_HOOK,a2],[ToExtFS].w
    adda.w #$32,a7
    movea.l [SysZone].w,a0
    move.l [a7]+,[Zone::GROW,a0]
    moveq #0,d0
    bra Return
    NotOurs:
    moveq #-1,d0
    Return:
    movem.l [a7]+,d1-d2/a0-a4
    rts
.endproc

;; How many bytes <GrowSystemZone> adds to what is wanted, and how many it leaves for the stack.
GROW_MORE = $4000
GROW_STACK_ROOM = $2000

;; The system zone's <Zone::GROW> while the network's drivers work: moves the zone's end up, if need be into the space
;; that programs get later. It leaves <GROW_STACK_ROOM> below the screen.
;; In: 4(a7) = how many bytes are wanted, a long
;; Out: a7 = without the argument, (a7) = by how many bytes the zone was to grow, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc GrowSystemZone
    move.l [4,a7],d0
    move.l a2,-[a7]
    movea.l [SysZone].w,a1
    movea.l [a1],a0
    movea.l a0,a2
    addi.l #GROW_MORE,d0
    lea [0,a0,d0.l],a0
    move.l d0,d1
    movea.l [BufPtr].w,a1
    suba.w #GROW_STACK_ROOM,a1
    cmpa.l a1,a0
    bls SetEnd
    move.l a1,d1
    sub.l a2,d1
    movea.l a1,a0
    SetEnd:
    Trap SetAppBase
    movea.l [SysZone].w,a1
    move.l a1,[TheZone].w
    move.l a1,[ApplZone].w
    move.l [a1],[HeapEnd].w
    movea.l [a7]+,a2
    movea.l [a7]+,a0
    move.l [a7]+,d0
    move.l d1,[a7]
    jmp [a0]
.endproc

;; Gets the address of a program's variables.
;; Out: d0 = A5
;; Keeps: d1-d7, a0-a7
.proc GetGlobals
    move.l a5,d0
    rts
.endproc

;; Sets the address of a program's variables.
;; In: 4(a7) = the address
;; Out: a5 = it
;; Keeps: d0-d7, a0-a4, a6-a7
.proc SetGlobals
    movea.l [4,a7],a5
    rts
.endproc

;; The binary logarithm of an icon's bytes: 32 lines of 32 points.
ICON_SHIFT = 7

;; Finds one of the <FindStartIcon::StartIcons>.
;; In: 4(a7) = its number, 0 to 3, a long
;; Out: d0 = its address, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc FindStartIcon
    move.l [4,a7],d0
    lsl.w #ICON_SHIFT,d0
    lea [StartIcons,pc],a0
    add.l a0,d0
    rts

    ; Of the first one the screen is empty.

    ;; Three icons that <ShowStartProgress> shows one after the other, as the startup's blocks come: the face of a
    ;; Macintosh that grows on its screen. The fourth is what they cover, black on white.
    StartIcons:
    .dbyt $0FFF, $FFE0, $1800, $0030, $1000, $0010, $11FF, $FF10
    .dbyt $1200, $0090, $1200, $0090, $1200, $0090, $1200, $0090
    .dbyt $1200, $0090, $1200, $0090, $1200, $0090, $1200, $0090
    .dbyt $1200, $0090, $1200, $0090, $1200, $0090, $1200, $0090
    .dbyt $1200, $0090, $11FF, $FF10, $1000, $0010, $1000, $0010
    .dbyt $1000, $0010, $1000, $0010, $1300, $3F10, $1000, $0010
    .dbyt $1000, $0010, $1000, $0010, $1000, $0010, $1FFF, $FFF0
    .dbyt $0800, $0020, $0800, $0020, $0800, $0020, $0FFF, $FFE0

    ; This one has eyes.
    .dbyt $0FFF, $FFE0, $1800, $0030, $1000, $0010, $11FF, $FF10
    .dbyt $1200, $0090, $1200, $0090, $1200, $0090, $1210, $1090
    .dbyt $1210, $1090, $1200, $0090, $1200, $0090, $1200, $0090
    .dbyt $1200, $0090, $1200, $0090, $1200, $0090, $1200, $0090
    .dbyt $1200, $0090, $11FF, $FF10, $1000, $0010, $1000, $0010
    .dbyt $1000, $0010, $1000, $0010, $1300, $3F10, $1000, $0010
    .dbyt $1000, $0010, $1000, $0010, $1000, $0010, $1FFF, $FFF0
    .dbyt $0800, $0020, $0800, $0020, $0800, $0020, $0FFF, $FFE0

    ; This one has a nose too.
    .dbyt $0FFF, $FFE0, $1800, $0030, $1000, $0010, $11FF, $FF10
    .dbyt $1200, $0090, $1200, $0090, $1200, $0090, $1211, $1090
    .dbyt $1211, $1090, $1201, $0090, $1201, $0090, $1203, $0090
    .dbyt $1200, $0090, $1200, $0090, $1200, $0090, $1200, $0090
    .dbyt $1200, $0090, $11FF, $FF10, $1000, $0010, $1000, $0010
    .dbyt $1000, $0010, $1000, $0010, $1300, $3F10, $1000, $0010
    .dbyt $1000, $0010, $1000, $0010, $1000, $0010, $1FFF, $FFF0
    .dbyt $0800, $0020, $0800, $0020, $0800, $0020, $0FFF, $FFE0
    StartIconMask:
    .dbyt $0FFF, $FFE0, $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0
    .dbyt $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0
    .dbyt $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0
    .dbyt $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0
    .dbyt $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0
    .dbyt $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0
    .dbyt $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0, $1FFF, $FFF0
    .dbyt $0FFF, $FFE0, $0FFF, $FFE0, $0FFF, $FFE0, $0FFF, $FFE0
.endproc
