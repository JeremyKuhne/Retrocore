; retrocore: style=strict
;; LISA BOOT ROM: BOOTING
;;
;; Booting (LBRM84, section 3.0), from $FE16DE, so far to $FE18F7: choosing the boot device, from a key sequence,
;; parameter memory, the I/O slots or the drives attached, and going to the code that boots from it; and parameter
;; memory's checksum. From the boot menu on, booting is still in BootRom.Code.asm.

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
    bne.w L_FE18F8
    bsr.w CheckParameterMemory
    bcc FromParameters

    ; With no good parameter memory, the ProFile on a Lisa 1, or on a Lisa 2 if it is attached and answers, otherwise
    ; the Sony drive.
    tst.b [SystemType].w
    beq ProFile
    moveq #$01,d2
    bsr.w L_FE1A36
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
    bra.w L_FE18F8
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
