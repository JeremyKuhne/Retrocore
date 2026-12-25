; retrocore: style=strict
;; MITS's Hard Disk Boot Loader (HDBL), two 256-byte PROMs on the Altair Turnkey Module: at $FC00 the loader, which
;; boots an 88-HDSK Datakeeper hard disk, and at $FD00 a monitor for a terminal on the 88-2SIO, as the Turnkey's
;; TURMON is but in hexadecimal, with a command that runs the loader. They call each other, so neither works alone.
;; The source assembles byte-identically to the PROMs (AltairPromSourceTests), but for the 28 bytes after the loader,
;; which the dump lacks and are 0 here.
;;
;; Running $FC00 boots the disk. Its page 0 says where the system is: a page number and a count of pages, at bytes 40
;; to 43. <DiskLoader> reads them into memory from <LoadAddress> and runs them.
;;
;; Running $FD00 starts <Monitor>, which shows a period and takes a command's letter: <Monitor::Modify>, M, shows and
;; changes memory, <Monitor::Jump>, J, runs a program, and L boots the disk. Anything else gets the period again, or a
;; question mark first where a hexadecimal digit was wanted.
;;
;; The 88-HDSK's controller is a computer of its own. The Altair talks to it through an 88-4PIO, writing commands of
;; 16 bits, and reads a page from one of its buffers. A page is 256 bytes. Retrocore has no 88-HDSK, whose ports then
;; read $FF, so there the loader finds an error at once, shows LOAD ERROR:7F and goes to the monitor.
;;
;; The historical names are those of Martin Eberhard's disassembly, which calls the PROMs HD-TBL. Its names for the
;; errors' bits, which the PROMs only show together, are left out: ERDNR, ERBADS, ERSCRC, ERHCRC, ERSWRG, ERCWRG and
;; ERHWRG. So is WPROT, the write-protect bit, which they mask off.

.cpu I8080

;; Where the system goes, and where it starts.
;; Also: LDADDR (HDTBL13)
LoadAddress = $0000

;; The stack's top.
;; Also: STACK (HDTBL13)
StackTop = $C000

; The 88-2SIO's first ACIA, which the terminal is on.

;; Its status, read, and its control register, written.
AciaStatus = $10

;; Its data.
AciaData = $11

;; <AciaStatus> written: resets it.
ACIA_RESET = %00000011

;; <AciaStatus> written: characters of 8 bits and two stop bits, at a sixteenth of its clock.
ACIA_CONTROL = %00010001

;; <AciaStatus> read: it can take a character.
ACIA_SENDS = $02

; The 88-HDSK's 88-4PIO, by the control and data registers of its four sections.

;; Port 0, section A's control register, whose bit 7 the controller sets when it is ready.
;; Also: CTLRDY (HDTBL13)
ReadyControl = $A0

;; Port 0, section A: the last command's errors. Reading them clears the ready bit.
;; Also: ERRFLG (HDTBL13)
Errors = $A1

;; Port 0, section B's control register, whose bit 7 the controller sets when it has a command.
;; Also: CTLACK (HDTBL13)
CommandControl = $A2

;; Port 0, section B: a command's high byte, written, which starts it. Reading it clears the bit that says the
;; controller has it.
;; Also: CMDHI (HDTBL13), RESACK (HDTBL13)
CommandHigh = $A3

;; Port 1, section A's control register, whose bit 7 the controller sets when it has data to read.
;; Also: CDSRDY (HDTBL13)
DataControl = $A4

;; Port 1, section A: a buffer's data.
;; Also: DDATA (HDTBL13)
DiskData = $A5

;; Port 1, section B's control register.
LowControl = $A6

;; Port 1, section B: a command's low byte.
;; Also: CMDLO (HDTBL13)
CommandLow = $A7

;; A section's control register that answers its handshake: its control line 2 pulses at each byte.
PULSED = %00101100

;; A section's control register whose control line 2 stays low until the other end answers.
HANDSHAKEN = %00100100

; The controller's commands, in bits 4 to 7 of the high byte.

;; Moves the heads to the cylinder in bits 0 to 9.
;; Also: CSEEK (HDTBL13)
SEEK = $00

;; Reads the sector in the low byte, whose bits 5 to 7 are the head, into the buffer in bits 8 and 9.
;; Also: CRDSEC (HDTBL13)
READ_SECTOR = $30

