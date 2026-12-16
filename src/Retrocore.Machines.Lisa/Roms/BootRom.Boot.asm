; retrocore: style=strict
;; LISA BOOT ROM: BOOTING
;;
;; Booting (LBRM84, section 3.0), $FE16DE-$FE2543: choosing the boot device, from a key sequence, parameter memory,
;; the I/O slots or the drives attached, and going to the code that boots from it; parameter memory's checksum; the
;; boot menu; booting from a floppy disk, a hard disk or an I/O slot card, with the floppy controller's commands and
;; the hard disk's parallel port protocol; and power cycling (appendix D).

;; Boots (LBRM84, section 3.0): clears the power-up status, then chooses the boot device and boots from it.
.proc StartBoot
    ;; The boot device for power cycling.
    POWER_CYCLING = 15

    ;; The boot device for the monitor.
    MONITOR = 16

    clr.l [PowerUpStatus].w

    ; Boots keeping the power-up status, after a warning that the keyboard or the mouse is disconnected.
    KeepStatus:
    bsr.w ResetPointer

    ; The boot device, into D0: the one a key sequence chose, saving power cycling's in parameter memory; the boot
    ; menu for another key; otherwise the one parameter memory gives when its checksum is good.
    Choose:
    clr.l d0
    btst #StatusBit::BOOT_KEY,d7
    beq NoBootKey
    move.b [BootDevice].w,d0
    cmpi.b #POWER_CYCLING,d0
    bne BootFrom
    bsr.w SetParameterBootDevice
    bra BootFrom
    NoBootKey:
    btst #StatusBit::MENU_KEY,d7
    bne.w BootMenu
    bsr.w CheckParameterMemory
    bcc FromParameters

    ; With no good parameter memory, the ProFile on a Lisa 1, or on a Lisa 2 if it is attached and answers, otherwise
    ; the Sony drive.
    tst.b [SystemType].w
    beq ProFile
    moveq #$01,d2
    bsr.w FindHardDisk
    beq ProFile
    moveq #$01,d0
    bra Slots
    ProFile:
    moveq #$02,d0
    bra Slots
    FromParameters:
    move.b [ParameterBootDevice],d0
    lsr.b #4,d0
    bra BootFrom

    ; But with a card whose ID has bit 12 set and bit 11 clear (a test card) in a slot, a bootable card with ID 1 in a
    ; slot boots instead, from its slot's first port. Without the second, the device stays as chosen: the slot
    ; number D3 restores is positive, so the BPL always branches.
    Slots:
    move.w #$1000,d1
    move.w #$1800,d4
    bsr.w FindSlotCard
    bne BootFrom
    move.w d2,d3
    move.w #$8001,d1
    move.w #$9FFF,d4
    bsr.w FindSlotCard
    beq SlotPort
    move.w d3,d2
    bpl BootFrom
    SlotPort:
    mulu #$0003,d2
    move.w d2,d0

    ; Boots from the device in D0: 0 the upper Twiggy drive on a Lisa 1, or on a Lisa 2 the hard disk, as for 2; 1
    ; the lower Twiggy or the Sony drive; 2 the hard disk on the parallel port (built in on a Lisa 2/10); 3 to 10 a
    ; slot's card (3 to 4 slot 1, 5 to 7 slot 2, 8 to 10 slot 3); 15 power cycling; and 16 the monitor. Any other
    ; device beeps and shows the boot menu.
    BootFrom:
    move.b d0,[BootDevice].w
    tst.b d0
    bne NotDevice0
    tst.b [SystemType].w
    beq UpperTwiggy
    HardDisk:
    bra.w BootFromHardDisk
    UpperTwiggy:
    clr.b d0
    bra Floppy
    NotDevice0:
    cmpi.b #$01,d0
    bne NotDevice1
    move.b #$80,d0
    Floppy:
    bra.w BootFromFloppy
    NotDevice1:
    cmpi.b #$02,d0
    beq HardDisk
    cmpi.b #$04,d0
    bgt NotSlot1
    movea.l #ReadSlotCards::SLOT_1,a1
    bra Slot
    NotSlot1:
    cmpi.b #$07,d0
    bgt NotSlot2
    movea.l #ReadSlotCards::SLOT_1 + $4000,a1
    bra Slot
    NotSlot2:
    cmpi.b #$0A,d0
    bgt NotSlot3
    movea.l #ReadSlotCards::SLOT_1 + $8000,a1
    Slot:
    bra.w BootFromSlot
    NotSlot3:
    cmpi.b #POWER_CYCLING,d0
    beq.w PowerCycle
    cmpi.b #MONITOR,d0
    bne NotMonitor

    ; The monitor; with power cycling on, turns it off and shows its passes, the time and its floppy errors.
    bclr #$00,[RomFlags].w
    bset #$01,[RomFlags].w
    bsr.w ClearMenuBar
    bsr.w StartAlert
    lea [ParameterMemoryBusError,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w CheckParameterMemory
    bcs ToCustomerMode
    move.b [ParameterBootDevice],d0
    lsr.b #4,d0
    cmpi.b #POWER_CYCLING,d0
    bne ToCustomerMode
    clr.b [ParameterBootDevice]
    bclr #$06,[ParameterOptions]
    lea [LoopCountText,pc],a3
    bsr.w ShowText
    movea.l #ParameterLoopCount,a0
    movep.w [$0000,a0],d0
    moveq #$04,d1
    bsr.w ShowHexLine
    moveq #$0C,d6
    bsr.w ShowRunTime
    bsr.w ShowFloppyErrorCount
    ToCustomerMode:
    bsr.w SetBusErrorHandler
    bra.w CustomerMode

    ; A bus error reading parameter memory: enters the monitor with a message.
    ParameterMemoryBusError:
    lea [ParameterMemoryErrorText,pc],a3
    lea [IoBoardImage,pc],a2
    clr.l d0
    bra.w Monitor
    NotMonitor:
    bsr.w ErrorBeep
    bra.w BootMenu
.endproc

;; Checks parameter memory's checksum, over its 32 words at the odd bytes of $FCC181 to $FCC1FF.
;; Out: carry = set if it is bad
;; Keeps: d0, d1, a0
.proc CheckParameterMemory
    movem.l d0-d1/a0,-[a7]
    movea.l #ParameterMemory,a0
    move.w #$001F,d0
    move.w d0,d1
    bsr VerifyChecksum
    movem.l [a7]+,d0-d1/a0
    rts
.endproc

;; Saves a boot device in parameter memory's high nibble of <ParameterBootDevice>, sets its option for the extended
;; memory test, and writes its checksum again.
;; In: d0 = the device, 0 to 15
;; Keeps: d0, d1, a0
.proc SetParameterBootDevice
    movem.l d0-d1/a0,-[a7]
    lsl.b #4,d0
    move.b [ParameterBootDevice],d1
    andi.b #$0F,d1
    or.b d1,d0
    move.b d0,[ParameterBootDevice]
    bset #$06,[ParameterOptions]
    movea.l #ParameterMemory,a0
    moveq #$1E,d0
    bsr WriteChecksum
    movem.l [a7]+,d0-d1/a0
    rts
.endproc

;; Writes the checksum of an area of shared memory, at its odd bytes, in its last word (LBRM84, appendix C): the
;; word that makes <VerifyChecksum>'s sum 0.
;; In: a0 = the area; d0 = its words, less 2
;; Out: a0 = its last word; d3 = the checksum written
WriteChecksum:
    move.w d0,d1
    bsr VerifyChecksum
    not.w d3
    addq.w #1,d3
    movep.w d3,[$0000,a0]
    rts

;; Checks the checksum of an area of memory (LBRM84, appendix C): adds each word to a sum and rotates it left a bit,
;; the last word included, which the sum must leave 0.
;; In: a0 = the area; d0 = its words, less 1; d1 = 0 for memory's words, nonzero for shared memory's odd bytes
;; Out: carry = set if the sum isn't 0; d2 = the last word; d3 = the sum; a0 = after the area
.proc VerifyChecksum
    clr.l d2
    clr.l d3
    Word:
    tst.w d1
    beq Memory
    movep.w [$0000,a0],d2
    addq.l #4,a0
    bra Add
    Memory:
    move.w [a0]+,d2
    Add:
    add.w d2,d3
    rol.w #1,d3
    dbf d0,Word
    tst.w d3
    beq Done
    ori #$01,ccr
    Done:
    rts
.endproc

;; Finds the key code that chooses a boot device, from <BootKeys>.
;; In: d0 = the device
;; Out: d0 = the key's down code in the low byte, $01 there for a device no key chooses, or 2 for a device past the
;;      table
;; Keeps: d2, a2, a3
.proc BootKeyFor
    movem.l d2/a2-a3,-[a7]
    lea [BootKeys,pc],a2
    lea [BootKeysEnd,pc],a3
    clr.l d2
    Find:
    cmp.b d2,d0
    beq Found
    addq.w #1,d2
    addq.l #1,a2
    cmpa.l a2,a3
    bne Find
    moveq #$02,d0
    bra Done
    Found:
    move.b [a2],d0
    Done:
    movem.l [a7]+,d2/a2-a3
    rts
.endproc

;; Finds the first slot whose card's ID, masked, matches, in <SlotCardIds>.
;; In: d1 = the ID to match; d4 = the mask
;; Out: zero = set if found; d2 = the slot, 1 to 3 (3 if none matched); a0 = after its ID
;; Keeps: d0, d3
.proc FindSlotCard
    movem.l d0/d3,-[a7]
    moveq #$00,d2
    moveq #$02,d3
    lea [SlotCardIds].w,a0
    Slot:
    addq.w #1,d2
    move.w [a0]+,d0
    and.w d4,d0
    cmp.w d1,d0
    beq Done
    dbf d3,Slot
    tst.w d2
    Done:
    movem.l [a7]+,d0/d3
    rts
.endproc

;; The boot menu (LBRM84, section 3.0): counts the devices it can boot from, the drives built in, a hard disk on the
;; parallel port if it answers (waiting for one warming up) and the icons of the bootable slot cards, at most 10, and
;; draws a box that tall titled <StartupFromText>; then adds an item for each, with its icon and its boot key, and
;; boots from the one chosen with the mouse or a key. An error reading the choice shows the I/O board's error.
.proc BootMenu
    andi.b #$0F,[RomFlags].w
    clr.w [MenuItems].w

    ; The count: the lower drive, the upper one on a Lisa 1, then the hard disk.
    moveq #$01,d6
    tst.b [SystemType].w
    bne Lisa2
    addq.w #1,d6
    Lisa2:
    moveq #$01,d2
    bsr.w FindHardDisk
    bne Slots
    addq.w #1,d6

    ; Then each bootable slot card's icons.
    Slots:
    clr.l d4
    bsr.w ReadSlotCards
    lea [SlotCardIds].w,a0
    move.w [a0]+,d0
    bpl Slot2
    movea.l #ReadSlotCards::SLOT_1,a2
    bsr.w CountSlotIcons
    bcs Slot2
    andi.w #$0003,d3
    add.w d3,d6
    Slot2:
    move.w [a0]+,d0
    bpl Slot3
    movea.l #ReadSlotCards::SLOT_1 + $4000,a2
    bsr.w CountSlotIcons
    bcs Slot3
    andi.w #$0003,d3
    add.w d3,d6
    Slot3:
    move.w [a0]+,d0
    bpl Limit
    movea.l #ReadSlotCards::SLOT_1 + $8000,a2
    bsr.w CountSlotIcons
    bcs Limit
    andi.w #$0003,d3
    add.w d3,d6
    Limit:
    cmpi.b #$0A,d6
    ble Draw
    moveq #$0A,d6

    ; The box, 18 bytes wide and 34 lines for each item; the first item's box and icon go at lines 16 and 18.
    Draw:
    moveq #$12,d0
    move.l d6,d1
    mulu #$0022,d1
    lea [StartupFromText,pc],a3
    bsr.w PullDownMenu
    move.w #$05A2,[MenuItemBox].w
    move.w #$0658,[MenuItemIcon].w

    ; The upper drive: a Lisa 1's upper Twiggy, or a Lisa 2/10's hard disk if it answers (without waiting), as device 0.
    move.b [SystemType].w,d0
    beq Lisa1
    cmpi.b #$03,d0
    bne Lower
    clr.l d2
    bsr.w FindHardDisk
    bne Lower
    lea [BuiltInDiskImage,pc],a2
    bra Upper
    Lisa1:
    lea [FloppyImage,pc],a2
    moveq #$01,d1
    Upper:
    moveq #$00,d2
    moveq #-$01,d3
    bsr.w AddBootMenuItem

    ; The lower drive, the lower Twiggy or the Sony drive, as device 1.
    Lower:
    lea [FloppyImage,pc],a2
    moveq #$02,d1
    moveq #$01,d2
    moveq #-$01,d3
    bsr.w AddBootMenuItem

    ; Except on a Lisa 2/10, the ProFile on the parallel port if it answers (without waiting), as device 2.
    clr.l d2
    cmpi.b #$03,d0
    beq AddSlots
    bsr.w FindHardDisk
    bne AddSlots
    lea [ProFileImage,pc],a2
    moveq #$02,d2
    moveq #-$01,d3
    bsr.w AddBootMenuItem

    ; The bootable slot cards, from devices 3, 6 and 9.
    AddSlots:
    clr.l d0
    lea [SlotCardIds].w,a0
    move.w [a0]+,d0
    bpl AddSlot2
    movea.l #ReadSlotCards::SLOT_1,a2
    moveq #$01,d1
    moveq #$03,d2
    bsr.w AddSlotMenuItems
    AddSlot2:
    move.w [a0]+,d0
    bpl AddSlot3
    movea.l #ReadSlotCards::SLOT_1 + $4000,a2
    moveq #$02,d1
    moveq #$06,d2
    bsr.w AddSlotMenuItems
    AddSlot3:
    move.w [a0]+,d0
    bpl Choose
    movea.l #ReadSlotCards::SLOT_1 + $8000,a2
    moveq #$03,d1
    move.w #$0009,d2
    bsr.w AddSlotMenuItems

    ; The choice: the item's boot key gives the device.
    Choose:
    bsr.w ShowPointer
    bset #$05,[RomFlags].w
    bsr.w WaitForChoice
    bcs.w ContinueTests::CopsError
    bsr.w ChooseBootDevice
    bsr.w HidePointer
    bsr.w DrawDesktop
    bra.w StartBoot::Choose
.endproc

;; Finds a hard disk on the parallel port (LBRM84, section 3.0): one attached and not busy, or busy and, with D2
;; nonzero, done warming up while <WaitImage> shows (LBRM84: at most 100 seconds), that then answers the handshake's
;; $01 (the ROM answers $00).
;; In: d2 = nonzero to wait for a drive warming up
;; Out: zero = set if one answered
;; Keeps: d0, d2, d4, d6, a0
.proc FindHardDisk
    movem.l d0/d2/d4/d6/a0,-[a7]
    bsr.w SetUpParallelPort
    bne Done
    bsr.w CheckHardDiskReady
    tst.b d0
    beq Handshake
    tst.b d2
    beq Result
    clr.l d0
    bsr.w ShowWait
    bsr.w WaitHardDiskWarmUp
    movem.l d0/a0,-[a7]
    bsr.w DrawDesktop
    movem.l [a7]+,d0/a0
    tst.b d0
    bne Restore
    Handshake:
    andi.b #$EF,[a0]
    bsr.w WaitHardDiskBusy
    bne Answer
    cmpi.b #$01,[$0078,a0]
    beq Answer
    moveq #$52,d0
    Answer:
    moveq #$00,d3
    bsr.w AnswerHardDisk
    bsr.w WaitHardDiskReady
    Restore:
    clr.b [$0018,a0]
    ori.b #$18,[a0]
    Result:
    tst.w d0
    Done:
    movem.l [a7]+,d0/d2/d4/d6/a0
    rts
.endproc

;; Adds a boot menu item for a device, chosen by its boot key, through <AddMenuItem> at <MenuItemBox>.
;; In: d1 = the drive's number, for a Lisa 1's floppy icon; d2 = the device; d3 = negative if the
;;     icon is compressed; a2 = the icon
;; Keeps: d0, a1
.proc AddBootMenuItem
    movem.l d0/a1,-[a7]
    move.w d2,d0
    bsr.w BootKeyFor
    movea.w [MenuItemBox].w,a1
    bsr AddMenuItem
    movem.l [a7]+,d0/a1
    rts
.endproc

;; Adds a menu item to <MenuItems>, its box 144 pixels wide and 34 lines tall, and draws its icon at <MenuItemIcon>
;; (with the drive's number on a Lisa 1's floppy icon) and, 12 lines down and 13 bytes in, Apple and the key's
;; character; then moves both a box down.
;; In: d0 = the item's ID, its key's code; d1 = the drive's number; d3 = negative if the icon is compressed, otherwise
;;     it is 6 bytes by 32 lines; a1 = the box's screen offset; a2 = the icon
;; Keeps: d0-d4, a0, a2, a5
.proc AddMenuItem
    movem.l d0-d4/a0/a2/a5,-[a7]
    lea [MenuItems].w,a0
    move.w [a0],d2
    mulu #$0005,d2
    add.w d2,d2
    addq.w #1,[a0]+
    move.w d0,[$00,a0,d2.w]
    bsr.w KeyCharacter
    move.w d0,d4
    bsr.w PlaceOf
    mulu #$0008,d6
    move.w d6,[$02,a0,d2.w]
    move.w d5,[$04,a0,d2.w]
    move.w #$0090,d0
    add.w d0,d6
    move.w d6,[$06,a0,d2.w]
    addi.w #$0022,d5
    move.w d5,[$08,a0,d2.w]
    suba.l a6,a6
    movea.w [MenuItemIcon].w,a6
    movea.l a6,a1
    adda.l [ScreenBase].w,a6
    tst.b d3
    bpl Uncompressed
    bsr.w DecompressIcon
    lea [FloppyImage,pc],a0
    cmpa.l a0,a2
    bne Key
    movea.l a1,a5
    bsr.w ShowIconNumber
    bra Key
    Uncompressed:
    bsr.w DrawIcon
    Key:
    adda.w #$0445,a1
    bsr.w PlaceOf
    clr.w d0
    bsr.w ShowCharacter
    move.w d4,d0
    bsr.w ShowCharacter
    movea.w [MenuItemBox].w,a1
    adda.w #$0BF4,a1
    move.w a1,[MenuItemBox].w
    movea.w [MenuItemIcon].w,a1
    adda.w #$0BF4,a1
    move.w a1,[MenuItemIcon].w
    nop
    movem.l [a7]+,d0-d4/a0/a2/a5
    rts
.endproc

;; Adds a bootable slot card's boot menu items: one with <SlotCardImage> and the slot's number for a card without
;; icons, otherwise one for its first icon and one for its second unless its count's low two bits are 1, from its
;; ROM's icon table (<CountSlotIcons>), as the slot's devices in order. A card whose ROM fails its check adds none.
;; In: d0 = the card's ID; d1 = the slot; d2 = the slot's first device; a2 = the slot's card
;; Keeps: d0-d4, a0-a2
.proc AddSlotMenuItems
    movem.l d0-d4/a0-a2,-[a7]
    btst #$0D,d0
    bne Icons
    lea [SlotCardImage,pc],a2
    moveq #-$01,d3
    movea.w [MenuItemIcon].w,a1
    bsr.w AddBootMenuItem
    lea [SlotCardImage,pc],a2
    movea.l a1,a5
    bsr.w ShowIconNumber
    bra Done
    Icons:
    bsr CountSlotIcons
    bcs Done
    movea.l #BootLoad - 4,a1
    move.l d3,d4
    andi.w #$0003,d4
    movea.l a2,a0
    move.w [a0]+,d1
    movea.l a1,a2
    adda.w d1,a2
    bsr.w AddBootMenuItem
    subq.w #1,d4
    beq Done
    move.w [a0]+,d1
    addq.w #1,d2
    movea.l a1,a2
    adda.w d1,a2
    bsr.w AddBootMenuItem
    Done:
    movem.l [a7]+,d0-d4/a0-a2
    rts
.endproc

;; Counts a slot card's icons for the boot menu: 1 for a card without icons (ID bit 13 clear); otherwise checks its
;; ROM, copying it to $1FFFC, and reads the count from its icon table, at the offset its ROM's fifth word gives with
;; bit 0 set, the icons' offsets following.
;; In: d0 = the card's ID; a2 = the slot's card
;; Out: carry = set if its ROM failed the check; d3 = 1, or the icon table's first byte, the count in bits 0-1 and
;;      bit 7 set if the icons are compressed; a2 = the icons' offsets, for a card with icons
;; Keeps: d0, d2
.proc CountSlotIcons
    movem.l d0/d2,-[a7]
    btst #$0D,d0
    beq NoIcons
    clr.l d4
    bsr.w CheckSlotRom
    bcs Done
    clr.l d3
    move.w [BootLoad + 4],d3
    bset #$00,d3
    movea.l #BootLoad - 4,a2
    adda.l d3,a2
    move.b [a2]+,d3
    bra Done
    NoIcons:
    moveq #$01,d3
    Done:
    movem.l [a7]+,d0/d2
    rts
.endproc


;; Boots from a floppy drive (LBRM84, section 3.0): shows <WaitImage>, enables the drive's interrupts, clears any
;; pending, and reads track 0, sector 0's header and data to <BootLoad>; then, if the header holds the boot file ID
;; $AAAA, runs it, an exception while it starts going to <FloppyBootFault> or <FloppyBootException>. After a read that
;; fails other than by timing out, or a header without the ID, it reads track 1 and then track 0 again; a failure there,
;; or still no ID (error 38, a bad header), goes to <FloppyBootError>, as does the first read timing out, the controller
;; not taking the interrupt mask command or its interrupt staying pending, as error 39. A bus error reaching the
;; controller goes to <FloppyBusError>.
;; In: d0 = the drive, $00 the upper Twiggy, $80 the lower drive (a Twiggy or the Sony drive)
.proc BootFromFloppy
    lea [FloppyBusError,pc],a3
    move.l a3,[BusErrorVector].w
    move.b d0,[FloppyBootDrive].w
    bsr.w ShowWait
    movea.l #FloppyShared,a0
    movea.l #BootLoad - 12,a1
    movea.l #BootLoad,a2
    clr.l d1
    andi.l #$000000FF,d0
    tst.w d0
    bne Lower
    move.b #$08,[$0002,a0]
    bra Command
    Lower:
    move.b #$80,[$0002,a0]

    ; The drive into D1's high byte, with side, sector and track 0; then its interrupts on.
    Command:
    ror.l #8,d0
    or.l d0,d1
    move.b #$86,[a0]
    bsr.w WaitFloppyCommand
    bcs.w FloppyBootError
    movea.l #KeyboardVia,a3
    bclr #$04,[$0004,a3]
    bsr.w ClearFloppyInterrupts
    bcs.w FloppyBootError
    clr.w d0
    bsr.w ReadBootSector
    bcc CheckId
    cmpi.b #$27,d0
    beq.w FloppyBootError::Error
    bra Retry
    CheckId:
    move.w [$0004,a1],d0
    cmpi.w #$AAAA,d0
    beq Found
    Retry:
    move.b #$01,d1
    clr.w d0
    bsr.w ReadBootSector
    bcs FloppyBootError::Error
    clr.b d1
    clr.w d0
    bsr.w ReadBootSector
    bcs FloppyBootError::Error
    move.w [$0004,a1],d0
    cmpi.w #$AAAA,d0
    beq Found
    moveq #$26,d0
    bra FloppyBootError::Error
    Found:
    clr.l [DeviceError].w
    lea [FloppyBootFault,pc],a3
    lea [FloppyBootException,pc],a4
    bsr.w SetBootVectors
    movea.l #BootLoad,a2
    ; Falls into RunBootCode.
.endproc

;; Runs loaded boot code: resets the COPS, clearing <CopsResetCodes>' first byte, and jumps to it, D0 and A0 as they
;; were.
;; In: a2 = the code
.proc RunBootCode
    movem.l d0/a0,-[a7]
    bsr.w HoldCopsReset
    bsr.w ReleaseCopsReset
    clr.b [CopsResetCodes].w
    movem.l [a7]+,d0/a0
    jmp [a2]
.endproc

;; A floppy boot's error: notes it in <DeviceError>; then, unless the error is 39 (a timeout), clears the controller's
;; interrupts, notes three of its bytes (shared memory bytes $5D, $62 and $2C) in <DeviceErrorData> if that worked, and
;; either way ejects the disk and turns the drives' interrupts off. Then, for error 7 (no disk), shows
;; <InsertDisketteImage>; otherwise shows <DisketteImage> for errors 23 (a read error), 38 (a bad header) and 75 (the
;; boot code failed), or <IoBoardImage>, and the error code; on a Lisa 1 a diskette's icon has the drive's number.
;; Either way it sounds three high tones and goes on to the monitor. Entered here, the error is 39, the controller
;; timing out.
.proc FloppyBootError
    moveq #$27,d0

    ; Entered here: D0 = the error.
    Error:
    move.b d0,[DeviceError].w
    cmpi.b #$27,d0
    beq Show
    bsr.w ClearFloppyInterrupts
    bcs Eject
    move.b [$00BA,a0],[DeviceErrorData + 1].w
    move.b [$00C4,a0],[DeviceErrorData].w
    move.b [$0058,a0],[DeviceErrorData + 2].w

    ; Entered here after the boot code failed, its error noted.
    Eject:
    bsr.w EjectFloppy
    bsr.w DisableFloppyInterrupts
    Show:
    bsr.w SetBusErrorHandler
    bsr.w FloppyErrorIcon
    move.b [DeviceError].w,d0
    cmpi.b #$07,d0
    bne NotInserted
    lea [InsertDisketteImage,pc],a2
    bsr.w ShowAlertIcon
    movea.w #$287E,a5
    bsr.w ShowIconNumber
    bra.w ShowBootError::Tones
    NotInserted:
    cmpi.b #$17,d0
    beq Diskette
    cmpi.b #$26,d0
    beq Diskette
    cmpi.b #$4B,d0
    bne IoBoard
    Diskette:
    bsr.w ShowNumberedIcon
    bra Code
    IoBoard:
    lea [IoBoardImage,pc],a2
    bsr.w ShowCrossedIcon
    Code:
    bra.w ShowBootError
.endproc

;; While floppy boot code starts, a bus or address error: saves its extra words, then as <FloppyBootException>.
FloppyBootFault:
    lea [FloppyBootException,pc],a4
    bra SaveFaultWords

;; While floppy boot code starts, another exception: saves it and notes error 75 (the boot failed), then
;; <FloppyBootFailed>.
FloppyBootException:
    lea [FloppyBootFailed,pc],a4
    bra BootCodeFailed

;; Floppy boot code failed: ejects the disk and shows the error. A0 still holds what <SetVectors> left
;; (<Exceptions::LineAOrF>), not <FloppyShared>, so the command clearing the controller's interrupts goes there, not to
;; the controller; the wait that follows sets A0 for the rest.
FloppyBootFailed:
    bra FloppyBootError::Eject

;; Saves a bus or address error's extra words, its function code, address and instruction, from the stack, then goes
;; on.
;; In: a4 = where to go on
.proc SaveFaultWords
    move.w [a7]+,[ExceptionFunctionCode].w
    move.l [a7]+,[ExceptionAddress].w
    move.w [a7]+,[ExceptionInstruction].w
    jmp [a4]
.endproc

;; Saves an exception from the stack, its status and PC, and the registers; resets the stack and the vectors; and notes
;; error 75 (the boot failed) in <DeviceError>; then goes on.
;; In: a4 = where to go on
.proc BootCodeFailed
    move.w [a7]+,[ExceptionStatus].w
    move.l [a7]+,[ExceptionPc].w
    bsr.w SaveRegisters
    movea.w #InitialStack,a7
    bsr.w SetVectors
    moveq #$4B,d0
    move.b d0,[DeviceError].w
    jmp [a4]
.endproc

;; Turns both floppy drives' interrupts off, clearing interrupt mask bits $88 (command $87).
;; Out: carry = set if the controller didn't take the command; a0 = <FloppyShared>
.proc DisableFloppyInterrupts
    movea.l #FloppyShared,a0
    move.b #$88,[$0002,a0]
    move.b #$87,[a0]
    bsr.w WaitFloppyCommand
    rts
.endproc

;; The icon for a floppy boot's error and the drive's number, 1 for the upper drive, 2 for the lower.
;; Out: d1 = the number; a2 = <DisketteImage>
.proc FloppyErrorIcon
    lea [DisketteImage,pc],a2
    move.b [FloppyBootDrive].w,d1
    tst.b d1
    bne Lower
    moveq #$01,d1
    bra Done
    Lower:
    moveq #$02,d1
    Done:
    rts
.endproc

;; Reads a floppy sector as <ReadFloppySector> does, with the boot's timeout, $C00000 polls.
.proc ReadBootSector
    move.l #$00C00000,d2
    ; Falls into ReadFloppySector.
.endproc

;; Reads a floppy sector (LBRM84, appendix C), interrupts masked: clears a pending interrupt, has the controller read
;; (RWTS command $81, read $00), waits for its interrupt, takes its error status and clears its interrupts ($CC);
;; then, without an error, copies the sector's 12-byte header (shared memory bytes $1F4 on) and 512 bytes of data
;; (bytes $200 on).
;; In: d0 = the speed; d1 = the drive, side, sector and track, a byte each from the high one; d2 = the timeout, in
;;     polls; a0 = <FloppyShared>; a1 = where the header goes; a2 = where the data goes
;; Out: carry = set if it failed; d0 = 0, the controller's error, or 39 if it timed out
;; Keeps: d1-d3, a1-a4
.proc ReadFloppySector
    movem.l d3/a1-a4,-[a7]
    move sr,-[a7]
    ori #$0700,sr
    bsr.w ClearPendingFloppyInterrupts
    movep.l d1,[$0004,a0]
    move.b d0,[$000C,a0]
    clr.b [$0002,a0]
    move.b #$81,[a0]
    bsr.w WaitFloppyInterrupt
    bcs Timeout
    move.b [$0010,a0],d0
    move.b #$CC,[$0002,a0]
    move.b #$85,[a0]
    bsr WaitFloppyCommand
    bcs Timeout
    tst.b d0
    bne Failed
    lea [$03E8,a0],a4
    movep.l [$0000,a4],d3
    move.l d3,[a1]+
    movep.l [$0008,a4],d3
    move.l d3,[a1]+
    movep.l [$0010,a4],d3
    move.l d3,[a1]+
    lea [$0400,a0],a4
    move.w #$001F,d0
    Copy:
    movep.l [$0000,a4],d3
    move.l d3,[a2]+
    movep.l [$0008,a4],d3
    move.l d3,[a2]+
    movep.l [$0010,a4],d3
    move.l d3,[a2]+
    movep.l [$0018,a4],d3
    move.l d3,[a2]+
    adda.w #$0020,a4
    dbf d0,Copy
    bra Read
    Timeout:
    moveq #$27,d0
    Failed:
    move [a7]+,sr
    ori #$01,ccr
    bra Done
    Read:
    move [a7]+,sr
    clr.l d0
    Done:
    movem.l [a7]+,d3/a1-a4
    rts
.endproc

;; Waits for the floppy controller to take a command, its byte 0 back to 0, at most $120000 polls, polling byte 0 only
;; while DSKDIAG (the parallel port VIA's PB6, made an input) is high.
;; Out: carry = set if it timed out; a0 = <FloppyShared>
;; Keeps: d3, a3
.proc WaitFloppyCommand
    movem.l d3/a3,-[a7]
    move.l #$00120000,d3
    movea.l #FloppyShared,a0
    movea.l #ParallelVia,a3
    andi.b #$BF,[$0010,a3]
    Poll:
    tst.b [a0]
    beq Done
    Diagnostic:
    btst #$06,[a3]
    bne Next
    subq.l #1,d3
    bne Diagnostic
    bra TimedOut
    Next:
    subq.l #1,d3
    bne Poll
    TimedOut:
    ori #$01,ccr
    Done:
    movem.l [a7]+,d3/a3
    rts
.endproc

;; Waits for the floppy controller's interrupt, the keyboard VIA's PB4 high.
;; In: d2 = the timeout, in polls
;; Out: carry = set if it timed out (left as it was if PB4 is already high); a3 = <KeyboardVia>
.proc WaitFloppyInterrupt
    move.l d2,d3
    movea.l #KeyboardVia,a3
    Poll:
    btst #$04,[a3]
    bne Done
    subq.l #1,d3
    bne Poll
    ori #$01,ccr
    Done:
    rts
.endproc

;; Ejects the disk: clears the controller's interrupts, has it unclamp the disk (RWTS command $81, unclamp $02), waits
;; for its interrupt, $180000 polls, and clears its interrupts again.
;; In: a0 = <FloppyShared>
;; Out: carry = set if it failed
.proc EjectFloppy
    bsr ClearFloppyInterrupts
    bcs Done
    move.l #$00180000,d2
    move.b #$02,[$0002,a0]
    move.b #$81,[a0]
    bsr WaitFloppyInterrupt
    bcs Done
    bsr ClearFloppyInterrupts
    Done:
    rts
.endproc

;; Clears all the floppy controller's interrupts (command $85, $FF), then waits, 25 polls, for the keyboard VIA's PB4
;; to go low; whether the controller took the command isn't checked.
;; In: a0 = <FloppyShared>
;; Out: carry = set if PB4 stayed high; a3 = <KeyboardVia>
.proc ClearFloppyInterrupts
    move.b #$FF,[$0002,a0]
    move.b #$85,[a0]
    bsr WaitFloppyCommand
    movea.l #KeyboardVia,a3
    moveq #$19,d3
    Poll:
    btst #$04,[a3]
    beq Done
    subq.w #1,d3
    bne Poll
    ori #$01,ccr
    Done:
    rts
.endproc

;; Clears the floppy controller's interrupts if one is pending (the keyboard VIA's PB4 high).
;; In: a0 = <FloppyShared>
.proc ClearPendingFloppyInterrupts
    movea.l #KeyboardVia,a3
    btst #$04,[a3]
    beq Done
    bsr ClearFloppyInterrupts
    Done:
    rts
.endproc

;; Shows <WaitImage>.
;; Out: a2 = <WaitImage>
.proc ShowWait
    lea [WaitImage,pc],a2
    bsr.w ShowAlertIcon
    rts
.endproc

;; Points the exception vectors at boot handlers while boot code starts: bus and address errors (vectors 2 and 3) at
;; one, vectors 4 to 23 and 32 to 63 (the traps and those after) at another.
;; In: a3 = the bus and address error handler; a4 = the other handler
.proc SetBootVectors
    movea.w #$0008,a0
    move.l a3,[a0]+
    move.l a3,[a0]+
    moveq #$14,d1
    Low:
    move.l a4,[a0]+
    subq.w #1,d1
    bne Low
    movea.w #$0080,a0
    moveq #$20,d1
    High:
    move.l a4,[a0]+
    subq.w #1,d1
    bne High
    rts
.endproc


;; Boots from the hard disk (LBRM84, section 3.0), a ProFile on the parallel port or a Lisa 2/10's built-in one:
;; shows <WaitImage> and reads block 0's 20-byte header and data to <BootLoad> (waiting up to $1200000 polls for the
;; drive to be ready, 10 retries, sparing threshold 3); then, if the header holds the boot file ID $AAAA, runs it, an
;; exception while it starts going to <HardDiskBootFault> or <HardDiskBootException>. A failed read, or a header
;; without the ID (error 84), goes to <HardDiskBootError>.
.proc BootFromHardDisk
    bsr ShowWait
    movea.l #BootLoad - 20,a1
    movea.l #BootLoad,a2
    clr.l d1
    move.l #$01200000,d2
    moveq #$0A,d3
    moveq #$03,d4
    bsr.w ReadHardDiskBlock
    bcs HardDiskBootError
    move.w [$0004,a1],d0
    cmpi.w #$AAAA,d0
    beq Found
    moveq #$54,d0
    bra HardDiskBootError
    Found:
    lea [HardDiskBootFault,pc],a3
    lea [HardDiskBootException,pc],a4
    bsr SetBootVectors
    movea.l #BootLoad,a2
    bra.w RunBootCode
