; retrocore: style=strict
;; The BIOS of IMSAI's CP/M 1.31 for the IMSAI 8080: its console, printer and paper tape by <Devices>, and the disks
;; of its FIF. It is the last 768 bytes of memory, and <BiosEntries> gives its jumps' places.
;;
;; It assembles byte-identically to what is in a system disk's track 1 (ImsaiCpmSourceTests). What isn't used is free
;; for the owner's changes.

.cpu I8080

.include "CpmEquates.asm"

;; The disk drives.
;; Also: NDISKS (IMSCPM)
DISKS = 2

;; How often a disk command is tried. The FIF has tried most errors 11 times itself by then.
MOST_TRIES = 15

;; The FIF's status for a drive that isn't ready.
NOT_READY = $A1

;; The bit of an 8251's status that says that a character waits.
CHARACTER_WAITS = $02

;; What a character's parity is taken off with.
CHARACTER_MASK = $7F

;; The bits that <Dispatch> takes.
DEVICE_MASK = $06

;; Ends a file, and is what a device that isn't there gives.
;; Also: CTRLZ (IMSCPM)
END_OF_FILE = $1A

;; What the second terminal's key gives in place of <RUBOUT>, so that no shift is needed for it.
UNDERLINE = $5F

;; Takes back a character.
RUBOUT = $7F

;; What <Terminal::EndLine> counts for 100 ms, at 9.5 microseconds each, while a teletype's carriage goes back.
LINE_DELAY = 10500

;; The same for the second terminal, which needs no time.
SCREEN_DELAY = 1

;; Added to the digits from A on, for their letters.
LETTER_OFFSET = 'A' - '0' - 10

.org Bios

;; The jumps of <BiosEntries>.
;; Also: ENTAB (IMSCPM)
Entries:
    jmp CpmSystem
    jmp WarmStart
    jmp Console::Status
    jmp Console::Input
    jmp Console::Output
    jmp Print
    jmp Punch
    jmp ReadTape
    jmp Disk::Home
    jmp Disk::Select
    jmp Disk::SetTrack
    jmp Disk::SetSector
    jmp Disk::SetBuffer
    jmp Disk::Read
    jmp Disk::Write
    jmp ShowCrash
    jmp CpmSystem

.assert * == Bios + BiosEntries::MESSAGE, "The message must follow the jumps."

;; What BOOT shows.
;; Also: MESSAGE (IMSCPM)
Message:
    .byte CARRIAGE_RETURN, LINE_FEED, "IMSAI 16K CP/M VERS 1.31 ", 0
    .byte "(C) 1976"

;; The disks.
.scope Disk

;; Reads a sector.
;; Out: A = 0, or 2 for an error
;; Keeps: B, C
;; Also: READ (IMSCPM)
.proc Read
    lda Command + DiskCommand::OPERATION
    ani ALL_DRIVES
    ori READ_SECTOR
    jmp Run
.endproc

;; Writes a sector.
;; Out: A = 0, or 2 for an error
;; Keeps: B, C
;; Also: WRITE (IMSCPM)
.proc Write
    lda Command + DiskCommand::OPERATION
    ani ALL_DRIVES
    ori WRITE_SECTOR
    ; Falls into Run.
.endproc

;; Has the FIF run a command. A drive that isn't ready is waited for. Another error is shown in the front panel's
;; lights, and the command tried again, <MOST_TRIES> times in all.
;;
;; The value is meant to be the high four bits of the last error. But after the last one A has what restored the
;; drives, so that the value is always 2.
;; In: A = <DiskCommand::OPERATION>
;; Out: A = 0, or 2 for an error
;; Keeps: B, C
;; Also: W1 (IMSCPM)
.proc Run
    sta Command + DiskCommand::OPERATION
    push b
    mvi c,MOST_TRIES

    ;; Tries it.
    ;; Also: EX0 (IMSCPM)
    Try:
    lxi h,Command + DiskCommand::STATUS
    xra a
    mov m,a
    out FLOPPY

    ;; Waits for the status.
    ;; Also: EX1 (IMSCPM)
    Wait:
    add m
    jz Wait
    cpi DISK_DONE
    jz End
    cpi NOT_READY
    jz Try
    cma
    out PANEL
    mvi a,RESTORE_DRIVES | ALL_DRIVES
    out FLOPPY
    dcr c
    jnz Try

    ;; Shifts the value.
    ;; Also: EX2 (IMSCPM)
    End:
    ani $F0
    rar
    rar
    rar
    rar
    pop b
    ret