;; Sends as many bytes as the low byte says, 0 for 256, of the buffer in bits 8 and 9.
;; Also: CRDBUF (HDTBL13)
READ_BUFFER = $50

;; <Errors>' bits that are errors. The other says that the disk is write protected.
;; Also: ERMASK (HDTBL13)
ERROR_MASK = $7F

;; The sectors on one side of a cylinder.
;; Also: HDSPT (HDTBL13)
SECTORS_PER_TRACK = 24

;; A sector's low byte in <READ_SECTOR>, with the disk's other side.
OTHER_HEAD = $20

;; Where page 0 has the system's first page and its count of pages.
;; Also: OSOFF (HDTBL13)
SYSTEM_OFFSET = 40

; Characters.

;; A carriage return.
;; Also: CR (HDTBL13)
RETURN = $0D

;; A line feed.
;; Also: LF (HDTBL13)
LINE_FEED = $0A

;; Set in a text's last character.
LAST_CHARACTER = $80

.org $FC00

;; Sets the boards up and boots the hard disk.
;; Also: HDTBL1 (HDTBL13)
.proc DiskLoader
    lxi sp,StackTop
    call SetUp

    ;; Boots the hard disk. The monitor's L comes here.
    ;; Also: DOLCMD (HDTBL13)
    Load:
    call ShowNewLine

    ; Asks for the controller to be reset, if it isn't ready.
    in ReadyControl
    rlc
    jc ReadPageZero
    lxi d,ResetText
    call ShowText

    ;; Reads the system's first page and its count of pages from page 0.
    ;; Also: GPARMS (HDTBL13)
    ReadPageZero:
    lxi h,0
    call ReadPage
    mvi b,SYSTEM_OFFSET

    ;; Passes over the bytes before them.
    ;; Also: OFFLP (HDTBL13)
    SkipByte:
    in DiskData
    dcr b
    jnz SkipByte
    in DiskData
    mov l,a
    in DiskData
    mov h,a
    in DiskData
    mov e,a
    in DiskData
    mov d,a
    push d
    mvi b,<(256 - SYSTEM_OFFSET - 4)

    ;; Passes over the rest of the page.
    ;; Also: EATLP (HDTBL13)
    SkipRest:
    in DiskData
    dcr b
    jnz SkipRest
    lxi d,LoadingText
    call ShowText
    lxi d,LoadAddress

    ;; Reads page HL to DE. The pages left are on the stack.
    ;; Also: PAGELP (HDTBL13)
    NextPage:
    call ReadPage
    mvi b,0

    ;; Stores a byte of the page.
    ;; Also: BYTELP (HDTBL13)
    NextByte:
    in DiskData
    stax d
    inx d
    dcr b
    jnz NextByte
    inx h
    xthl
    dcx h
    mov a,h
    ora l
    jz Run
    xthl
    jmp NextPage

    ;; Runs the system. HL, the pages left, is 0, which is <LoadAddress>.
    ;; Also: XEQUTE (HDTBL13)
    Run:
    pchl
.endproc

;; Has the controller read a page and send it, for 256 reads of <DiskData>.
;; In: HL = the page
;; Keeps: B, C, D, E, H, L
;; Also: GTPAGE (HDTBL13)
.proc ReadPage
    push h
    push d
    push b

    ; Divides the page by the sectors of a cylinder, both sides, which leaves the cylinder in HL and the sector in D.
    mvi b,2 * SECTORS_PER_TRACK
    lxi d,16

    ;; Works out a bit of the cylinder.
    ;; Also: DIV1 (HDTBL13)
    NextBit:
    dad h
    mov a,d
    ral
    cmp b
    jc KeepRemainder
    sub b
    inr l

    ;; Keeps what is left for the next bit.
    ;; Also: DIV2 (HDTBL13)
    KeepRemainder:
    mov d,a
    dcr e
    jnz NextBit
    mov b,a

    ; Moves the heads to the cylinder.
    mov a,l
    out CommandLow
    in CommandHigh
    mov a,h
    ori SEEK
    out CommandHigh
    call WaitUntilReady

    ; The second half of the sectors is on the other side.
    mov a,b
    cpi SECTORS_PER_TRACK
    jc Read
    sui SECTORS_PER_TRACK
    adi OTHER_HEAD

    ;; Reads the sector into the controller's buffer 0.
    ;; Also: RDSECT (HDTBL13)
    Read:
    out CommandLow
    in CommandHigh
    mvi a,READ_SECTOR
    out CommandHigh
    call WaitUntilReady

    ; Asks for all 256 bytes of the buffer, after clearing what the ports still hold.
    in CommandHigh
    in DiskData
    xra a
    out CommandLow
    mvi a,READ_BUFFER
    out CommandHigh

    ;; Waits for the first byte.
    ;; Also: RDYWAT (HDTBL13)
    WaitForData:
    in DataControl
    rlc
    jnc WaitForData
    pop b
    pop d
    pop h
    ret