.endproc

;; A hard disk boot's error: with no drive attached (error 80) and no boot key, restores the gray background, beeps and
;; shows the boot menu (<StartBoot>); otherwise shows <ProFileImage>, or <BuiltInDiskImage> on a Lisa 2/10, and the
;; error.
;; In: d0 = the error
.proc HardDiskBootError
    cmpi.b #$03,[SystemType].w
    beq BuiltIn
    lea [ProFileImage,pc],a2
    bra Check
    BuiltIn:
    lea [BuiltInDiskImage,pc],a2
    Check:
    cmpi.b #$50,d0
    bne Show
    btst #StatusBit::BOOT_KEY,d7
    bne Show
    bsr.w DrawDesktop
    bra.w StartBoot::NotMonitor
    Show:
    bsr.w ShowCrossedIcon
    ; Falls into ShowBootError.
.endproc

;; Shows a boot error's code, then sounds three high tones, clears the top of the screen and goes to the monitor in
;; customer mode (<RomFlags> bit 0 set, bit 1 clear).
;; In: d0 = the error
.proc ShowBootError
    bsr.w ShowErrorCode

    ; Entered here: the tones, without the code.
    Tones:
    bsr.w HighTone
    bsr.w HighTone
    bsr.w HighTone
    bsr.w ClearMenuBar
    andi.b #$FC,[RomFlags].w
    bset #$00,[RomFlags].w
    bra.w CustomerMode
