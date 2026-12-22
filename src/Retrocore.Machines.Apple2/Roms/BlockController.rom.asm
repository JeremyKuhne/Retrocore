; retrocore: style=strict
; Copyright (c) 2025 Jeremy W Kuhne
; SPDX-License-Identifier: MIT
; See LICENSE file in the project root for full license information
;
; THE RETROCORE BLOCK CONTROLLER'S FIRMWARE
;
; WHAT THIS FILE IS
;
; This is a small program that lets the emulated Apple IIe start an operating
; system from a disk image and subsequently access that disk. It belongs to the
; Retrocore Block Controller, an invented, emulated storage card in slot 7 (the
; slot 7 block device or block storage, before), not a reproduction of a
; historical card.
; This is our firmware, not an Apple ROM dump or the ProDOS operating system, so
; its names are its own.
;
; ProDOS is an Apple II operating system. Among other things, it understands
; files and directories and decides where their contents live on a disk. This
; firmware does not understand filenames: it only transfers numbered blocks.
; A block is a fixed-size chunk of 512 bytes. ProDOS turns file operations into
; requests to read or write those blocks.
;
; The disk in the controller is a disk image (.po, .hdv or a .2mg of them): a
; host-computer file whose contents are arranged in ProDOS block order. The emulator supplies its blocks through the
; IBlockDevice interface. Neither this assembly program nor the emulated CPU
; opens host files directly. The emulator's C# code reads the image.
;
; WHY "SLOT 7" AND "ROM"?
;
; A real Apple IIe has numbered expansion slots for peripheral cards. A storage
; card can provide a small ROM, containing instructions the Apple II can execute
; to identify the card, start reading its disk, and service later disk requests.
; We expose the same kind of interface in virtual slot 7, without requiring a
; physical card.
;
; ROM means read-only memory. The supplied Apple motherboard ROM starts the
; machine and searches for a bootable card. It recognizes our virtual card by
; particular bytes in its slot ROM, then executes the beginning of this program.
; Our 256-byte ROM appears at CPU memory addresses $C700-$C7FF; its disk-command
; routine, BlockControllerDriver, starts at $C740. Numbers prefixed with $ are hexadecimal.
;
; HOW BOOTING WORKS
;
; 1. The Apple motherboard firmware finds this card's identification bytes.
; 2. Boot, below, asks the emulated device to read disk blocks 0 and 1.
; 3. Those blocks are copied into ordinary Apple II RAM at $0800-$0BFF.
; 4. We jump to $0801 and execute the disk's own bootstrap program.
; 5. That bootstrap loads and starts ProDOS. Once running, ProDOS can call this
;    card's command routine to get disk capacity or read/write more blocks.
;
; There are therefore three separate programs involved: the supplied Apple
; motherboard firmware, our card firmware in this file, and the bootstrap/
; operating-system programs stored on the mounted disk image.
;
; HOW A DISK REQUEST CROSSES INTO C#
;
; The caller places the command, disk unit, RAM-buffer address, and block number
; in agreed memory locations, called a mailbox, then calls BlockControllerDriver. The routine
; reads the special address $C0F0. Unlike a normal RAM read, that access invokes
; RetrocoreBlockController in C#, which performs the transfer through IBlockDevice
; and returns an error code. A read copies a block into the caller's RAM buffer;
; a write copies the buffer's bytes to the corresponding disk block.
;
; This is memory-mapped I/O: an address stands for a device operation rather than
; an ordinary stored byte. It is an intentional emulation shortcut for block
; storage. It does not model Disk II floppy hardware, magnetic tracks, nibble
; encoding, or the time needed for a physical drive to move and read a disk.
;
; The calling agreement is also called an ABI (application binary interface).
; A, X, and Y below are small CPU registers. The carry flag is a single status
; bit used here to distinguish success from failure. Mailbox addresses and
; register results must follow that agreement so ProDOS can use the device.
; A 16-bit address/block number occupies two bytes, with the low byte first;
; this ordering is called little endian.
;
; BUILDING AND MODIFYING THIS FIRMWARE
;
; The source generator assembles this file with Retrocore's own assembler when the
; machine library is built (docs/NativeAssembly.md describes the dialect; the .rom
; line names the generated C# type, its origin and its size). BlockControllerRom.Bytes
; contains the complete image, including zero padding and the identification
; trailer, and .export makes BlockControllerDriver, DeviceInfo and CAPABILITY_WRITE constants of
; that type. C# copies that image into the card's ROM storage as the machine is
; made, and again whenever a disk goes in or comes out, its lock changes or the
; machine resets, adding the write-capability bit only while the disk in it is
; unlocked. The CPU then executes these bytes normally; no assembler runs inside the emulator.
; The same firmware works with both original and enhanced IIe CPU configurations.
;
; ProDOS mailbox ABI:
;   $42 command: 0=status, 1=read, 2=write.
;   $43 unit: drive bit 7 and slot bits 6..4 ($70 is slot seven, drive one). The
;   device is one volume, drive one; drive two answers $28, no device connected.
;   With no disk in the slot, drive one answers $2F, device off-line (ProDOS
;   Technical Note #21), and its block count is 0. A disk can go in or come out
;   while the machine runs: each command finds the slot as it is then.
;   $44/$45 buffer address, $46/$47 block number, both little endian.
;   Reading $C0F0 performs the mailbox command and returns its error code.
;   $C0F1/$C0F2 report the device's 16-bit block count, at most 65535, ProDOS's limit.
;
; BlockControllerDriver return ABI:
;   A=0 and carry clear on success; A=error and carry set on failure.
;   Status returns block count in X/Y. Read/write preserve X/Y.
;   A, status flags and the mailbox/buffer contents are not preserved.
;   The host validates image mounts. The boot reads the first two blocks and runs
;   the disk's bootstrap when the first read succeeds; with no disk in the slot it
;   goes on with the Monitor's startup scan from slot 6. The command entry itself
;   always reports errors.

.rom Retrocore.Machines.Apple2.BlockControllerRom, $C700, $100
.cpu Mos6502
.export BlockControllerDriver, DeviceInfo, CAPABILITY_WRITE

.include "ProDosBlockDevice.asm"

;; The ProDOS unit number of slot 7, drive 1.
UNIT_SLOT_7_DRIVE_1 = $70

;; The page of this slot's ROM, $C7.
SLOT_7_PAGE = $C7

; The Monitor's locations and entries the boot uses.

;; Inherit: <Monitor:SlotPointer>
;; Also: LOC0 (A2RM78, A2RM79, IIEROM82, IIETRM85)
SlotPointer = $00

;; Inherit: <Monitor:LOC1>
LOC1 = $01

;; The Autostart and IIe Monitors' power-up, whose scan for a disk controller the boot goes back to when the slot is
;; empty.
.scope Startup

;; The power-up routine that holds the scan.
.scope PowerUp

;; Tries the next slot down; past slot 1, starts BASIC. It points <SlotPointer>/<LOC1> at the slot it tries.
;;
;; The Apple II's original Monitor has no scan: it has a JSR at $FABA, not this LDY #.
;; Inherit: <Monitor:Startup::PowerUp::NextSlot>
;; Also: SLOOP (A2RM79, IIEROM82, IIETRM85)
NextSlot = $FABA

.endscope

.endscope

;; The opcode of LDY #, the first instruction of <Startup::PowerUp::NextSlot> in the Monitors that scan the slots.
OPCODE_LDY_IMMEDIATE = $A0

; Memory the boot uses.

;; Three bytes below the boot buffer where the boot writes a JMP to <BlockControllerDriver>: a jump in RAM to the ROM's
;; driver for the disk's bootstrap.
BootTrampoline = $07FD

;; The opcode of JMP absolute, for <BootTrampoline>.
OPCODE_JMP = $4C

;; The page block 0 is read to: $0800-$09FF.
BOOT_PAGE = $08

;; The page block 1 is read to: $0A00-$0BFF.
BOOT_SECOND_PAGE = $0A

;; Where the boot block's code starts, after its first byte.
BootEntry = $0801

; The emulator's ports.

;; Read: performs the mailbox's command and returns its ProDOS error code, 0 for success.
CommandPort = $C0F0

;; Read: the device's size in blocks, low byte; <BlockCountHigh> is the high byte.
BlockCount = $C0F1

;; Read: the high byte of <BlockCount>.
BlockCountHigh = $C0F2

;; Inherit: <ProDos::CAPABILITY_WRITE>
;;
;; Exported for the C# card, which sets it in <DeviceInfo> for a writable device.
CAPABILITY_WRITE = ProDos::CAPABILITY_WRITE

; The four signature bytes the Monitor and ProDOS look for in a disk controller's page, which Boot's first
; instructions carry as their operands.

;; At $C701: a disk controller.
SIGNATURE_01 = $20

;; At $C703: a disk controller.
SIGNATURE_03 = $00

;; At $C705: a disk controller.
SIGNATURE_05 = $03

;; At $C707: $3C, not $00: a disk controller that is not a SmartPort, which the Autostart and original IIe Monitors
;; check.
SIGNATURE_07 = $3C

;; Boots the disk in the controller: reads blocks 0 and 1 to $0800-$0BFF through <BlockControllerDriver>, then runs the
;; disk's bootstrap at $0801.
;;
;; Only the first read's carry is checked: it fails only when the slot is empty, as the host checks an image as it goes
;; in, and the boot then goes on with the Monitor's scan (<BootFailed>). The second read's is not, so a one-block image
;; still runs its block 0, as before.
;; Out:   X = the unit number, as ProDOS's bootstrap expects
.proc Boot
    ; The signature: these loads are executed, but only their operands matter.
    lda #SIGNATURE_01
    lda #SIGNATURE_03
    lda #SIGNATURE_05
    lda #SIGNATURE_07

    ; JMP BlockControllerDriver at $07FD-$07FF, outside the boot buffer, for the disk's bootstrap.
    lda #OPCODE_JMP
    sta BootTrampoline
    lda #<BlockControllerDriver
    sta BootTrampoline + 1
    lda #>BlockControllerDriver
    sta BootTrampoline + 2

    ; Block 0 to $0800-$09FF. The unit number stays in the mailbox for the disk's bootstrap.
    lda #ProDos::COMMAND_READ
    sta ProDos::Command
    lda #UNIT_SLOT_7_DRIVE_1
    sta ProDos::UnitNumber
    lda #0
    sta ProDos::Buffer
    sta ProDos::Block
    sta ProDos::BlockHigh
    lda #BOOT_PAGE
    sta ProDos::BufferHigh
    jsr BlockControllerDriver
    bcs BootFailed                  ; no disk in the slot

    ; Block 1 to $0A00-$0BFF; the command is still a read.
    lda #BOOT_SECOND_PAGE
    sta ProDos::BufferHigh
    inc ProDos::Block
    jsr BlockControllerDriver

    ; The disk's bootstrap, with its unit number in X.
    ldx ProDos::UnitNumber
    jmp BootEntry
.endproc

; Leave enough space for the existing $C740 driver entry. A backwards .org or a boot that grows into this entry is
; a compile-time error, not truncated data.
.org $C740

;; The ProDOS block-device entry: performs the command in the zero-page mailbox.
;;
;; At $C740; the low byte of its address is at $C7FF, where ProDOS finds it. Read and write keep X and Y. Status
;; reads <CommandPort> twice: once for the status and again through the read and write path, which earlier versions of
;; this driver also did; the second read is harmless.
;; In:    ProDos::Command = <ProDos::COMMAND_STATUS>, <ProDos::COMMAND_READ> or <ProDos::COMMAND_WRITE>;
;;          ProDos::UnitNumber = drive and slot, ProDos::Buffer/ProDos::BufferHigh = the buffer,
;;          ProDos::Block/ProDos::BlockHigh = the block number
;; Out:   A = 0 or a ProDOS error code, carry = clear on success, set on error; X/Y = the block count, for status
;; See:   <DeviceInfo>
.proc BlockControllerDriver
    ; Status: the size from the emulator's ports.
    lda ProDos::Command
    bne Perform
    lda CommandPort
    ldx BlockCount
    ldy BlockCountHigh
    ; Falls into Perform.

    ; Performs the command, and returns its error code with the carry set, or 0 with the carry clear.
    Perform:
    lda CommandPort
    cmp #0                          ; zero for success
    beq Succeed
    sec
    rts
    Succeed:
    clc
    rts
.endproc

;; Where <Boot> goes when the slot has no disk: as when the scan finds no disk controller in a slot, it goes on with
;; the Monitor's startup scan from slot 6, or stops here with the II's original Monitor, which has no scan to go back
;; to. It points <SlotPointer>/<LOC1> at this slot first, as the scan does, however the boot was started.
.proc BootFailed
    lda #SLOT_7_PAGE
    sta LOC1
    lda #0
    sta SlotPointer
    lda Startup::PowerUp::NextSlot
    cmp #OPCODE_LDY_IMMEDIATE
    Stop:
    bne Stop                        ; the original Monitor
    jmp Startup::PowerUp::NextSlot
.endproc

; Unused bytes between the driver and the identification trailer are zero padded.
.org $C7FE

;; The ProDOS device-capability byte at $CnFE, followed by the low byte of <BlockControllerDriver> at $CnFF.
;;
;; One volume that reads and returns its status ($03), without interrupts; the C# card adds <CAPABILITY_WRITE> only
;; while the disk in it is unlocked. Its disk goes in and comes out while the machine runs, but the removable bit stays
;; clear, as on the ProFile card: ProDOS 8 reads the byte only to install the driver, from its read and status bits.
DeviceInfo:
    .byte ProDos::ONE_VOLUME | ProDos::CAPABILITY_READ | ProDos::CAPABILITY_STATUS
    .byte <BlockControllerDriver
.assert * == $C800                  ; the image ends exactly after 256 bytes