.endproc

;; Moves the heads of all drives to track 0, and chooses it.
;; Out: A, C = 0
;; Keeps: B, D, E, H, L
;; Also: HOME (IMSCPM)
.proc Home
    mvi a,RESTORE_DRIVES | ALL_DRIVES
    out FLOPPY
    mvi c,0
    ; Falls into SetTrack.
.endproc

;; Chooses the track.
;; In: C = the track
;; Keeps: B, C, D, E, H, L
;; Also: SETTRK (IMSCPM)
.proc SetTrack
    mov a,c
    sta Command + DiskCommand::TRACK + 1
    ret
.endproc

;; Chooses the sector.
;; In: C = the sector
;; Keeps: B, C, D, E, H, L
;; Also: SETSEC (IMSCPM)
.proc SetSector
    mov a,c
    sta Command + DiskCommand::SECTOR
    ret
.endproc

;; Chooses the memory.
;; In: B, C = the address
;; Keeps: B, C, D, E, H, L
;; Also: SETDMA (IMSCPM)
.proc SetBuffer
    mov a,c
    sta Command + DiskCommand::BUFFER
    mov a,b
    sta Command + DiskCommand::BUFFER + 1
    ret
.endproc

;; Chooses the disk. Its number is compared with <DISKS>, but nothing is done about one that is too high.
;; In: C = the disk, 0 for A
;; Out: C = $FF
;; Keeps: B, D, E, H, L
;; Also: SELDSK (IMSCPM)
.proc Select
    mov a,c
    cpi DISKS
    mvi a,DRIVE_A << 7

    ;; Shifts the drive's bit.
    ;; Also: SD1 (IMSCPM)
    NextDisk:
    rlc
    dcr c
    jp NextDisk
    sta Command + DiskCommand::OPERATION
    ret
.endproc

.endscope

;; The console.
.scope Console

;; Looks for a key.
;; Out: A = $FF if one waits, or 0
;; Also: CONSTAT (IMSCPM)
.proc Status
    call CheckDevice
    ora a
    rz
    mvi a,$FF
    ret
.endproc

;; Asks the device that <Devices> gives.
;; Out: A = 0 without a key
;; Also: CONS (IMSCPM)
.proc CheckDevice
    lda Devices
    call DispatchConsole
    .word Terminal::Status
    .word Screen::Status
    .word CheckTape
    .word GiveEnd
.endproc

;; The paper tape's reader as the console, for a batch. No key ever waits there, as one can stop what is going on.
;; Out: A = 0
;; Keeps: B, C, D, E, H, L
;; Also: READERSTAT (IMSCPM)
.proc CheckTape
    xra a
    ret
.endproc

;; Reads a key.
;; Out: A = the character
;; Also: CONIN (IMSCPM)
.proc Input
    lda Devices
    call DispatchConsole
    .word Terminal::Input
    .word Screen::ReadKey
    .word ReadTape
    .word GiveEnd
.endproc

;; Shows a character.
;; In: C = the character
;; Keeps: B, C, H, L
;; Also: CONOUT (IMSCPM)
.proc Output
    lda Devices
    call DispatchConsole
    .word Terminal::Output
    .word Screen::Output
    .word Print
    .word Screen::Output
.endproc

.endscope

;; Prints a character.
;; In: C = the character
;; Keeps: B, C, H, L
;; Also: LIST (IMSCPM)
.proc Print
    lda Devices
    rlc
    rlc
    call DispatchConsole
    .word Terminal::Output
    .word Screen::Output
    .word PrintLine
    .word Screen::Output
.endproc