.endproc

;; While hard disk boot code starts, a bus or address error: saves its extra words, then as <HardDiskBootException>.
HardDiskBootFault:
    lea [HardDiskBootException,pc],a4
    bra.w SaveFaultWords

;; While hard disk boot code starts, another exception: saves it and notes error 75 (the boot failed), then
;; <HardDiskBootFailed>.
HardDiskBootException:
    lea [HardDiskBootFailed,pc],a4
    bra.w BootCodeFailed

;; Hard disk boot code failed: shows the error.
HardDiskBootFailed:
    bra HardDiskBootError

;; Reads a hard disk block from a ProFile on the parallel port (LBRM84, appendix C), interrupts masked: checks one is
;; attached (error 80) and waits for it to be ready (error 81); sends the read command, then again after waiting for the
;; drive, then again after resetting it, failing after the third (the waits change D4, so the tries after a wait send
;; what is left of a wait's count as the sparing threshold); sends it once more if the status says the drive was reset
;; (status byte 3, bit 7); fails with error 83 if the status has an error bit ($C140C000); then reads the block's
;; 20-byte header and 512 bytes of data.
;; In: d1 = the block; d2 = the polls to wait for the drive to be ready; d3 = the retry count; d4 = the sparing
;;     threshold; a1 = where the header goes; a2 = where the data goes
;; Out: carry = set if it failed; d0 = 0 or the error (80 to 83, or 85); d1 = the 4 status bytes, if any is nonzero;
;;      a0 = <ParallelVia>; the status in <DeviceError> and <DeviceErrorData>
;; Keeps: d2-d7, a1-a6
.proc ReadHardDiskBlock
    movem.l d2-d7/a1-a6,-[a7]
    move sr,-[a7]
    ori #$0700,sr
    bsr SetUpParallelPort
    beq Ready
    moveq #$50,d0
    bra Failed
    Ready:
    btst #$01,[a0]
    bne Send
    subq.l #1,d2
    bne Ready
    moveq #$51,d0
    bra Failed
    Send:
    bsr.w SendHardDiskCommand
    bcc CheckReset
    bsr.w WaitHardDiskReady
    bsr.w SendHardDiskCommand
    bcc CheckReset
    bsr.w ResetHardDisk
    bsr.w WaitHardDiskReady
    bsr.w SendHardDiskCommand
    bcs Failed
    CheckReset:
    tst.w [DeviceErrorData + 1].w
    bpl CheckStatus
    bsr.w SendHardDiskCommand
    bcs Failed
    CheckStatus:
    tst.l [DeviceError].w
    beq Read
    move.l [DeviceError].w,d1
    move.l d1,d0
    andi.l #$C140C000,d0
    beq Read
    moveq #$53,d0
    bra Failed
    Read:
    moveq #$04,d0
    bsr ReadParallelBytes
    moveq #$7F,d0
    movea.l a2,a1
    bsr ReadParallelBytes
    bra Done
    Failed:
    move [a7]+,sr
    ori #$01,ccr
    bra Return
    Done:
    move [a7]+,sr
    clr.l d0
    Return:
    movem.l [a7]+,d2-d7/a1-a6
    rts
.endproc

;; Sets the parallel port up for a hard disk: the keyboard VIA's PB5 and PB7 (CRES/, the drive's reset) high outputs;
;; on the parallel port VIA, the handshake modes, port A an input, PB2 (DEN/) low and PB3 (DR/W) and PB4 (CMD/)
;; high, outputs, and PB0 (OCD) and PB1 (BSY/) inputs.
;; Out: zero = set if a drive is attached (OCD low); d0 = 0; a0 = <ParallelVia>; a3 = <KeyboardVia>
.proc SetUpParallelPort
    clr.l d0
    movea.l #KeyboardVia,a3
    ori.b #$a0,[a3]
    ori.b #$a0,[$0004,a3]
    movea.l #ParallelVia,a0
    andi.b #$7B,[$0060,a0]
    ori.b #$6B,[$0060,a0]
    clr.b [$0018,a0]
    ori.b #$18,[a0]
    andi.b #$FB,[a0]
    andi.b #$FC,[$0010,a0]
    ori.b #$1C,[$0010,a0]
    btst #$00,[a0]
    rts
