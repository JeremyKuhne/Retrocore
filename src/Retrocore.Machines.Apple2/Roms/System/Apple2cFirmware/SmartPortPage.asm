; retrocore: style=strict
;; Port 5's ROM page in the later IIc ROMs, $C500-$C5FF: the entries of ProDOS and SmartPort for the disk drives on the
;; disk port, and the start from the first of them; and in the space left, the table the 5.25-inch drive reads with,
;; the computer's name, and small routines of the Monitor, the mini-assembler and the mouse.
;;
;; SmartPort's work is in the second ROM bank. The ROMs up to $04 have the UniDisk 3.5, which has a processor of its
;; own, and other drives of its kind; the IIc Plus has its built-in 3.5-inch drive and the Apple 3.5 Drive too.

;; ProDOS's and SmartPort's way of a call: a program calls ProDOS's entry with the command in <SmartPort::Command> and
;; the bytes after it, and SmartPort's, 3 bytes on, with the command and the address of its parameters after the jsr.
.scope SmartPort

;; ProDOS's command: 0 for status, 1 to read a block, 2 to write one, 3 to format.
Command = Address4

;; ProDOS's unit: the port in bits 4-6, and bit 7 set for the second drive.
Unit = Address4High

;; The address of ProDOS's buffer.
Buffer = Address5

;; ProDOS's block.
Block = SavedX

;; ProDOS's command to read a block.
READ_BLOCK = 1

;; The port's page: port 5.
PORT_PAGE = $C5

;; The page of port 6, for whose 5.25-inch drive the IIc Plus calls the entry too.
DISK_PAGE = $C6

;; The pointer with which a power-up looks for a port to start from.
;; See: <SlotPointer>
StartPointer = SlotPointer

;; Port 5's entry, which `PR#5` and a power-up run.
;;
;; At $C500. Bytes $C501, $C503, $C505 and $C507 are $20, $00, $03 and $00, by which programs know a SmartPort.
.proc FirstEntry
    .assert * = $C500, "SmartPort::FirstEntry must stay at $C500."

    ; The compare with 0 always sets the carry.
    .if ROM_VERSION = 5
    lda #$20
    ldx #$00
    ldx #$03
    cpx #$00
    .else
    ldx #$20
    ldx #$00
    ldx #$03
    cmp #$00
    .endif
    bcs StartFromDisk
.endproc

;; ProDOS's entry, with its call in <SmartPort::Command>, <SmartPort::Unit>, <SmartPort::Buffer> and
;; <SmartPort::Block>.
;;
;; At $C50A, the offset in <SmartPort::DriverOffset>.
;; Out: carry = set for an error, A = the error or 0
.proc ProDosEntry
    .assert * = $C50A, "SmartPort::ProDosEntry must stay at $C50A."
    sec

    ; Always branches, past the clc.
    bcs Call::Page5
.endproc

;; SmartPort's entry: after the jsr come the command and the address of its parameters.
;;
;; At $C50D.
;; Out: carry = set for an error, A = the error or 0
.proc Call
    .assert * = $C50D, "SmartPort::Call must stay at $C50D."
    clc
    .if ROM_VERSION = 5

    ;; Goes on for port 5.
    ;; In: carry = set for ProDOS's call
    Page5:
    lda #PORT_PAGE

    ;; Calls for port 5 or, from <SmartPort::DiskCall>, for port 6, with the ROM read in place of the language card's
    ;; RAM, and then brings that back.
    ;; In: A = the port's page, carry = set for ProDOS's call
    ForPage:
    sta ExpansionRomSlot
    lda #<LanguageCardRomWriteBank2
    bit LanguageCardRamState
    bpl SwitchRom
    lda #<LanguageCardBank1ReadWrite
    bit LanguageCardBank2State
    bpl SwitchRom
    lda #<LanguageCardBank2ReadWrite

    ;; The switch goes into X, which the second bank keeps, and the kind of call into bit 7 of A.
    SwitchRom:
    tax
    bit LanguageCardRomWriteBank1
    lda #0
    ror a
    cld
    jsr CallOtherBank::Second
    bit Keyboard,x
    bit Keyboard,x

    ; The error, and the results in X and Y. The carry is set for an error of 1 or more; ora sets zero for A.
    lda ReturnedError
    ldx ReturnedX
    cmp #1
    ora #0
    rts
    .else

    ;; Goes on with the kind of call in bit 7 of <SmartPort::CallKind>.
    ;; In: carry = set for ProDOS's call
    Page5:
    ldx #5
    ror CallKind - 5,x
    clc
    ldx #PORT_PAGE
    stx ExpansionRomSlot
    ldx #5

    ; Ends any expansion ROM's use of $C800, on an Apple II with slots.
    lda $CFFF
    jmp CallInSecondBank
    .endif
