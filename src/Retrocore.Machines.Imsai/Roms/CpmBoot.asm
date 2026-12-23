; retrocore: style=strict
;; BOOT, the loader of IMSAI's CP/M 1.31 for the IMSAI 8080 with a FIF, in the first two sectors of each system disk.
;; The FIF's own loader reads the first of them to address 0 and starts it there, and so does the BIOS after a program.
;; This then reads the rest of tracks 0 and 1, but for the last two sectors, which the system doesn't need, and starts
;; <Bios>.
;;
;; It assembles byte-identically to the disk's sectors (ImsaiCpmSourceTests). The FIF is told of <Command>'s address
;; once, and then runs what is there each time that <COMMAND_NUMBER> is written to <FLOPPY>.

.cpu I8080

.include "CpmEquates.asm"

; The disk.

;; The first of the system's tracks.
;; Also: FTRK (IMSCPM)
FIRST_TRACK = 0

;; The last of them.
;; Also: LTRK (IMSCPM)
LAST_TRACK = 1

;; The sectors before the system's: this program's first. Its second one is read as if it were the system's.
;; Also: NSECTB4SYSTEM (IMSCPM)
SECTORS_BEFORE = 1

;; How many sectors further the next one read is. The track is read in as many turns.
;; Also: SKEW (IMSCPM)
SECTOR_STEP = 5

;; The sectors of a track.
;; Also: NSCTPT (IMSCPM)
TRACK_SECTORS = 26

;; The number of a track's first sector.
;; Also: FSCT (IMSCPM)
FIRST_SECTOR = 1

;; One more than a track's last sector.
;; Also: ETSCT (IMSCPM)
END_SECTOR = FIRST_SECTOR + TRACK_SECTORS

;; The bytes of a sector.
;; Also: SCTSIZ (IMSCPM)
SECTOR_SIZE = 128

;; Where the first track's first sector would go, if it were read.
;; Also: FSTDMA (IMSCPM)
FirstBuffer = CpmSystem - (SECTORS_BEFORE * SECTOR_SIZE) - SECTOR_SIZE

;; The lowest address that is read to. It is this program's second sector's, which goes to <SecondSector> instead.
;; Also: FSTRDMA (IMSCPM)
LowestBuffer = CpmSystem - SECTOR_SIZE

;; Where this program's second sector runs.
;; Also: BBASE2 (IMSCPM)
SecondSector = Reboot + SECTOR_SIZE

; The parts of the BIOS that this uses.

;; Goes to the BIOS from a cold start.
;; Also: BOOTR (IMSCPM)
StartCold = Bios + BiosEntries::COLD_START

;; Reads the system again.
;; Also: WBOOT (IMSCPM)
ReadAgain = Bios + BiosEntries::WARM_START

;; Shows the character in C.
;; Also: CONOUT (IMSCPM)
ShowCharacter = Bios + BiosEntries::CONSOLE_OUTPUT

;; Tells of a restart 7.
;; Also: NXM (IMSCPM)
Crash = Bios + BiosEntries::CRASH

;; Goes to the BIOS from a warm start.
;; Also: WBOOTR (IMSCPM)
StartWarm = Bios + BiosEntries::WARM_RETURN

;; The message for a cold start.
;; Also: MESSAGE (IMSCPM)
Message = Bios + BiosEntries::MESSAGE

; Devices.

;; Written to <INTERRUPTS> as if level 6 were running: only level 7 interrupts, which IMSAI left for a RAM 4A's write
;; protection.
LEVEL_7_ONLY = %00001001

;; The first byte to an 8251: a mode, 8 data bits, no parity, 1.5 stop bits and 16 clocks a bit, or, if the 8251 had
;; its mode already, a command.
USART_MODE = $AE

;; The command that makes an 8251 wait for a mode.
USART_RESET = $40

;; The command that turns an 8251's sending and receiving on, with its DTR and RTS, and clears its errors.
USART_COMMAND = $37

;; The 8080's JMP.
JUMP_INSTRUCTION = $C3

;; The 8080's LXI H, which here skips the next two bytes.
SKIP_TWO = $21

.org Reboot

;; Where the FIF's loader starts this. D says that it is a cold start.
.proc BootCold
    mvi d,$FF
    .byte SKIP_TWO
    ; Falls into BootWarm.
.endproc

;; Where the BIOS starts it, once it has read this first sector again.
;;
;; There is no stack until the disk is read, as SP has the address of the memory.
;; In: B = <Devices>, C = <CurrentDisk>, which are kept
;; Also: WBOOTE (IMSCPM)
.proc BootWarm
    mvi d,0

    ; Gives the FIF the address of Command.
    mvi a,SET_ADDRESS + COMMAND_NUMBER
    out FLOPPY
    mvi a,<Command
    out FLOPPY
    xra a
    out FLOPPY
    lxi h,FirstBuffer

    ;; Starts a track, with its memory's address in HL.
    ;; Also: R0 (IMSCPM)
    NextTrack:
    mvi a,<(FIRST_SECTOR - SECTOR_STEP)

    ;; Goes on to the next sector, if its memory is the system's.
    ;; Also: R1 (IMSCPM)
    NextSector:
    adi SECTOR_STEP
    mov e,a
    sta BootCommand + DiskCommand::SECTOR
    shld BootCommand + DiskCommand::BUFFER

    ; SP is the address, and stays so until the next sector's. HL = SP - LowestBuffer.
    sphl
    lxi h,LowestBuffer
    xra a
    sub l
    mov l,a
    mvi a,0
    sbb h
    mov h,a
    dad sp
    jnc Advance
    mov a,l
    ora h
    jnz CheckEnd
    lxi h,SecondSector
    shld BootCommand + DiskCommand::BUFFER

    ;; Compares the address with <MemoryEnd>.
    ;; Also: R1A (IMSCPM)
    CheckEnd:
    lxi h,MemoryEnd
    xra a
    sub l
    jmp ReadSector