.endproc

;; Reads bytes from the parallel port, port A with its handshake, four at a time.
;; In: d0 = the groups of four, less 1; a0 = <ParallelVia>; a1 = where they go
;; Out: a1 = after them
.proc ReadParallelBytes
    move.b [$0008,a0],[a1]+
    move.b [$0008,a0],[a1]+
    move.b [$0008,a0],[a1]+
    move.b [$0008,a0],[a1]+
    dbf d0,ReadParallelBytes
    rts
.endproc

;; Sends a hard disk a command, the 6 bytes at $0304 (the command and block, the retry count, the sparing threshold),
;; through <SendHardDiskCommandBytes>; then a second handshake, expecting $02, and reads the 4 status bytes into
;; <DeviceError> and <DeviceErrorData>.
;; In: d1 = the command in the high byte and the block; d3 = the retry count; d4 = the sparing threshold;
;;     a0 = <ParallelVia>
;; Out: carry = set if it failed; d0 = the error; a3 = after the status, after the command bytes, or at them if the
;;      first handshake failed
.proc SendHardDiskCommand
    movea.w #$0304,a3
    move.l d1,[a3]
    move.b d3,[$0004,a3]
    move.b d4,[$0005,a3]
    bsr SendHardDiskCommandBytes
    bcs Done
    moveq #$02,d2
    bsr HardDiskHandshake
    bcs Done
    movea.w #DeviceError,a3
    move.b [$0008,a0],[a3]+
    move.b [$0008,a0],[a3]+
    move.b [$0008,a0],[a3]+
    move.b [$0008,a0],[a3]+
    Done:
    rts