.endproc
.if ROM_VERSION = 5

;; The second bank's result: the error.
ReturnedError = $0478

;; The second bank's result: what goes into X, with SmartPort's calls the low byte of a count.
ReturnedX = $04F8

;; Starts from the first drive that has a disk to start from, and goes on to the 5.25-inch drive at power-up when there
;; is none.
;;
;; The second bank's code tries the drives (`SmartPort::Start`), and only returns when none starts.
;; In: carry = set
.proc StartFromDisk
    jsr CallOtherBank

    ; At power-up the pointer has port 5's page.
    lda #PORT_PAGE
    eor StartPointer + 1
    ora StartPointer
    bne GiveUp
    jmp DiskBoot::Boot
.endproc

;; Has the second bank show that there is no disk to start from: "returns" to its $FC00 (`ShowNoDisk`), which puts
;; the text at <SmartPort::NoDiskText> and the cursor on the last line, resets the hooks and returns to
;; <SmartPort::ShowText>.
.proc GiveUp
    lda #>(ShowNoDisk - 1)
    pha
    lda #<(ShowNoDisk - 1)
    pha
    jmp ReturnToOtherBank
.endproc

;; Where the second bank's code starts that <SmartPort::GiveUp> goes to.
ShowNoDisk = $FC00

;; Shows the text that the second bank has put in memory, and starts `BASIC`.
;;
;; The second bank returns here, with an X of 0 pushed.
.proc ShowText
    plx

    ;; The next character. The text ends with 0.
    Next:
    lda NoDiskText,x
    beq Done
    jsr ScreenOut
    inx
    bne Next

    ;; Goes on in `BASIC`.
    Done:
    jmp BasicColdStart

    ; Unused.
    nop
    nop
.endproc

;; The text that there is no disk, in the second bank's code at $0300.
NoDiskText = $033F

;; Calls the second bank for the 5.25-inch drive, as <SmartPort::Call::ForPage> with port 6.
;; In: carry = set for ProDOS's call
.proc DiskCall
    lda #DISK_PAGE
    jmp Call::ForPage
.endproc

;; What <DiskBoot::StartDrive> copies to <SmartPort::Command> to find out if there is a 5.25-inch drive: command $FF,
;; which only this firmware has, unit $60, the buffer at <DiskBoot::BootSector> and block 0.
FindDriveCommand:
    .byte $FF, DiskBoot::DISK_SLOT
    .word DiskBoot::BootSector, 0

;; How many bytes <SmartPort::FindDriveCommand> has.
FIND_DRIVE_SIZE = * - FindDriveCommand

;; Clears the screen, and spoils the memory as at power-up: nothing in this bank calls it.
.proc ClearScreenAndMemory
    jsr Home
    jmp Startup::ClearMemory

    ; Unused.
    .byte $00
.endproc

;; Resets the drives: <SmartPort::CallOtherBank> with the carry clear.
.proc ResetDrives
    clc
    ; Falls into CallOtherBank.