.endproc

;; Waits for the controller to finish a command. If it has an error, shows it and goes to the monitor, whose stack then
;; still has what the loader put there.
;; Keeps: B, C, D, E, H, L
;; Also: WATRDY (HDTBL13)
.proc WaitUntilReady
    in ReadyControl
    rlc
    jnc WaitUntilReady
    in Errors
    ani ERROR_MASK
    rz
    lxi d,ErrorText
    call ShowText
    call ShowByte
    call ShowNewLine
    jmp Monitor::NextCommand
.endproc

;; Sets up the 88-4PIO the hard disk's controller is on: its section As receive and its section Bs send.
;; Keeps: B, C, D, E, H, L
;; Also: HDINIT (HDTBL13)
.proc SetUpDisk
    ; With 0 in their control registers, the sections' data registers set their directions.
    xra a
    out ReadyControl
    out CommandControl
    out DataControl
    out LowControl
    out Errors
    out DiskData
    cma
    out CommandHigh
    out CommandLow
    mvi a,PULSED
    out ReadyControl
    out DataControl
    out LowControl
    mvi a,HANDSHAKEN
    out CommandControl
    in Errors
    ret
.endproc

    .res $FD00 - *

;; Sets the boards up and takes commands from the terminal.
;; Also: HDTBL2 (HDTBL13)
.proc Monitor
    lxi sp,StackTop
    call SetUp

    ;; Shows a period and takes a command.
    ;; Also: MAIN (HDTBL13)
    NextCommand:
    call ShowNewLine
    mvi a,'.'
    call ShowCharacter
    call ReadCharacter
    cpi 'L'
    jz DiskLoader::Load
    cpi 'M'
    jz Modify
    cpi 'J'
    jnz NextCommand

    ;; J: runs the program at the address typed.
    Jump:
    call ReadAddress
    pchl

    ;; M: shows memory from the address typed, a byte at a time, and takes a new value for each or a space to leave
    ;; it. It ends at a character that is neither, or at memory that does not keep what was typed.
    ;; Also: DOMCMD (HDTBL13)
    Modify:
    call ShowSpace
    call ReadAddress

    ; MVI A, which takes the next instruction as its operand.
    .byte $3E

    ;; Goes on to the next address.
    ;; Also: NXTADR (HDTBL13)
    NextAddress:
    inx h
    call ShowNewLine
    mov a,h
    call ShowByte
    mov a,l
    call ShowByte
    call ShowSpace
    mov a,m
    call ShowByte
    call ShowSpace
    call ReadByte
    jc NextAddress
    mov m,a
    cmp m
    jz NextAddress

    ;; Shows a question mark and takes another command. What the stack has stays on it, so many mistakes would run it
    ;; into what is under it.
    ;; Also: BADINP (HDTBL13)
    Mistake:
    mvi a,'?'
    call ShowCharacter
    jmp NextCommand
.endproc

;; Reads an address of four digits. A space in place of either byte's digits is taken as $20.
;; Out: HL = the address
;; Keeps: B, D, E
;; Also: GTADDR (HDTBL13)
.proc ReadAddress
    call ReadByte
    mov h,a
    call ReadByte
    mov l,a
    ret
.endproc

;; Reads a byte of two digits, or a space.
;; Out: carry = set for a space, and A = the byte, or the space
;; Keeps: B, D, E, H, L
;; Also: GTBYTE (HDTBL13)
.proc ReadByte
    call ReadCharacter
    cpi ' '
    stc
    rz
    call ToDigit
    rlc
    rlc
    rlc
    rlc
    mov c,a
    call ReadCharacter
    call ToDigit
    ora c
    ret
.endproc