;; Punches a character. The entries after the first are free for a punch's own routine.
;; In: C = the character
;; Keeps: B, C, H, L
;; Also: PUNCH (IMSCPM)
.proc Punch
    lda Devices
    rrc
    rrc
    rrc
    call Dispatch
    .word Terminal::Output
    .word Screen::Output
    .word Screen::Output
    .word Screen::Output
.endproc

;; Reads a character from the paper tape. The entries after the first are free for a reader's own routine.
;; Out: A = the character
;; Also: READER (IMSCPM)
.proc ReadTape
    lda Devices
    rrc
    call Dispatch
    .word Terminal::Input
    .word GiveEnd
    .word GiveEnd
    .word GiveEnd
.endproc

;; Goes to one of the four addresses after the call, by bits 0 and 1 of A.
;; In: A = the device's number
;; Keeps: B, C, D, E, H, L
;; Also: RLCDISPATCH (IMSCPM)
.proc DispatchConsole
    rlc
    ; Falls into Dispatch.
.endproc

;; Goes to one of the four addresses after the call, by bits 1 and 2 of A. That routine returns to the caller's
;; caller.
;; In: A = the device's number, in bits 1 and 2
;; Keeps: B, C, D, E, H, L
;; Also: DISPATCH (IMSCPM)
.proc Dispatch
    ani DEVICE_MASK
    xthl
    push d
    mov e,a
    mvi d,0
    dad d
    mov a,m
    inx h
    mov h,m
    mov l,a
    pop d
    xthl
    ret
.endproc

;; The terminal on the SIO 2's channel A.
.scope Terminal

;; Waits for a key.
;; Out: A = the character
;; Keeps: B, C, D, E, H, L
;; Also: TTYIN (IMSCPM)
.proc Input
    call Status
    jz Input
    in TERMINAL_DATA
    ani CHARACTER_MASK
    ret
.endproc

;; Looks for a key.
;; Out: A = 0 without one, zero = set without one
;; Keeps: B, C, D, E, H, L
;; Also: TTYSTAT (IMSCPM)
.proc Status
    in TERMINAL_STATUS
    ani CHARACTER_WAITS
    ret
.endproc

;; Shows a character, and waits for <LINE_DELAY> after a <CARRIAGE_RETURN>.
;; In: C = the character
;; Keeps: B, C, H, L
;; Also: TTYOUT (IMSCPM)
.proc Output
    in TERMINAL_STATUS
    rrc
    jnc Output
    mov a,c
    out TERMINAL_DATA
    cpi CARRIAGE_RETURN
    rnz
    lxi d,LINE_DELAY
    ; Falls into EndLine.
.endproc

;; Waits while DE counts down past 0.
;; In: DE = the count, A = a value below $80
;; Keeps: B, C, H, L
;; Also: TTYWT1 (IMSCPM)
.proc EndLine
    dcx d
    ora d
    jp EndLine
    ret
.endproc

.endscope

;; The second terminal, on channel B.
.scope Screen

;; Waits for a key.
;; Out: A = the character, zero = set for a 0
;; Keeps: B, C, D, E, H, L
;; Also: CRTIN (IMSCPM)
.proc Input
    call Status
    jz Input
    in SCREEN_DATA
    ani CHARACTER_MASK
    ret
.endproc

;; Looks for a key.
;; Out: A = 0 without one, zero = set without one
;; Keeps: B, C, D, E, H, L
;; Also: CRTSTAT (IMSCPM)
.proc Status
    in SCREEN_STATUS
    ani CHARACTER_WAITS
    ret
.endproc

;; Waits for a key on a Lear Siegler ADM-3 or the like. Its BREAK key, which gives a 0, does nothing, and <UNDERLINE>
;; is a <RUBOUT>.
;; Out: A = the character
;; Keeps: B, C, D, E, H, L
;; Also: LSCRTIN (IMSCPM)
.proc ReadKey
    call Input
    jz ReadKey
    cpi UNDERLINE
    rnz
    mvi a,RUBOUT
    ret
.endproc