.endproc

;; Calls from one ROM bank a routine of the other. The code is at the same address in both, but for the jsr: the bank
;; that runs after the first switch is the other one, and its jsr is the one that counts.
;;
;; Called here, it runs the second bank's `SmartPort::StartOrReset`: carry set to start from a drive, clear to reset
;; them. The jsr here is what the second bank calls: the start of its code at $0300, which reads a disk's first block.
;; Entry:
;;   Second = the same, for the calls to the drives: the jsr here is the second bank's into its code at $0320
.proc CallOtherBank
    sta RomBankToggle
    jsr BootBlockCode
    sta RomBankToggle
    rts

    ;; Called here, it runs the second bank's `SmartPort::Perform`, with A = $80 for ProDOS's call and 0 for
    ;; SmartPort's.
    ;;
    ;; The jsr here is what the second bank calls: its code at $0320, to read the block from the port's
    ;; other drive, whose unit it has set.
    Second:
    sta RomBankToggle
    jsr RetryBlockCode
    sta RomBankToggle
    rts
.endproc

;; The code that the second bank copies here to start from a disk: reads block 0 of the drive in port X and runs it.
BootBlockCode = $0300

;; The part of <SmartPort::BootBlockCode> that reads the block.
RetryBlockCode = $0320
.else

;; The kind of call: bit 7 is set for ProDOS's. The second bank gets it in the byte's bit 7.
CallKind = $0478

;; The port, 5, for the boot block, which takes it in X, times 16.
BootPort = $58

;; Starts from the first drive that is no 5.25-inch one: reads its block 0 and runs it at its second byte.
;;
;; When the read fails or the block's first byte is not 1, or its second is 0, it shows <SmartPort::DiskMessage> and
;; stops.
.proc StartFromDisk
    ldx #5
    stx BootPort
    lda #PORT_PAGE
    sta ExpansionRomSlot
    jsr ResetDrives
    ldy #READ_COMMAND_SIZE - 1

    ;; The command to read the block.
    NextByte:
    lda ReadCommand,y
    sta Command,y
    dey
    bpl NextByte
    jsr ProDosEntry
    bcs ShowMessage
    ldx DiskBoot::BootSector
    dex
    bne ShowMessage
    ldx DiskBoot::BootSector + 1
    beq ShowMessage
    lda BootPort
    asl a
    asl a
    asl a
    asl a
    tax
    jmp DiskBoot::BootSector + 1
.endproc

;; Shows <SmartPort::DiskMessage> on the screen, and stops.
.proc ShowMessage
    ldx #DISK_MESSAGE_SIZE - 1

    ;; The next character, from the last.
    Next:
    lda DiskMessage,x
    sta DiskBoot::MessageLine,x
    dex
    bpl Next

    ;; Waits for a reset.
    Hang:
    bra Hang
.endproc

;; What <SmartPort::ShowMessage> shows, for the 5.25-inch drive too.
DiskMessage:
    .byte "Check Disk Drive."

;; How many characters <SmartPort::DiskMessage> has.
DISK_MESSAGE_SIZE = * - DiskMessage

;; The bytes for <SmartPort::Command>: read block 0 of the first drive into <DiskBoot::BootSector>.
ReadCommand:
    .byte READ_BLOCK, $50
    .word DiskBoot::BootSector, 0

;; How many bytes <SmartPort::ReadCommand> has.
READ_COMMAND_SIZE = * - ReadCommand

;; Resets the drives: runs <SmartPort::ResetCode> in page zero, where it can be a SmartPort call from RAM.
;;
;; It writes over <SmartPort::ResetArea> and the 8 bytes after it.
.proc ResetDrives
    ldx #RESET_CODE_SIZE - 1

    ;; The next byte, from the last.
    Next:
    lda ResetCode,x
    sta ResetArea,x
    dex
    bpl Next
    jmp ResetArea
.endproc
.if ROM_VERSION = 0

