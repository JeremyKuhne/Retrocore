; retrocore: style=strict
;; LISA BOOT ROM: BOOTING
;;
;; Booting (LBRM84, section 3.0), from $FE16DE, so far to $FE1BCB: choosing the boot device, from a key sequence,
;; parameter memory, the I/O slots or the drives attached, and going to the code that boots from it; parameter
;; memory's checksum; and the boot menu. From reading a floppy disk's boot block on, booting is still in
;; BootRom.Code.asm.

;; Boots (LBRM84, section 3.0): clears the power-up status, then chooses the boot device and boots from it.
.proc StartBoot
    ;; The boot device for power cycling.
    POWER_CYCLING = 15

    ;; The boot device for the monitor.
    MONITOR = 16

    clr.l [PowerUpStatus].w

    ; Boots keeping the power-up status, after a warning that the keyboard or the mouse is disconnected.
    KeepStatus:
    bsr.w L_FE2FCC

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
    bra.w L_FE1ECE
    UpperTwiggy:
    clr.b d0
    bra Floppy
    NotDevice0:
    cmpi.b #$01,d0
    bne NotDevice1
    move.b #$80,d0
    Floppy:
    bra.w L_FE1BCC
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
    bra.w L_FE215E
    NotSlot3:
    cmpi.b #POWER_CYCLING,d0
    beq.w L_FE223A
    cmpi.b #MONITOR,d0
    bne NotMonitor

    ; The monitor; with power cycling on, turns it off and shows its passes, the time and its floppy errors.
    bclr #$00,[RomFlags].w
    bset #$01,[RomFlags].w
    bsr.w L_FE3114
    bsr.w L_FE3164
    lea [ParameterMemoryBusError,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w CheckParameterMemory
    bcs EnterMonitor
    move.b [ParameterBootDevice],d0
    lsr.b #4,d0
    cmpi.b #POWER_CYCLING,d0
    bne EnterMonitor
    clr.b [ParameterBootDevice]
    bclr #$06,[ParameterOptions]
    lea [LoopCountText,pc],a3
    bsr.w L_FE3700
    movea.l #ParameterLoopCount,a0
    movep.w [$0000,a0],d0
    moveq #$04,d1
    bsr.w ShowHexLine
    moveq #$0C,d6
    bsr.w L_FE24CA
    bsr.w L_FE2510
    EnterMonitor:
    bsr.w SetBusErrorHandler
    bra.w L_FE259C

    ; A bus error reading parameter memory: enters the monitor with a message.
    ParameterMemoryBusError:
    lea [ParameterMemoryErrorText,pc],a3
    lea [IoBoardImage,pc],a2
    clr.l d0
    bra.w Monitor
    NotMonitor:
    bsr.w L_FE270C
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
    bsr.w L_FE27D0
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
    bsr.w L_FE300E
    bset #$05,[RomFlags].w
    bsr.w L_FE2C46
    bcs.w L_FE26E6
    bsr.w ChooseBootDevice
    bsr.w L_FE2FEA
    bsr.w L_FE30DA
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
    bsr.w L_FE1FF0
    bne Done
    bsr.w L_FE2132
    tst.b d0
    beq Handshake
    tst.b d2
    beq Result
    clr.l d0
    bsr.w L_FE1EA6
    bsr.w L_FE212A
    movem.l d0/a0,-[a7]
    bsr.w L_FE30DA
    movem.l [a7]+,d0/a0
    tst.b d0
    bne Restore
    Handshake:
    andi.b #$EF,[a0]
    bsr.w L_FE20FC
    bne Answer
    cmpi.b #$01,[$0078,a0]
    beq Answer
    moveq #$52,d0
    Answer:
    moveq #$00,d3
    bsr.w L_FE210E
    bsr.w L_FE2122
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
    bsr.w L_FE271A
    move.w d0,d4
    bsr.w L_FE3406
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
    bsr.w L_FE35E2
    lea [FloppyImage,pc],a0
    cmpa.l a0,a2
    bne Key
    movea.l a1,a5
    bsr.w L_FE3464
    bra Key
    Uncompressed:
    bsr.w L_FE3424
    Key:
    adda.w #$0445,a1
    bsr.w L_FE3406
    clr.w d0
    bsr.w L_FE373A
    move.w d4,d0
    bsr.w L_FE373A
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
    bsr.w L_FE3464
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
    bsr.w L_FE21CC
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