.endproc

;; The command handshake, expecting $01; then writes the 6 command bytes to port A, with its handshake. A failed
;; handshake fails it: the second try after a short wait is never reached, as D0 still holds the first one's error.
;; In: a0 = <ParallelVia>; a3 = the bytes
;; Out: carry = set if it failed; d0 = the error
;; Keeps: d2, d4
.proc SendHardDiskCommandBytes
    movem.l d2/d4,-[a7]
    moveq #$01,d2
    bsr HardDiskHandshake
    bcc Write
    cmpi.b #$55,d0
    beq Failed
    bsr.w CheckHardDiskReady
    tst.b d0
    bne Failed
    bsr HardDiskHandshake
    bcs Done
    Write:
    andi.b #$F7,[a0]
    move.b #$FF,[$0018,a0]
    move.w #$0005,d0
    Byte:
    move.b [a3]+,[$0008,a0]
    dbf d0,Byte
    ori.b #$08,[a0]
    clr.b [$0018,a0]
    bra Done
    Failed:
    ori #$01,ccr
    Done:
    movem.l [a7]+,d2/d4
    rts
.endproc

;; A handshake with the hard disk: lowers CMD/, waits for BSY/ to go low, reads the drive's response and answers $55
;; if it is the one expected, otherwise $00 (error 82), raising CMD/; then, if it was, waits for the drive to be ready.
;; In: d2 = the response expected; a0 = <ParallelVia>
;; Out: carry = set if it failed; d0 = 0, 82, or 85 for a timeout
;; Keeps: d1-d4
.proc HardDiskHandshake
    movem.l d1-d4,-[a7]
    andi.b #$EF,[a0]
    clr.b [$0018,a0]
    clr.l d0
    bsr WaitHardDiskBusy
    bne Restore
    move.b [$0078,a0],d1
    clr.b d3
    cmp.b d2,d1
    beq Expected
    moveq #$52,d0
    bra Answer
    Expected:
    moveq #$55,d3
    Answer:
    bsr AnswerHardDisk
    tst.b d0
    bne Restore
    bsr WaitHardDiskReady
    Restore:
    clr.b [$0018,a0]
    ori.b #$18,[a0]
    tst.b d0
    beq Done
    ori #$01,ccr
    Done:
    movem.l [a7]+,d1-d4
    rts
