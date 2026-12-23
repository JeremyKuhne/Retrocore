; retrocore: style=strict
;; PROCESSOR TECHNOLOGY SOL SOLOS ROM ($C000-$C7FF), VERSION 1.3, MARCH 27, 1977
;;
;; SOLOS is the Sol-20's and Sol-10's standard "personality module": the 2K ROM that makes the machine a computer
;; rather than a terminal. It is a small monitor. Its commands show and change memory, run programs, save them on
;; cassettes and load them back, and turn the Sol into a terminal; and its routines give programs a console and tape
;; files. Software Technology Corporation wrote it, and holds its copyright of 1977.
;;
;; Programs reach SOLOS through the entry points at the start of the ROM, <Start> to <CharacterInFrom>, which keep
;; their places in CUTER, the version for other S-100 computers. SOLOS passes $C000 to each program it runs, so the
;; program need not assume it.
;;
;; Characters go to and come from four "pseudo ports", numbers that stand for a driver rather than the hardware: 0 is
;; the display and keyboard, 1 the serial port, 2 the parallel port and 3 the user's own routine. The TERM and SET
;; commands choose the ones in use, <OutputPort> and <InputPort>. The display's driver, in SolosDisplay.asm, takes
;; control characters and escape sequences.
;;
;; A tape block is a header of 16 bytes (<TapeHeader>), then the data in runs of up to 256 bytes, each of these with a
;; checksum. SOLOS reads and writes a block whole, or a file of 256-byte blocks a byte at a time.
;;
;; The current names are the SDK's. Those of the listing in the Sol Systems Manual (docs/Bibliography.md, SOLSM78) and
;; of the SOLOS/CUTER User's Manual (SOLOSUM77) stay as historical names, but for the listing's CR, LF, ESC, BLANK and
;; SPACE, which are `ascii.inc`'s here, and CX (Control-X) and SOK (the display's scroll timer), which it never uses.
;;
;; Maintained by hand. SolosRomSourceTests check that it assembles byte-identically to the ROM.

.cpu I8080
.include <ascii.inc>

.include "SolosEquates.asm"

.org Rom

; The entry points for programs. Their addresses never move.

;; Starts SOLOS, as a reset does: the Sol's hardware has the first four fetches after a reset read this ROM, so the
;; processor, starting at address 0, runs this byte and the jump after it.
;;
;; The byte also tells a program which system runs it: it is 0 in SOLOS and $7F in CUTER.
;; Also: START (SOLSM78, SOLOSUM77)
.proc Start
    .assert * = $C000, "Start is the ROM's first byte."
    nop                             ; gives the start-up circuits a cycle to settle
    ; Falls into Restart.
.endproc

;; Starts SOLOS again: clears its variables and the screen and waits for a command.
;; Also: INIT (SOLSM78, SOLOSUM77)
.proc Restart
    .assert * = $C001, "Restart is a documented entry."
    jmp Commands::StartUp
.endproc

;; Ends a program and returns to SOLOS's commands, keeping its memory and settings.
;; Also: RETRN (SOLSM78, SOLOSUM77)
.proc ReturnToCommands
    .assert * = $C004, "ReturnToCommands is a documented entry."
    jmp Commands::NextCommand
.endproc

;; Opens a tape file to read or write a byte at a time. See <Files::Open>.
;; In: A = the file, which is also the recorder's number, 1 or 2, HL = the address of its <TapeHeader>
;; Out: carry = clear
;; Also: FOPEN (SOLSM78, SOLOSUM77)
.proc OpenFile
    .assert * = $C007, "OpenFile is a documented entry."
    jmp Files::Open
.endproc

;; Closes a tape file, first writing what is left of one being written.
;; In: A = the file, 1 or 2
;; Out: carry = set when the file is not open
;; Also: FCLOS (SOLSM78, SOLOSUM77)
.proc CloseFile
    .assert * = $C00A, "CloseFile is a documented entry."
    jmp Files::Close
.endproc

;; Reads the next byte of an open tape file.
;; In: A = the file, 1 or 2
;; Out: A = the byte, carry = set on an error or at the end of the file, negative = set with carry at the end
;; Also: RDBYT (SOLSM78, SOLOSUM77)
.proc ReadFileByte
    .assert * = $C00D, "ReadFileByte is a documented entry."
    jmp Files::ReadByte
.endproc

;; Writes the next byte of an open tape file.
;; In: A = the file, 1 or 2, B = the byte
;; Out: carry = set when the file is not open or is being read
;; Also: WRBYT (SOLSM78, SOLOSUM77)
.proc WriteFileByte
    .assert * = $C010, "WriteFileByte is a documented entry."
    jmp Files::WriteByte
.endproc

;; Finds a block on a tape by the name in a header, and reads it into memory.
;; In: A = the recorder's motor and the speed (<TAPE_1> or <TAPE_2>, plus <SLOW_TAPE> for 300 baud), HL = the address of
;;   a <TapeHeader> with the name, DE = where to put the data, or 0 for the address in the tape's header
;; Out: DE = the block's size, or as it was when no block was found, carry = set on an error or when MODE was pressed
;; Also: RDBLK (SOLSM78, SOLOSUM77)
.proc ReadTapeBlock
    .assert * = $C013, "ReadTapeBlock is a documented entry."
    jmp Tape::ReadBlock