;; Makes a hexadecimal digit a number. Anything else is a <Monitor::Mistake>.
;; In: A = the character
;; Out: A = the number, carry = clear
;; Keeps: B, C, D, E, H, L
;; Also: HX2BIN (HDTBL13)
.proc ToDigit
    cpi '0'
    jc Monitor::Mistake
    cpi '9' + 1
    jc Done

    ; A letter, whose lowercase is taken as its capital.
    ani $5F
    cpi 'A'
    jc Monitor::Mistake
    cpi 'F' + 1
    jnc Monitor::Mistake
    sui 'A' - '9' - 1

    ;; Leaves the digit's own bits.
    ;; Also: H2BDON (HDTBL13)
    Done:
    ani $0F
    ret
.endproc

;; Shows a byte as two digits.
;; In: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: PRBYTE (HDTBL13)
.proc ShowByte
    push psw
    rlc
    rlc
    rlc
    rlc
    call ShowDigit
    pop psw
    ; Falls into ShowDigit.
.endproc

;; Shows a digit.
;; In: A = the digit, in its low four bits
;; Keeps: B, C, D, E, H, L
;; Also: PRNIBL (HDTBL13)
.proc ShowDigit
    ani $0F
    cpi 10
    jc Show
    adi 'A' - '9' - 1

    ;; Shows it as a character.
    ;; Also: NIBDON (HDTBL13)
    Show:
    adi '0'
    jmp ShowCharacter
.endproc

;; Sets the terminal's ACIA and the hard disk's 88-4PIO up.
;; Keeps: B, C, D, E, H, L
;; Also: INIT (HDTBL13)
.proc SetUp
    mvi a,ACIA_RESET
    out AciaStatus
    mvi a,ACIA_CONTROL
    out AciaStatus
    jmp SetUpDisk
.endproc

; retrocore: ignore=keeps:carry|half-carry|negative|parity|zero -- PUSH PSW and POP PSW save the flags
;; Shows a text.
;; In: DE = the text, whose last character has <LAST_CHARACTER> set
;; Out: DE = the address after it
;; Keeps: A, B, C, H, L, carry, zero, negative, parity, half-carry
;; Also: PRINTF (HDTBL13)
.proc ShowText
    push psw

    ;; Shows a character.
    ;; Also: PFLOOP (HDTBL13)
    NextCharacter:
    ldax d
    call ShowCharacter
    inx d
    ani LAST_CHARACTER
    jz NextCharacter
    pop psw
    ret
.endproc

;; Goes to the start of a new line.
;; Keeps: B, C, D, E, H, L
;; Also: PCRLF (HDTBL13)
.proc ShowNewLine
    mvi a,RETURN
    call ShowCharacter
    mvi a,LINE_FEED
    jmp ShowCharacter
.endproc

;; Waits for a character from the terminal, and shows it.
;; Out: A = the character
;; Keeps: B, C, D, E, H, L
;; Also: GETCHR (HDTBL13)
.proc ReadCharacter
    in AciaStatus
    rrc
    jnc ReadCharacter
    in AciaData
    ani $7F

    ; JC, which takes the next instruction as its operand, and never jumps, as ANI clears carry.
    .byte $DA
    ; Falls into ShowSpace, past its instruction.
.endproc

;; Shows a space.
;; Keeps: B, C, D, E, H, L
;; Also: PSPACE (HDTBL13)
.proc ShowSpace
    mvi a,' '
    ; Falls into ShowCharacter.
.endproc

; retrocore: ignore=keeps:carry|half-carry|negative|parity|zero -- PUSH PSW and POP PSW save the flags
;; Shows a character, once the terminal can take it.
;; In: A = the character
;; Keeps: A, B, C, D, E, H, L, carry, zero, negative, parity, half-carry
;; Also: PRINTA (HDTBL13)
.proc ShowCharacter
    push psw

    ;; Waits for the last character to be on its way.
    ;; Also: PAWAIT (HDTBL13)
    Wait:
    in AciaStatus
    ani ACIA_SENDS
    jz Wait
    pop psw
    out AciaData
    ret
.endproc

;; Asks for the controller to be reset, by its switch.
;; Also: RSTSTR (HDTBL13)
ResetText:
    .byte "RESET CTL", RETURN, LINE_FEED | LAST_CHARACTER

;; Says that the system is being read.
;; Also: LODSTR (HDTBL13)
LoadingText:
    .byte "LOADING", RETURN, LINE_FEED | LAST_CHARACTER

;; Comes before a command's errors.
;; Also: LERSTR (HDTBL13)
ErrorText:
    .byte "LOAD ERROR", ':' | LAST_CHARACTER

.assert * = $FE00, "The PROMs are 512 bytes."