.endproc

;; Waits, $FFFF polls, for the hard disk's BSY/ (the parallel port VIA's PB1) to go low.
;; In: a0 = <ParallelVia>
;; Out: zero = set if it did; d0 = 85 if it timed out
.proc WaitHardDiskBusy
    move.w #$FFFF,d4
    Poll:
    btst #$01,[a0]
    beq Done
    subq.w #1,d4
    bne Poll
    moveq #$55,d0
    Done:
    rts
.endproc

;; Answers the hard disk: lowers DR/W (PB3) and CMD/ (PB4), makes port A an output with the answer on it, and raises
;; CMD/.
;; In: d3 = the answer; a0 = <ParallelVia>
.proc AnswerHardDisk
    andi.b #$E7,[a0]
    move.b #$FF,[$0018,a0]
    move.b d3,[$0078,a0]
    ori.b #$10,[a0]
    rts
.endproc

;; Waits, $180000 polls, for the hard disk to be ready, as <PollHardDiskReady>.
.proc WaitHardDiskReady
    move.l #$00180000,d4
    bra PollHardDiskReady
.endproc

;; Waits, $1200000 polls, for a hard disk warming up to be ready, as <PollHardDiskReady>.
.proc WaitHardDiskWarmUp
    move.l #$01200000,d4
    bra PollHardDiskReady
.endproc