.endproc

.org Command

;; The first command. It is here since the BIOS uses this place too, so that the FIF needs its address only once.
BootCommand:
    .byte READ_SECTOR | DRIVE_A
    .byte 0
    .dbyt FIRST_TRACK
    .byte 1
    .word FirstBuffer

;; Reads the sector, unless its address is <MemoryEnd> or more.
;;
;; An error is shown in the front panel's lights, and then this tries again, for as long as it takes.
;; In: A, H = <MemoryEnd>, half negated, SP = the memory's address, E = the sector
;; Also: BOOT1 (IMSCPM)
.proc ReadSector
    mov l,a
    mvi a,0
    sbb h
    mov h,a
    dad sp
    jc Advance

    ;; Has the FIF read it.
    ;; Also: R2 (IMSCPM)
    Read:
    xra a
    lxi h,BootCommand + DiskCommand::STATUS
    mov m,a
    out FLOPPY

    ;; Waits for the status.
    ;; Also: WAIT (IMSCPM)
    Wait:
    add m
    jz Wait
    cpi DISK_DONE
    jz Advance
    cma
    out PANEL
    mvi a,RESTORE_DRIVES | DRIVE_A
    out FLOPPY
    jmp Read
.endproc

;; Goes on to the sector <SECTOR_STEP> further, or in the track's next turn, or in the next track. Then it starts the
;; system.
;;
;; The first 128 bytes of this program must hold what comes before <Advance::TrackDone>, as the rest is read as the
;; first track's second sector.
;; In: E = the sector, SP = the memory's address, D = 0 for a warm start
;; Also: OK (IMSCPM)
.proc Advance
    mov a,e
    lxi h,SECTOR_STEP * SECTOR_SIZE
    cpi END_SECTOR - SECTOR_STEP
    jm AddOffset
    jz TrackDone
    sbi TRACK_SECTORS
    lxi h,((SECTOR_STEP - TRACK_SECTORS) * SECTOR_SIZE) & $FFFF

    ;; Finds the address.
    ;; Also: DADSP (IMSCPM)
    AddOffset:
    dad sp
    jmp BootWarm::NextSector

    ;; Goes to the next track.
    ;; Also: NXTTRK (IMSCPM)
    TrackDone:
    dad sp
    lda BootCommand + DiskCommand::TRACK + 1
    inr a
    sta BootCommand + DiskCommand::TRACK + 1
    cpi LAST_TRACK + 1
    jm BootWarm::NextTrack

    ; The disk is read, and the stack can be used.
    lxi sp,StackEnd
    lxi h,SerialBytes
    mov a,m

    ;; Sends a byte to both of the SIO 2's channels, until the 0.
    ;; Also: SIOLUP (IMSCPM)
    NextSerialByte:
    out TERMINAL_STATUS
    out SCREEN_STATUS
    inx h
    mov a,m
    ora a
    jnz NextSerialByte
    xra a
    out SERIAL_CONTROL
    mvi a,START_PRINTER
    out PRINTER

    ; The jumps at the start of memory.
    mvi a,JUMP_INSTRUCTION
    lxi h,ReadAgain
    sta Reboot
    shld Reboot + 1
    lxi h,SystemCall
    sta SystemJump
    shld SystemJump + 1
    lxi h,Crash
    sta Restart7
    shld Restart7 + 1

    in PANEL
    sta Devices
    mov a,d
    ora a
    jz EndWarm

    ; A cold start.
    lxi h,Message

    ;; Shows a character of the message.
    ;; Also: MSLOOP (IMSCPM)
    NextCharacter:
    mov c,m
    call ShowCharacter
    inx h
    mov a,m
    ora a
    jnz NextCharacter
    mvi a,LEVEL_7_ONLY
    out INTERRUPTS
    mvi c,0
    jmp StartCold

    ;; Ends a warm start: <Devices> stays as the program left it.
    ;; Also: WBOOT9 (IMSCPM)
    EndWarm:
    mov a,b
    sta Devices
    jmp StartWarm
.endproc

;; What the SIO 2's channels are sent. The first two bytes leave an 8251 waiting for its mode, whether it had one or
;; not.
;; Also: SIOSTRING (IMSCPM)
SerialBytes:
    .byte USART_MODE, USART_RESET, USART_MODE, USART_COMMAND, 0
    .byte "(C) 1976"