;; Where <SmartPort::ResetCode> runs.
ResetArea = $00
.else

;; Where <SmartPort::ResetCode> runs: past the pointer at 0 with which a power-up looks for a port to start from.
ResetArea = $02
.endif

;; SmartPort's command to reset a drive, INIT.
INIT_COMMAND = 5

;; The code of <SmartPort::ResetDrives>: the call INIT, with 1 parameter, unit 0, for all of them.
ResetCode:
    jsr Call
    .byte INIT_COMMAND
    .word ResetArea + ResetParameters - ResetCode
    rts

;; The parameters in <SmartPort::ResetCode>: how many, and the unit. The third byte is not used.
ResetParameters:
    .byte 1, 0, 0

;; How many bytes <SmartPort::ResetCode> has.
RESET_CODE_SIZE = ResetParameters + 2 - ResetCode

    ; Unused.
    .res $C58E - *
.endif

.endscope

.include "NibbleTable.asm"

;; Takes the next character of the input line, made uppercase.
;;
;; At $C5B4.
;; In: Y = its position in <InputBuffer>
;; Out: A = the character, Y = the next position
;; Keeps: X
.proc NextInputCharacter
    .assert * = $C5B4, "NextInputCharacter must stay at $C5B4."
    lda InputBuffer,y
    iny
    jmp MakeUppercase
.endproc

;; The computer's name, which the Monitor shows at power-up.
;;
;; At $C5BB.
TitleText:
.assert * = $C5BB, "TitleText must stay at $C5BB."
.if ROM_VERSION = 5
    .byte "Apple IIc +"
.else
    .byte "Apple //c"
.endif

;; Disassembles the instruction at <ProgramCounter>/<ProgramCounterHigh> and moves them past it.
;; Keeps: nothing
.proc ListInstruction
    jsr Disassembler::PrintInstruction
    jsr NextInstruction::Next
    sta ProgramCounter
    sty ProgramCounterHigh
    rts
.endproc

.include "MouseBasic.asm"

;; Puts the mouse's position into <InputBuffer>, in the second ROM bank, and returns it as a line `BASIC` has read.
;; In: A = the character under the cursor, Y = <CursorColumn>, and Y pushed
;; Out: A = a Return, X = its place in <InputBuffer>, Y = as it was pushed
;; Also: BASICIN (IICREF84)
.proc ReadMouseLine
    jmp ReadMouseLineInSecondBank

    ; Unused.
    .if ROM_VERSION = 5
    .byte $00, $00
    .else
    .byte $00, $00, $00, $00
    .endif
.endproc
.if ROM_VERSION = 5

    ; Unused.
    .byte $00, $00, $00
.else

;; Goes to <SmartPort::ShowMessage>, for the 5.25-inch drive's start.
;;
;; At $C5F5, within the reach of a branch of <DiskBoot::ReadSector>.
.proc ShowDiskMessage
    jmp SmartPort::ShowMessage
.endproc
.endif

;; Resets the drives on the disk port, for a reset: <SmartPort::ResetDrives>.
;;
;; At $C5F8.
.proc ResetSmartPort
    .assert * = $C5F8, "ResetSmartPort must stay at $C5F8."
    jmp SmartPort::ResetDrives
.endproc

.scope SmartPort continued

;; What programs read of a SmartPort's page, from $C5FB: the kind, 0; the blocks, 0 as only a status call tells them;
;; and ProDOS's byte for the drives: removable disks, four drives, and status, reading, writing and formatting.
PageData:
.assert * = $C5FB, "SmartPort::PageData must stay at $C5FB."
    .byte 0
    .word 0
    .byte %10111111

;; The offset of <SmartPort::ProDosEntry> in the page; SmartPort's is 3 bytes on.
DriverOffset:
    .byte <ProDosEntry
.assert * = $C600, "SmartPort's page must end at $C5FF."

.endscope