;; Waits briefly, $500 polls, for the hard disk to be ready, as <PollHardDiskReady>.
.proc CheckHardDiskReady
    move.l #$00000500,d4
    ; Falls into PollHardDiskReady.
.endproc

;; Waits for the hard disk's BSY/ (the parallel port VIA's PB1) to go high.
;; In: d4 = the polls; a0 = <ParallelVia>
;; Out: d0 = 85 if it timed out, otherwise as it was
.proc PollHardDiskReady
    btst #$01,[a0]
    bne Done
    subq.l #1,d4
    bne PollHardDiskReady
    moveq #$55,d0
    Done:
    rts
.endproc

;; Resets the hard disk, pulsing CRES/ (the keyboard VIA's PB7) low.
;; Out: a3 = <KeyboardVia>
.proc ResetHardDisk
    movea.l #KeyboardVia,a3
    andi.b #$7F,[a3]
    bsr.w DelayShort
    ori.b #$80,[a3]
    bsr.w DelayShort
    rts
.endproc

;; Boots from an I/O slot card (LBRM84, section 3.0): a bus error reading it is error 90, an ID that isn't bootable or
;; no card error 91; otherwise shows <WaitImage>, checks its ROM, running its status routine if its ID has one (bit 14),
;; and runs its boot code, the ROM's word 3 at <BootLoad> + 2, with D0 the boot device. An error shows <SlotCardImage>
;; with the slot's number and the error.
;; In: d0 = the boot device, 3 to 10; a1 = the slot's card
.proc BootFromSlot
    move.b d0,d4
    movea.l [BusErrorVector].w,a5
    movea.l a7,a6
    lea [BusError,pc],a3
    move.l a3,[BusErrorVector].w
    movep.w [$0000,a1],d1
    tst.w d1
    bpl NotBootable
    cmpi.w #$FFFF,d1
    beq NotBootable
    bsr.w ShowWait
    movea.l a1,a2
    bsr CheckSlotRom
    bcs RomError
    move.b [BootDevice].w,d0
    movea.l #BootLoad + 2,a2
    bra.w RunBootCode

    ; A bus error reaching the card: error 90, the vector and the stack restored.
    BusError:
    moveq #$5A,d0
    move.l a5,[BusErrorVector].w
    movea.l a6,a7
    bra Error
    NotBootable:
    moveq #$5B,d0
    bra Error
    RomError:
    move.b [BootDevice].w,d4

    ; Entered here: D0 = the error; D4 = the boot device.
    Error:
    move.b d0,[DeviceError].w
    lea [SlotCardImage,pc],a2
    cmpi.b #$04,d4
    bgt NotSlot1
    moveq #$01,d1
    bra Show
    NotSlot1:
    cmpi.b #$07,d4
    bgt Slot3
    moveq #$02,d1
    bra Show
    Slot3:
    moveq #$03,d1
    Show:
    bsr.w ShowNumberedIcon
    bra.w ShowBootError
.endproc

;; Checks a slot card's ROM (LBRM84, section 2.12): copies its words, as many as its word 1 gives plus 2 (a sum past
;; $FFF, as a word, is error 92), to $1FFFC on, so that word 2 is at <BootLoad>, where the ROM runs a status routine,
;; summing them add-then-rotate, then adds the next word, which must give 0 (error 92); then, with D4 nonzero and ID bit
;; 14 set, runs its status routine at <BootLoad>, which returns 0 or an error that goes in <DeviceErrorData> (error 93).
;; An error goes in <DeviceError>.
;; In: d1 = the card's ID; d4 = nonzero to run its status routine; a2 = the slot's card
;; Out: carry = set if it failed; d0 = the error
;; Keeps: d1-d3, a0, a1
.proc CheckSlotRom
    movem.l d1-d3/a0-a1,-[a7]
    movea.l #BootLoad - 4,a0
    movea.l a2,a1
    clr.l d0
    movep.w [$0004,a2],d0
    addq.w #2,d0
    cmpi.w #$0FFF,d0
    bhi Bad
    clr.l d2
    clr.l d3
    Word:
    movep.w [$0000,a2],d2
    move.w d2,[a0]
    move.w [a0]+,d2
    add.w d2,d3
    rol.w #1,d3
    addq.l #4,a2
    subq.w #1,d0
    bne Word
    movep.w [$0000,a2],d2
    add.w d2,d3
    tst.w d3
    bne Bad
    tst.w d4
    beq Done
    btst #$0E,d1
    beq Done
    movem.l d4-d7/a2-a6,-[a7]
    jsr [BootLoad]
    movem.l [a7]+,d4-d7/a2-a6
    tst.w d0
    beq Done
    move.b d0,[DeviceErrorData].w
    moveq #$5D,d0
    bra Failed
    Bad:
    moveq #$5C,d0
    Failed:
    move.b d0,[DeviceError].w
    ori #$01,ccr
    Done:
    movem.l [a7]+,d1-d3/a0-a1
    rts
.endproc