.endproc

;; Writes a header and the memory it describes to a tape.
;; In: A = the recorder's motor and the speed, as in <ReadTapeBlock>, HL = the address of the <TapeHeader>
;; Out: carry = clear
;; Also: WRBLK (SOLSM78, SOLOSUM77)
.proc WriteTapeBlock
    .assert * = $C016, "WriteTapeBlock is a documented entry."
    jmp Tape::WriteBlock
.endproc

;; Prints a character on the pseudo port in use, <OutputPort>.
;;
;; B and C are kept too, but for the display's escape sequences 3 and 4, which return a value in them, as in
;; <Display::Print>. A user's routine must keep the registers itself.
;; In: B = the character
;; Keeps: D, E, H, L
;; Also: SOUT (SOLSM78, SOLOSUM77)
.proc CharacterOut
    .assert * = $C019, "CharacterOut is a documented entry."
    lda OutputPort
    ; Falls into CharacterOutTo.
.endproc

;; Prints a character on a pseudo port.
;;
;; B and C are kept as in <CharacterOut>.
;; In: A = the pseudo port, 0 to 3, B = the character
;; Keeps: D, E, H, L
;; Also: AOUT (SOLSM78, SOLOSUM77)
.proc CharacterOutTo
    .assert * = $C01C, "CharacterOutTo is a documented entry."
    jmp SelectOutput
.endproc

;; Takes a character from the pseudo port in use, <InputPort>, if one is waiting. A user's routine must keep
;; the registers itself.
;; Out: A = the character, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: SINP (SOLSM78, SOLOSUM77)
.proc CharacterIn
    .assert * = $C01F, "CharacterIn is a documented entry."
    lda InputPort
    ; Falls into CharacterInFrom.
.endproc

;; Takes a character from a pseudo port, if one is waiting: a program that wants to wait calls until zero is clear.
;;
;; A null that is waiting comes back as A = 0 with zero clear: the drivers go by the port's status, not by the
;; character.
;; In: A = the pseudo port, 0 to 3
;; Out: A = the character, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: AINP (SOLSM78, SOLOSUM77)
.proc CharacterInFrom
    .assert * = $C022, "CharacterInFrom is a documented entry."
    push h
    lxi h,InputDrivers
    ; Falls into SelectDriver.
.endproc

; The drivers for the pseudo ports, but for the display's.

;; Runs the driver a pseudo port stands for, with the caller's HL and return address.
;;
;; Only the low half of the table's address is added to, so each table lies within one page.
;; In: A = the pseudo port, of which bits 0 and 1 count, HL = the table of drivers, <InputDrivers> or <OutputDrivers>
;; Also: IOPRC (SOLSM78)
.proc SelectDriver
    ani PSEUDO_PORTS - 1
    rlc
    add l
    mov l,a
    jmp Commands::JumpThrough
.endproc

;; Takes the key waiting at the keyboard, if any: pseudo port 0's input.
;;
;; This is the pattern for every input driver, the user's included: return with zero set when nothing is waiting, else
;; with the character and zero clear.
;; Out: A = the key, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: KSTAT (SOLSM78)
.proc KeyboardIn
    in SystemStatus
    cma                             ; the ready bit is 0 when a key is waiting
    ani KEY_WAITING
    rz

    in KeyboardData
    ret
.endproc

    ; Fills the byte before $C038.
    .byte 0
.assert * = Rom + $38, "The second start is $38 bytes into the ROM."

;; Starts SOLOS from the ROM's byte $38, where the 8080's `rst $38` goes if the ROM answers at page 0. The listing says
;; only that the jump is part of the automatic start.
.proc RestartFromRst38
    jmp Restart
.endproc

;; Prints a character on a pseudo port.
;; In: A = the pseudo port, 0 to 3, B = the character
;; Keeps: D, E, H, L
;; Also: OUTPR (SOLSM78)
.proc SelectOutput
    push h
    lxi h,OutputDrivers
    jmp SelectDriver
.endproc

;; Takes the character waiting at the serial port, if any: pseudo port 1's input.
;; Out: A = the character, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: SSTAT (SOLSM78)
.proc SerialIn
    in SerialStatus
    ani SERIAL_RECEIVED
    rz

    in SerialData
    ret
.endproc

;; Sends a character to the serial port once it can take one: pseudo port 1's output.
;; In: B = the character
;; Keeps: B, C, D, E, H, L
;; Also: SDROT (SOLSM78)
.proc SerialOut
    in SerialStatus
    ral                             ; SERIAL_SEND_READY into carry
    jnc SerialOut

    mov a,b
    out SerialData
    ret
.endproc

.include "SolosDisplay.asm"
.include "SolosCommands.asm"
.include "SolosMemoryCommands.asm"
.include "SolosTapeCommands.asm"
.include "SolosSet.asm"
.include "SolosFiles.asm"
.include "SolosTape.asm"

    ; The ROM's last byte, after the end of the listing. Nothing reads it.
    .byte $FA
.assert * = Rom + $800, "The ROM is 2K."