;; Shows a character, and waits for <SCREEN_DELAY> after a <CARRIAGE_RETURN>. This is also the device that isn't
;; there, whose output is lost without a terminal here.
;; In: C = the character
;; Keeps: B, C, H, L
;; Also: CRTOUT (IMSCPM), NULLO (IMSCPM), PUNO (IMSCPM)
.proc Output
    in SCREEN_STATUS
    rrc
    jnc Output
    mov a,c
    out SCREEN_DATA
    cpi CARRIAGE_RETURN
    rnz
    lxi d,SCREEN_DELAY
    jmp Terminal::EndLine
.endproc

.endscope

;; Sends a character to the line printer, without looking whether it is ready.
;; In: C = the character
;; Keeps: B, C, D, E, H, L
;; Also: LPTOUT (IMSCPM)
.proc PrintLine
    mov a,c
    out PRINTER
    ret
.endproc

;; Gives an <END_OF_FILE>, for an input that isn't there. As a console's status, it says that a key always waits.
;; Out: A = <END_OF_FILE>
;; Keeps: B, C, D, E, H, L
;; Also: NULLI (IMSCPM), NULLSTAT (IMSCPM), RDRIN (IMSCPM), RDRSTAT (IMSCPM)
.proc GiveEnd
    mvi a,END_OF_FILE
    ret
.endproc

;; Tells of a restart 7, which a program that has gone wrong finds where there is no memory: CRASH, the address after
;; it, and the byte there was at the restart. Then it starts CP/M again. The address is on the stack.
;; Also: NXM (IMSCPM)
.proc ShowCrash
    pop b
    lxi sp,StackEnd
    push b
    lxi h,CrashText
    call ShowText
    pop h
    mov a,h
    call ShowByte
    mov a,l
    call ShowByte
    mvi c,' '
    call Console::Output
    dcx h
    mov a,m
    call ShowByte
    ; Falls into WarmStart.
.endproc

;; Reads BOOT's first sector to address 0, and starts it at its warm start, with <Devices> in B and <CurrentDisk> in
;; C. An error isn't looked for.
;; Also: WBOOT (IMSCPM)
.proc WarmStart
    mvi a,DRIVE_A
    sta Command + DiskCommand::OPERATION
    sta Command + DiskCommand::SECTOR
    lxi h,0
    shld Command + DiskCommand::TRACK
    shld Command + DiskCommand::BUFFER
    lda CurrentDisk
    mov c,a
    lda Devices
    mov b,a
    call Disk::Read
    jmp BootWarm
.endproc

;; BOOT's entry for a warm start.
;; Also: WBOOTE (IMSCPM)
BootWarm = Reboot + 3

;; Shows a text with a 0 after it.
;; In: HL = the text
;; Also: CONOMSG (IMSCPM)
.proc ShowText
    mov a,m
    ora a
    rz
    mov c,a
    call Console::Output
    inx h
    jmp ShowText
.endproc

;; What <ShowCrash> starts with.
;; Also: NXMMSG (IMSCPM)
CrashText:
    .asciiz "CRASH "

;; Shows a byte as two digits.
;; In: A = the byte
;; Keeps: B, H, L
;; Also: HOUT (IMSCPM)
.proc ShowByte
    push psw
    rrc
    rrc
    rrc
    rrc
    call ShowDigit
    pop psw
    ; Falls into ShowDigit.
.endproc

;; Shows the low four bits as a digit.
;; In: A = the byte
;; Keeps: B, H, L
;; Also: HOUTNIBL (IMSCPM)
.proc ShowDigit
    ani $0F
    cpi 10
    jm Digit
    adi LETTER_OFFSET

    ;; Shows it.
    ;; Also: HNBL1 (IMSCPM)
    Digit:
    adi '0'
    mov c,a
    jmp Console::Output
.endproc

;; The end of what is used.
;; Also: ENDBIOS (IMSCPM)
EndOfBios:

.org MemoryEnd - 3

    ; Where programs for older systems call CP/M. It tells of the call as a crash.
    jmp ShowCrash