;; Power cycling (LBRM84, appendix D), boot device 15, a pass at a time: each pass runs the power-up tests, then comes
;; here. The first pass clears power cycling's parameter memory, sets the interval to 60 minutes and sets the clock to
;; day 1, 00:00:00. Each pass then toggles the interval between 60 and 3 minutes if the mouse button was down
;; (<RomFlags> bit 2), every 2 minutes tests the floppy drive, shows the interval, counts the pass and shows the run
;; time, and waits about 5 seconds. Before the interval is up, it restarts for the next pass, keeping power cycling as
;; the boot device and waiting first for a hard disk attached to warm up; then it powers the Lisa off, the COPS's alarm
;; set to power it on again after the interval. The clock failing is error 61 (setting it) or 62 (the alarm), shown with
;; <IoBoardImage>; the floppy controller timing out notes a floppy error in the power-up status and reports the results.
.proc PowerCycle
    cmpi.b #$01,[ParameterFirstPass]
    beq Pass

    ; The first pass: clears parameter memory from <ParameterFirstPass> up to its last byte ($FCC1FF), not including it,
    ; then sets the clock, in set mode with it stopped ($2C), to 16 nibbles: the alarm 0, the year 0 and day 001,
    ; 00:00:00.0; then ends set mode with the timer off ($25). The service mode's power cycle option enters here
    ; (LBRM84, section 4.2.6).
    FirstPass:
    movea.l #ParameterFirstPass,a0
    movea.l #$00FCC1FF,a1
    Clear:
    clr.b [a0]
    addq.l #2,a0
    cmpa.l a0,a1
    bne Clear
    moveq #$01,d0
    move.b d0,[ParameterFirstPass]
    move.b #$3C,[ParameterCycleInterval]
    clr.l [ClockSetting].w
    clr.w [ClockSetting + 4].w
    moveq #$2C,d0
    bsr.w SendCopsCommand
    bcs ClockSet
    clr.l d1
    moveq #$08,d2
    bsr.w SendClockNibbles
    bcs ClockSet
    move.l #$10000000,d1
    moveq #$08,d2
    bsr.w SendClockNibbles
    bcs ClockSet
    moveq #$25,d0
    bsr.w SendCopsCommand
    ClockSet:
    bcs.w ClockError

    ; Each pass: draws the alert box, and the interval toggled by the mouse button.
    Pass:
    bsr.w StartAlert
    btst #$02,[RomFlags].w
    beq Count
    move.b [ParameterCycleInterval],d0
    cmpi.b #$3C,d0
    bne Hour
    moveq #$03,d0
    bra Toggle
    Hour:
    moveq #$3C,d0
    Toggle:
    move.b d0,[ParameterCycleInterval]

    ; After power comes on, the minute counters start from the clock's minutes.
    Count:
    cmpi.b #$01,[ParameterHourSaveNeeded]
    beq FloppyTest
    move.l [ClockSetting + 2].w,d0
    rol.l #4,d0
    swap d0
    move.b d0,[ParameterLastMinute]
    clr.b [ParameterFloppyMinutes]
    clr.b [ParameterCycleMinutes]
    move.b #$01,[ParameterHourSaveNeeded]

    ; Every 2 minutes, the floppy test: every track of a Lisa 1's upper drive, then of the lower drive (45 tracks a
    ; Twiggy, 80 the Sony drive), side 0, sector 0.
    FloppyTest:
    cmpi.b #$02,[ParameterFloppyMinutes]
    bne.w Report
    clr.b [ParameterFloppyMinutes]
    lea [DriveTestText,pc],a3
    bsr.w ShowTextLine
    moveq #$0C,d6
    lea [FloppyBusError,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #FloppyShared,a0
    movea.l #KeyboardVia,a3
    tst.b [SystemType].w
    beq Lisa1
    moveq #$50,d4
    bra Lower
    Lisa1:
    clr.l d1
    moveq #$2D,d4
    bsr.w ClearFloppyInterrupts
    bcs Failed
    bsr.w TestFloppyTracks
    bcs Failed
    moveq #$2D,d4
    Lower:
    clr.l d1
    move.b #$08,d1
    ror.l #4,d1
    bsr.w TestFloppyTracks
    bcc Done
    Failed:
    lea [FloppyTestFailedText,pc],a3
    bsr.w ShowTextLine
    moveq #$0C,d6
    cmpi.b #$27,d0
    beq.w FloppyTimeout
    addq.b #1,[ParameterFloppyErrorsLow]
    bcc Done
    addq.b #1,[ParameterFloppyErrors]
    Done:
    bsr.w ShowFloppyErrorCount
    move.b #$88,[$0002,a0]
    move.b #$87,[a0]
    bsr.w WaitFloppyCommand

    ; The interval, the pass counted, the run time, and the minutes counted.
    Report:
    lea [PowerCyclingText,pc],a3
    bsr.w ShowText
    move.b [ParameterCycleInterval],d0
    bsr.w DisplayErrorCode
    moveq #$0C,d6
    addq.b #1,[ParameterLoopCountLow]
    bcc RunTime
    addq.b #1,[ParameterLoopCount]
    RunTime:
    bsr.w ShowRunTime
    move.l [ClockSetting + 2].w,d0
    rol.l #4,d0
    swap d0
    cmp.b [ParameterLastMinute],d0
    beq Wait
    addq.b #1,[ParameterFloppyMinutes]
    addq.b #1,[ParameterCycleMinutes]
    move.b d0,[ParameterLastMinute]
    Wait:
    bsr.w DelayLong
    move.b [ParameterCycleMinutes],d0
    move.b [ParameterCycleInterval],d1
    cmp.b d1,d0
    bge PowerOff
    move.b #$0F,d0
    bsr.w SetParameterBootDevice
    bsr.w SetUpParallelPort
    bne Next
    bsr.w WaitHardDiskWarmUp
    Next:
    bra.w Restart

    ; The interval is up: saves the clock, sets the floppy controller looping in its ROM (command $89), sets the
    ; alarm, in set mode ($2D), to the interval in seconds, keeps power cycling as the boot device, and powers off
    ; with the alarm to power on ($23), looping until the power goes.
    PowerOff:
    clr.b [ParameterHourSaveNeeded]
    move.l [ClockSetting + 2].w,d0
    movea.l #ParameterLastClock,a1
    movep.l d0,[$0000,a1]
    movea.l #FloppyShared,a0
    move.b #$89,[a0]
    bsr.w WaitFloppyCommand
    bcs FloppyTimeout
    moveq #$2D,d0
    bsr.w SendCopsCommand
    bcs AlarmError
    clr.l d1
    move.b [ParameterCycleInterval],d1
    moveq #$3C,d0
    mulu d0,d1
    moveq #$0C,d0
    rol.l d0,d1
    movea.l #ParameterLastAlarm,a1
    movep.l d1,[$0000,a1]
    moveq #$05,d2
    bsr SendClockNibbles
    bcs AlarmError
    move.b #$0F,d0
    bsr.w SetParameterBootDevice
    moveq #$23,d0
    bsr.w SendCopsCommand
    bcs AlarmError
    Off:
    nop
    bra Off
    ClockError:
    moveq #$3D,d0
    bra ShowError
    AlarmError:
    moveq #$3E,d0
    ShowError:
    lea [IoBoardImage,pc],a2
    bsr.w ShowCrossedIcon
    bsr.w ShowErrorCode
    bra.w CustomerMode
    FloppyTimeout:
    bset #StatusBit::FLOPPY_ERROR,d7
    bra.w ReportResults
.endproc

;; Sends nibbles to the clock, in set mode, each as a COPS command $1n, from D1's high nibble down.
;; In: d1 = the nibbles; d2 = how many
;; Out: carry = set if the COPS didn't take one; d1 = rotated past them
.proc SendClockNibbles
    rol.l #4,d1
    move.b d1,d0
    andi.b #$0F,d0
    ori.b #$10,d0
    bsr.w SendCopsCommand
    bcs Done
    subq.w #1,d2
    bne SendClockNibbles
    Done:
    rts
.endproc

;; Reads tracks of a floppy disk, a sector each, one track after another: enables both drives' interrupts (command
;; $86, $88), then for each has the controller read (RWTS command $81, read $00), waits $C00000 polls for its
;; interrupt, takes its error status and clears its interrupts.
;; In: d1 = the drive, side, sector and first track, a byte each from the high one; d4 = the tracks;
;;     a0 = <FloppyShared>; a3 = <KeyboardVia>
;; Out: carry = set if it failed; d0 = the controller's error, 39 if it timed out, or as it was if the controller
;;      didn't take the interrupt command; d1 = the track that failed, or past the last track
.proc TestFloppyTracks
    move.b #$88,[$0002,a0]
    move.b #$86,[a0]
    bsr.w WaitFloppyCommand
    bcs Failed
    bclr #$04,[$0004,a3]
    move.l #$00C00000,d2
    Track:
    movep.l d1,[$0004,a0]
    clr.b [$0002,a0]
    move.b #$81,[a0]
    bsr.w WaitFloppyInterrupt
    bcs Timeout
    move.b [$0010,a0],d0
    bsr.w ClearFloppyInterrupts
    bcs Timeout
    tst.b d0
    bne Failed
    addq.w #1,d1
    subq.w #1,d4
    bne Track
    rts
    Timeout:
    moveq #$27,d0
    Failed:
    ori #$01,ccr
    rts
.endproc

;; Shows <TimeText> and the run time from the clock: the day's last digit, then hours, minutes and seconds; saving the
;; clock in <ParameterLastClock>.
;; In: d5 = the scan line above the characters' cells
;; Out: d5 = 10 lines lower; d6 = 12
.proc ShowRunTime
    lea [TimeText,pc],a3
    bsr.w ShowText
    addq.w #1,d6
    bsr.w ReadClock
    move.l [ClockSetting + 2].w,d0
    movea.l #ParameterLastClock,a1
    movep.l d0,[$0000,a1]
    rol.l #4,d0
    moveq #$01,d1
    bsr.w ShowHex
    addq.w #1,d6
    rol.l #8,d0
    moveq #$02,d1
    bsr.w ShowHex
    addq.w #1,d6
    rol.l #8,d0
    moveq #$02,d1
    bsr.w ShowHex
    addq.w #1,d6
    rol.l #8,d0
    moveq #$02,d1
    bsr.w ShowHexLine
    moveq #$0C,d6
    rts
.endproc

;; Shows <FloppyErrorCountText> and power cycling's count of floppy errors, in hexadecimal.
;; In: d5 = the scan line above the characters' cells
;; Out: d5 = 10 lines lower; d6 = 12
;; Keeps: d0, d1, a3
.proc ShowFloppyErrorCount
    movem.l d0-d1/a3,-[a7]
    lea [FloppyErrorCountText,pc],a3
    bsr.w ShowText
    movea.l #ParameterFloppyErrors,a3
    movep.w [$0000,a3],d0
    moveq #$04,d1
    bsr.w ShowHexLine
    moveq #$0C,d6
    movem.l [a7]+,d0-d1/a3
    rts
.endproc
