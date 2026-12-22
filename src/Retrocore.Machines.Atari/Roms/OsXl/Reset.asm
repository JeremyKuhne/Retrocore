;; RESET: POWER-UP, THE RESET KEY AND THE BOOTS ($C290-$C6A2)
;;
;; The warm start (<WARM_START>) and the cold start (<COLD_START>); the RESET key's entry, the 6502's reset, which tells
;; the two apart by PUPBT1-PUPBT3; the handler table copied into HATABS, the start-up's messages and the defaults of
;; page two's vectors; the memory test, which also turns the built-in BASIC on or off, except on the 1200XL; the
;; hardware's clearing; and the disk and cassette boots. With no BASIC, cartridge or booted program, DOSVEC leads to the
;; self-test, or the 1200XL's logo, where the 400 and 800 had the memo pad.
;;
;; The start-up takes the steps the OS User's Manual's section 7 lists, and its section 10 describes the boots; the XL
;; Addendum gives what the XL added.

; The start-up's constants.

RESET_LEFT_MARGIN = 2               ;; LMARGN's start-up value: the two leftmost columns are hidden on many televisions
RESET_RIGHT_MARGIN = 39             ;; RMARGN's start-up value, for a 38-character line
RESET_MEMLO = $0700                 ;; MEMLO's start-up value, the bottom of free memory before a boot moves it
RESET_MESSAGE_LENGTH = $FF          ;; the longest message the start-up prints; each ends sooner, at its end of line
LEFT_SLOT_RAM = $B0                 ;; a RAMSIZ at or above this: RAM reaches into the left slot, so no cartridge

; BOOTQ's bits.

BOOTQ_DISK = $01                    ;; a disk boot succeeded: SYSTEM RESET calls DOSINI
BOOTQ_CASSETTE = $02                ;; a cassette boot succeeded: SYSTEM RESET calls CASINI

; The boots.

BOOT_FIRST_SECTOR = 1               ;; the disk's first sector, where a boot starts
BOOT_UNIT = 1                       ;; the drive a boot reads, D1:
BOOT_BUFFER = CASBUF + 3            ;; $0400, where each boot sector or cassette record's data is read
BOOT_BLOCK_SIZE = 128               ;; the bytes in a boot sector or a cassette record
BOOT_HEADER_SIZE = 4                ;; the boot header's bytes copied to DFLAGS, DBSECT and BOOTAD
BOOT_DOSINI = BOOT_BUFFER + 4       ;; where the first block holds the booted program's DOSINI
BOOT_INIT_OFFSET = 6                ;; the offset from BOOTAD of the code that the boot calls once it has loaded
BOOT_SHORT_GAPS = $80               ;; FTYPE for short gaps between records, which a cassette boot reads

; The power-up flags. PUPBT1-PUPBT3 hold these once the start-up has set the machine up, so a reset that finds them
; there is the RESET key's, and any other is the power's.

POWER_UP_1 = $5C                    ;; PUPBT1's value after a start-up
POWER_UP_2 = $93                    ;; PUPBT2's value after a start-up
POWER_UP_3 = $25                    ;; PUPBT3's value after a start-up

RESET_DELAY_PASSES = $8C            ;; the reset's delay, in passes of 256 loops: 0.1 s for the power; not in rev. 10
RESET_KEPT_PAGE_3 = $ED             ;; the offset in page three from which a warm start keeps what is there
MEMORY_TEST_START = $2800           ;; the RAM test's first byte: the machine has at least 16K
CHECKSUM_CARTRIDGE_FIRST = $BFF0    ;; the first of the 256 bytes <CHECKSUM_CARTRIDGE> adds up

; The keyboard's auto-repeat, by the video standard: a key held for 0.8 s repeats 10 times a second.

KEY_REPEAT_NTSC = 6                 ;; KEYREP for 60 vertical blanks a second
KEY_DELAY_NTSC = $30                ;; KRPDEL for 60 vertical blanks a second
KEY_REPEAT_PAL = 5                  ;; KEYREP for 50 vertical blanks a second
KEY_DELAY_PAL = $28                 ;; KRPDEL for 50 vertical blanks a second
PAL_MASK = %00001110                ;; PAL's bits, all 0 on a PAL machine

; The hardware's set-up.

PORTB_START = $FF                   ;; PORTB: the OS ROM on, and BASIC, the self-test and the extra banks off
SKCTL_FAST_PADDLES = %00000100      ;; SKCTL's bit for a scan of the paddles in two lines, for the 1200XL's jumpers
SKCTL_START = $22                   ;; SKCTL: the keyboard's scan, and the serial port's sending mode
AUDC_START = $A0                    ;; AUDC3 and AUDC4: a pure tone at volume 0
AUDCTL_START = $28                  ;; AUDCTL: channel 3 clocked at 1.79 MHz and joined to channel 4
SELF_TEST_CHARACTERS = $E0          ;; the page of the standard character set, for the self-test

;; The warm start, WARMSV, which the RESET key reaches: starts the OS again, keeping the program in memory.
;;
;; It becomes a cold start when a cartridge has come, gone or changed since the start-up, or when the last start-up
;; didn't finish (COLDST). Otherwise WARMST = $FF tells the start-up, which <COLD_START_FLAG> shares, to keep the memory
;; and what was booted.
;; See: <COLD_START>, <WARMSV>, <CHECKSUM_CARTRIDGE>
WARM_START:
    sei
    lda TRIG3
    cmp GINTLK
    bne COLD_START                  ; a cartridge came or went
    ror A
    bcc WARM_START_CHECK            ; no cartridge
    jsr CHECKSUM_CARTRIDGE
    bne COLD_START                  ; another cartridge
WARM_START_CHECK:
    lda COLDST
    bne COLD_START                  ; the start-up never finished: start again from the top
    lda #$FF                        ; WARMST = $FF, a SYSTEM RESET
    bne COLD_START_FLAG             ; always

;; The 6502's reset, from the power and the RESET key: a warm start when PUPBT1-PUPBT3 are as the last start-up left
;; them, otherwise a cold start.
;; See: <CPU_VECTORS>, <WARM_START>, <COLD_START>
RESET:
    sei
.if OS_1200XL_FIRST = 0
    ldx #RESET_DELAY_PASSES
RESET_DELAY:
    dey
    bne RESET_DELAY
    dex
    bne RESET_DELAY
.endif
    lda PUPBT1                      ; the flags are there: the RESET key, not the power
    cmp #POWER_UP_1
    bne COLD_START
    lda PUPBT2
    cmp #POWER_UP_2
    bne COLD_START
    lda PUPBT3
    cmp #POWER_UP_3
    beq WARM_START

;; The cold start, COLDSV, as when the power comes on: tests and clears the memory, checks the ROM, and starts
;; everything afresh.
;;
;; The start-up tests and sizes the RAM; clears it and checks the ROM, or on a warm start clears only the OS's
;; variables; notes the state of BASIC, except on the 1200XL; sets the margins, the auto-repeat, the vectors, HATABS and
;; the OS's parts; goes to the self-test's memory test when the ROM or RAM is bad, on the 1200XL only with jumper J1;
;; and starts the cartridge or BASIC, boots the cassette or the disk, and runs what it found: the cartridge or BASIC
;; through CARTCS, or DOSVEC.
;;
;; The 1200XL's ROM test always fails at a power-up: PBCTL is still 0, as <CLEAR_HARDWARE> leaves it there, so PORTB is
;; the direction register and the self-test's ROM, which the first checksum covers, doesn't come in. Without J1 nothing
;; shows it.
;; See: <WARM_START>, <COLDSV>, <TEST_MEMORY>, <INIT_OS>, <DISK_BOOT>, <CASSETTE_BOOT>
COLD_START:
    lda #$00                        ; WARMST = 0, a power-up start
COLD_START_FLAG:
    sta WARMST
.if OS_1200XL = 0
    sei                             ; for a program's jump to COLDSV, which leaves IRQs on in the 1200XL's
.endif
    cld
    ldx #$FF
    txs
    jsr TEST_MEMORY
.if OS_1200XL
    jsr CLEAR_HARDWARE
.endif
.if (VERSION = VERSION_600XL) | OS_1200XL
    lda WARMST
    bne COLD_START_WARM_CLEAR
    lda #$01                        ; no fault found yet
    sta NGFLAG
.else
    lda #$01                        ; no fault found yet
    sta NGFLAG
    lda WARMST
    bne COLD_START_WARM_CLEAR
.endif

; Power-up: clear RAM from $0008 to the top that the memory test found.
    lda #$00
    ldy #WARMST                     ; from $0008: RAMLO and TRAMSZ below it are in use
    sta RAMLO
    sta RAMLO+1
COLD_START_CLEAR_RAM:
    lda #$FF                        ; test each byte with ones, then zeros
    sta (RAMLO),y
    cmp (RAMLO),y
    beq COLD_START_CLEAR_ZEROS
    lsr NGFLAG                      ; bad RAM: NGFLAG = 0
COLD_START_CLEAR_ZEROS:
    lda #$00
    sta (RAMLO),y
    cmp (RAMLO),y
    beq COLD_START_CLEAR_NEXT
    lsr NGFLAG
COLD_START_CLEAR_NEXT:
    iny
    bne COLD_START_CLEAR_RAM
    inc RAMLO+1
    ldx RAMLO+1
    cpx TRAMSZ
    bne COLD_START_CLEAR_RAM
    lda #<POWER_UP_DISPLAY          ; DOSVEC = the self-test, or the logo
    sta DOSVEC
    lda #>POWER_UP_DISPLAY
    sta DOSVEC+1
    lda PORTB                       ; the self-test's ROM in, for its checksum; not so on the 1200XL
    and #~PORTB_SELF_TEST_OFF & $FF
    sta PORTB
    jsr CHECKSUM_ROM_1
    bcs COLD_START_ROM_BAD
    jsr CHECKSUM_ROM_2
    bcc COLD_START_ROM_TESTED
COLD_START_ROM_BAD:
    lsr NGFLAG
COLD_START_ROM_TESTED:
    lda PORTB
    ora #PORTB_SELF_TEST_OFF
    sta PORTB
    lda #$FF
    sta COLDST                      ; set until the start-up finishes
    bne COLD_START_SET_UP           ; always

; SYSTEM RESET: clear pages two and three, then $0010-$007F.
COLD_START_WARM_CLEAR:
    ldx #$00
.if OS_1200XL_FIRST = 0
    lda DERRF                       ; the screen editor failed to open: give it back the application's memory
    beq COLD_START_WARM_CLEAR_PAGES
    stx a:APPMHI
    stx a:APPMHI+1
.endif
    txa
COLD_START_WARM_CLEAR_PAGES:
    sta VDSLST,x
    cpx #RESET_KEPT_PAGE_3
    bcs COLD_START_WARM_CLEAR_NEXT
    sta DDEVIC,x
COLD_START_WARM_CLEAR_NEXT:
    dex
    bne COLD_START_WARM_CLEAR_PAGES
    ldx #POKMSK                     ; keeps CASINI, BOOTQ, DOSVEC, DOSINI and APPMHI below it
COLD_START_WARM_CLEAR_ZERO_PAGE:
    sta LNFLG,x
    inx
    bpl COLD_START_WARM_CLEAR_ZERO_PAGE

COLD_START_SET_UP:
.if OS_1200XL = 0
    ldx #$00
    lda PORTB
    and #PORTB_BASIC_OFF
    beq COLD_START_BASIC_FLAG
    inx
COLD_START_BASIC_FLAG:
    stx BASICF                      ; 0 with BASIC on, 1 with it off, for the next warm start
.endif
    lda #POWER_UP_1
    sta PUPBT1
    lda #POWER_UP_2
    sta PUPBT2
    lda #POWER_UP_3
    sta PUPBT3
    lda #RESET_LEFT_MARGIN
    sta LMARGN
    lda #RESET_RIGHT_MARGIN
    sta RMARGN
    lda PAL
    and #PAL_MASK
    bne COLD_START_NTSC
    lda #KEY_REPEAT_PAL
    ldx #$01                        ; PALNTS = 1 for PAL
    ldy #KEY_DELAY_PAL
    bne COLD_START_KEY_TIMES        ; always
COLD_START_NTSC:
    lda #KEY_REPEAT_NTSC
    ldx #$00                        ; PALNTS = 0 for NTSC
    ldy #KEY_DELAY_NTSC
COLD_START_KEY_TIMES:
    sta KEYREP
    stx PALNTS
    sty KRPDEL
    ldx #VVBLKD + 1 - VDSLST        ; the interrupt vectors, VDSLST to VVBLKD
COLD_START_VECTORS:
    lda DEFAULT_INTERRUPT_VECTORS,x
    sta VDSLST,x
    dex
    bpl COLD_START_VECTORS
.if OS_1200XL
    jsr INIT_OS
.endif
    ldx #BOOT_ERROR_MESSAGE - DEFAULT_HANDLERS - 1
COLD_START_HANDLERS:
    lda DEFAULT_HANDLERS,x
    sta HATABS,x
    dex
    bpl COLD_START_HANDLERS
.if OS_1200XL
    lda SSKCTL                      ; read the jumpers, which are on paddles 4 to 7's lines, by a fast scan
    ora #SKCTL_FAST_PADDLES
    sta SKCTL
    sta WSYNC                       ; the scan takes two lines
    sta WSYNC
    sta WSYNC
    ldx #POT7 - POT4
COLD_START_JUMPERS:
    lda POT4,x
    asl A                           ; carry = 1 with the line open, which counts to 228: no jumper
    rol JMPERS
    dex
    bpl COLD_START_JUMPERS
    lda SSKCTL
    sta SKCTL
    cli
    lda JMPERS
    ror A
    bcs COLD_START_CARTRIDGE        ; no jumper J1: no self-test, whatever the faults
.else
    jsr INIT_OS
    cli
.endif
    lda NGFLAG
    bne COLD_START_CARTRIDGE        ; the ROM and RAM are good
    lda PORTB                       ; a fault: to the self-test's memory test, which shows it
    and #~PORTB_SELF_TEST_OFF & $FF
    sta PORTB
    lda #DISPLAY_CHACTL
    sta CHACT
    lda #SELF_TEST_CHARACTERS
    sta CHBAS
    jmp SELF_TEST_MEMORY_ENTRY
COLD_START_CARTRIDGE:
    ldx #$00
    stx TRAMSZ                      ; no cartridge yet
.if OS_1200XL
    lda TRIG3
    ror A
    bcc COLD_START_OPEN_EDITOR      ; no cartridge
.endif
COLD_START_LEFT_CART:
    ldx RAMSIZ
    cpx #LEFT_SLOT_RAM
    bcs COLD_START_OPEN_EDITOR
    ldx CART
    bne COLD_START_OPEN_EDITOR
    inc TRAMSZ
    jsr CHECKSUM_CARTRIDGE          ; for the next warm start to compare
    jsr INIT_LEFT_CART

COLD_START_OPEN_EDITOR:
    lda #COPN
    ldx #$00                        ; IOCB 0
    sta ICCOM,x
    lda #<EDITOR_NAME
    sta ICBAL,x
    lda #>EDITOR_NAME
    sta ICBAH,x
    lda #OREAD | OWRIT
    sta ICAX1,x
    jsr CIOV
    bpl COLD_START_DELAY
    jmp RESET                       ; the editor would not open: start again
COLD_START_DELAY:
    inx                             ; Y = 1, the status: 127 times 256 loops, a few frames, for a vertical blank
    bne COLD_START_DELAY
    iny
    bpl COLD_START_DELAY
    jsr CASSETTE_BOOT
    lda TRAMSZ
    beq COLD_START_DISK_BOOT        ; no cartridge: boot the disk
    lda CARTFG
    ror A                           ; carry = CART_BOOT_DISK
    bcc COLD_START_FINISHED
COLD_START_DISK_BOOT:
    jsr DISK_BOOT
    jsr HANDLER_INITIALIZE
COLD_START_FINISHED:
    lda #$00
    sta COLDST                      ; the start-up finished
    lda TRAMSZ
    beq COLD_START_DOS
    lda CARTFG
    and #CART_RUN
    beq COLD_START_DOS
    jmp (CARTCS)
COLD_START_DOS:
    jmp (DOSVEC)
INIT_LEFT_CART:
    jmp (CARTAD)

; Unused: a routine that returns with carry clear, as if there were no right cartridge.
    clc
    rts

;; A handler's entry in <DEFAULT_HANDLERS>: its device letter and its table of vectors.
;; Parameters:
;;   letter = the device's name, such as 'E'
;;   table = the handler's table of vectors
.macro DEFAULT_HANDLER letter, table
    .byte letter
    .word table
.endmacro

;; The handler table that start-up copies to <HATABS>: the printer, the cassette, the screen editor, the display
;; and the keyboard.
;;
;; HATABS is cleared first, so the zero after these entries ends the table until DOS adds its own.
;; See: <COLD_START>, <HATABS>
DEFAULT_HANDLERS:
    DEFAULT_HANDLER 'P', PRINTV
    DEFAULT_HANDLER 'C', CASETV
    DEFAULT_HANDLER 'E', EDITRV
    DEFAULT_HANDLER 'S', SCRENV
    DEFAULT_HANDLER 'K', KEYBDV

;; The message a failed boot prints.
BOOT_ERROR_MESSAGE:
    .byte "BOOT ERROR", EOL

;; The screen editor's name, for the start-up's open of IOCB 0.
EDITOR_NAME:
    .byte "E:", EOL

;; The defaults of page two's interrupt vectors and system timers, VDSLST-VVBLKD, which the start-up code copies there.
;;
;; The handlers that do nothing return at once: the display list interrupt's with an RTI, the IRQ sources' with a PLA
;; and an RTI, since the IRQ handler pushed A before dispatching. The timers start stopped, at zero.
;; See: <VDSLST>, <VVBLKD>
DEFAULT_INTERRUPT_VECTORS:
    .word IGNORE_NMI                ; VDSLST: none, an RTI
    .word IGNORE_IRQ                ; VPRCED: none
    .word IGNORE_IRQ                ; VINTER: none
    .word IGNORE_IRQ                ; VBREAK: none
    .word KEYBOARD_IRQ              ; VKEYBD: the keyboard
    .word SIO_INPUT_READY           ; VSERIN: SIO's serial input
    .word SIO_OUTPUT_NEEDED         ; VSEROR: SIO's serial output
    .word SIO_OUTPUT_FINISHED       ; VSEROC: SIO's serial output finished
    .word IGNORE_IRQ                ; VTIMR1: none
    .word IGNORE_IRQ                ; VTIMR2: none
    .word IGNORE_IRQ                ; VTIMR4: none
    .word IRQ_HANDLER               ; VIMIRQ: the IRQ handler
    .word 0, 0, 0, 0, 0             ; CDTMV1-CDTMV5: stopped
    .word SYSTEM_VBLANK             ; VVBLKI: the first stage, as SYSVBV
    .word EXIT_VBLANK               ; VVBLKD: the exit
    .assert * - DEFAULT_INTERRUPT_VECTORS = VVBLKD + 2 - VDSLST, "The defaults cover VDSLST-VVBLKD."

;; Starts a diagnostic cartridge, or clears the hardware and turns the built-in BASIC on or off, neither on the 1200XL,
;; and finds the size of the RAM.
;;
;; At power-up BASIC goes on unless OPTION is held; on a warm start it stays as BASICF has it. The test looks at one
;; byte in every page from $2800 up, stopping at the first that doesn't hold what is written to it, and puts each byte
;; back, so a warm start loses nothing.
;; Out: TRAMSZ = the top of RAM, in pages
;; Uses: A, X, Y, RAMLO
;; See: <COLD_START>, <CLEAR_HARDWARE>
TEST_MEMORY:
    lda TRIG3
    ror A
    bcc TEST_MEMORY_BASIC           ; no cartridge
    lda CART
    bne TEST_MEMORY_BASIC           ; no cartridge's ROM there
    lda CARTFG
    bpl TEST_MEMORY_BASIC           ; not a diagnostic cartridge
    jmp (CARTAD)
TEST_MEMORY_BASIC:
.if OS_1200XL = 0
    jsr CLEAR_HARDWARE
    lda PORTB                       ; BASIC off
    ora #PORTB_BASIC_OFF
    sta PORTB
    lda WARMST
    beq TEST_MEMORY_OPTION
    lda BASICF
    bne TEST_MEMORY_SIZE            ; it was off
    beq TEST_MEMORY_BASIC_ON        ; always
TEST_MEMORY_OPTION:
    lda CONSOL
    and #CONSOL_OPTION
    beq TEST_MEMORY_SIZE            ; OPTION is held: leave it off
TEST_MEMORY_BASIC_ON:
    lda PORTB
    and #~PORTB_BASIC_OFF & $FF
    sta PORTB
.endif
TEST_MEMORY_SIZE:
    lda #<MEMORY_TEST_START
    tay
    sta RAMLO+1
    lda #>MEMORY_TEST_START
    sta TRAMSZ
TEST_MEMORY_LOOP:
    lda (RAMLO+1),y
    eor #$FF
    sta (RAMLO+1),y
    cmp (RAMLO+1),y
    bne TEST_MEMORY_DONE            ; not RAM
    eor #$FF
    sta (RAMLO+1),y
    cmp (RAMLO+1),y
    bne TEST_MEMORY_DONE
    inc TRAMSZ
    bne TEST_MEMORY_LOOP
TEST_MEMORY_DONE:
    rts

;; Tells whether the cartridge's end is as it was, so that a warm start does not run a cartridge it has not started.
;; Out: CARTCK = the sum of $BFF0-$C0EF, whose first 16 bytes are the cartridge's; zero = set if CARTCK was that
;;   already
;; Uses: A, X
CHECKSUM_CARTRIDGE:
    lda #$00
    tax
    clc
CHECKSUM_CARTRIDGE_LOOP:
    adc CHECKSUM_CARTRIDGE_FIRST,x
    inx
    bne CHECKSUM_CARTRIDGE_LOOP
    cmp CARTCK
    sta CARTCK
    rts

;; Clears the custom chips' registers and sets up the PIA and POKEY; on the 1200XL <INIT_INTERRUPTS> sets up the PIA.
;;
;; Every register of GTIA, POKEY and ANTIC gets 0, and so does every address in the PIA's page but $D301, PORTB, whose
;; bits hold the memory map. Port A becomes an input for the joysticks, and port B an output, with every bit 1. The
;; cassette's motor is off and the serial bus's command line high. On the 1200XL the PIA gets 0 throughout, which makes
;; both ports inputs.
;; Uses: A, X
;; Keeps: Y
CLEAR_HARDWARE:
    lda #$00
    tax
    sta PBCTL
CLEAR_HARDWARE_LOOP:
    sta HPOSP0,x
    sta DMACTL,x
    sta AUDF1,x
.if OS_1200XL = 0
    cpx #PORTB - PORTA
    beq CLEAR_HARDWARE_NEXT
.endif
    sta PORTA,x
CLEAR_HARDWARE_NEXT:
    inx
    bne CLEAR_HARDWARE_LOOP
.if OS_1200XL = 0
    PIA_SET_UP
    lda PORTB                       ; reading the ports clears their interrupts
    lda PORTA
.endif
    lda #SKCTL_START
    sta SKCTL
    lda #AUDC_START
    sta AUDC3
    sta AUDC4
    lda #AUDCTL_START
    sta AUDCTL
    lda #$FF
    sta SEROUT
    rts

;; Sets the OS's variables, starts the handlers, CIO, SIO, the interrupts and, except on the 1200XL, the parallel bus's
;; devices, and notes START held for a cassette boot.
;;
;; BRKKEY becomes $FF (BREAK not pressed), BRKKY points at the BREAK key's handler, RAMSIZ and MEMTOP at the top of RAM,
;; and MEMLO at $0700. Each handler starts through the JMP at the end of its table of vectors: the screen editor, the
;; display, the keyboard, the printer and the cassette.
;; Out: CKEY = 1 when START is held, otherwise 0
;; Uses: A, X, Y
;; See: <COLD_START>, <CIOINV>, <SIOINV>, <INTINV>, <DISKIV>, `PARALLEL_INIT`
INIT_OS:
    dec BRKKEY                      ; 0 after the clearing, so $FF
    lda #<BREAK_KEY_HANDLER
    sta BRKKY
    lda #>BREAK_KEY_HANDLER
    sta BRKKY+1
    lda TRAMSZ
    sta RAMSIZ
    sta MEMTOP+1
    lda #$00
    sta MEMTOP
    lda #<RESET_MEMLO
    sta MEMLO
    lda #>RESET_MEMLO
    sta MEMLO+1
    jsr EDITRV+HANDLER_INIT         ; each handler's initialization, the JMP at the end of its vectors
    jsr SCRENV+HANDLER_INIT
    jsr KEYBDV+HANDLER_INIT
    jsr PRINTV+HANDLER_INIT
    jsr CASETV+HANDLER_INIT
    jsr CIOINV
    jsr SIOINV
    jsr INTINV
    jsr DISKIV
.if OS_1200XL = 0
    lda #<PARALLEL_IRQ
    sta VPIRQ
    lda #>PARALLEL_IRQ
    sta VPIRQ+1
    jsr PARALLEL_INIT_ENTRY
.endif
    lda CONSOL
    and #CONSOL_START
    eor #CONSOL_START
    sta CKEY
INIT_OS_DONE:
    rts

;; Boots the disk at power-up, or calls the disk-booted program's initialization after SYSTEM RESET.
;;
;; When drive 1 answers a status command, the boot reads sector 1 into $0400 and goes on in <BOOT_LOAD>. An error
;; reading sector 1, or from the initialization, prints "BOOT ERROR" and starts again from sector 1; one reading a
;; later sector prints it and reads that sector again, for as long as it fails. After SYSTEM RESET, it calls DOSINI
;; if a disk boot succeeded.
;; Uses: A, X, Y
;; See: <BOOT_LOAD>, <BOOTQ>, <DOSINI>
DISK_BOOT:
    lda WARMST
    beq DISK_BOOT_COLD
    lda BOOTQ
    and #BOOTQ_DISK
    beq DISK_BOOT_DONE
    jmp CALL_DOSINI
DISK_BOOT_COLD:
    lda #BOOT_UNIT
    sta DUNIT
    lda #DISK_STATUS
    sta DCOMND
    jsr DSKINV
    bmi DISK_BOOT_DONE              ; no disk in drive 1
DISK_BOOT_START:
    lda #>BOOT_FIRST_SECTOR
    sta DAUX2
    lda #<BOOT_FIRST_SECTOR
    sta DAUX1
    lda #<BOOT_BUFFER
    sta DBUFLO
    lda #>BOOT_BUFFER
    sta DBUFHI

;; Loads a boot from the disk or the cassette, block by block, and starts it.
;;
;; The first block's header gives the boot's flags (DFLAGS), its number of blocks (DBSECT), where it loads (BOOTAD)
;; and its initialization (DOSINI). Each 128-byte block is copied from $0400 to its place; a cassette boot then reads
;; the end of the file. The boot's code at BOOTAD+6 is called, and returns carry set on failure; then DOSINI is
;; called, and BOOTQ gets bit 0.
;;
;; On a disk, a failed read is tried again and a failed initialization restarts the boot. On the cassette, a
;; failure prints "BOOT ERROR" and returns (printing it twice when a block after the first fails).
;; Out: BOOTQ = incremented on success
;; Uses: A, X, Y, RAMLO
;; See: <DISK_BOOT>, <CASSETTE_BOOT>, <DFLAGS>, <DBSECT>, <BOOTAD>, <DOSINI>
BOOT_LOAD:
    jsr READ_BOOT_BLOCK
    bpl BOOT_LOAD_HEADER
BOOT_LOAD_FAILED:
    jsr SHOW_BOOT_ERROR
    lda CASSBT
    beq DISK_BOOT_START             ; a disk: start again
DISK_BOOT_DONE:
    rts
BOOT_LOAD_HEADER:
    ldx #BOOT_HEADER_SIZE - 1
BOOT_LOAD_HEADER_LOOP:
    lda BOOT_BUFFER,x
    sta DFLAGS,x
    dex
    bpl BOOT_LOAD_HEADER_LOOP
    lda BOOTAD
    sta RAMLO
    lda BOOTAD+1
    sta RAMLO+1
    lda BOOT_DOSINI
    sta DOSINI
    lda BOOT_DOSINI+1
    sta DOSINI+1
BOOT_LOAD_BLOCK:
    ldy #BOOT_BLOCK_SIZE - 1
BOOT_LOAD_COPY:
    lda BOOT_BUFFER,y
    sta (RAMLO),y
    dey
    bpl BOOT_LOAD_COPY
    clc
    lda RAMLO
    adc #BOOT_BLOCK_SIZE
    sta RAMLO
    lda RAMLO+1
    adc #$00
    sta RAMLO+1
    dec DBSECT
    beq BOOT_LOAD_LAST
    inc DAUX1                       ; the next sector
BOOT_LOAD_NEXT:
    jsr READ_BOOT_BLOCK
    bpl BOOT_LOAD_BLOCK
    jsr SHOW_BOOT_ERROR
    lda CASSBT
    bne BOOT_LOAD_FAILED            ; the cassette: prints the error again and gives up
    beq BOOT_LOAD_NEXT              ; a disk: read the sector again
BOOT_LOAD_LAST:
    lda CASSBT
    beq BOOT_LOAD_INIT
    jsr READ_BOOT_BLOCK             ; the cassette's end of file, unchecked
BOOT_LOAD_INIT:
    jsr CALL_BOOT_INIT
    bcs BOOT_LOAD_FAILED
    jsr CALL_DOSINI
    inc BOOTQ                       ; bit 0, from 0 at power-up
    rts

;; Calls the boot's own code, 6 bytes into what it loaded, which returns carry set when the boot failed.
;; Out: carry = set when the boot failed
;; Uses: RAMLO
;; See: <BOOTAD>
CALL_BOOT_INIT:
    clc
    lda BOOTAD
    adc #BOOT_INIT_OFFSET
    sta RAMLO
    lda BOOTAD+1
    adc #$00
    sta RAMLO+1
    jmp (RAMLO)

;; Calls the disk-booted program's initialization through DOSINI.
;; See: <DOSINI>
CALL_DOSINI:
    jmp (DOSINI)

;; Prints "BOOT ERROR" on the screen editor.
;; Out: Y = the status
;; Uses: A, X
;; See: <SHOW_MESSAGE>
SHOW_BOOT_ERROR:
    ldx #<BOOT_ERROR_MESSAGE
    ldy #>BOOT_ERROR_MESSAGE

;; Prints a message, ending with an end of line, through IOCB 0, the screen editor.
;; In: X = the message's address, low byte, Y = its high byte
;; Out: Y = the status, negative = an error
;; Uses: A, X
;; See: <CIOV>
SHOW_MESSAGE:
    txa
    ldx #$00                        ; IOCB 0
    sta ICBAL,x
    tya
    sta ICBAH,x
    lda #CPTXTR
    sta ICCOM,x
    lda #RESET_MESSAGE_LENGTH
    sta ICBLL,x
    jmp CIOV

;; Reads a boot's next block into $0400: a cassette record when CASSBT is set, and otherwise sector DAUX1 from
;; drive 1.
;; Out: Y = the status, negative = an error
;; Uses: A, X
;; See: <RBLOKV>, <DSKINV>
READ_BOOT_BLOCK:
    lda CASSBT
    beq READ_BOOT_BLOCK_DISK
    jmp RBLOKV
READ_BOOT_BLOCK_DISK:
    lda #DISK_READ
    sta DCOMND
    lda #BOOT_UNIT
    sta DUNIT
    jmp DSKINV

;; Boots the cassette at power-up when START was held, or calls the cassette-booted program's initialization after
;; SYSTEM RESET.
;;
;; The boot opens the cassette for reading with short gaps between records and loads through <BOOT_LOAD>. Then,
;; whether or not it succeeded, BOOTQ's bit 0 moves to bit 1 and DOSINI is copied to CASINI; a failure leaves BOOTQ 0.
;; Uses: A, X, Y
;; See: <BOOT_LOAD>, <CKEY>, <CASINI>, <BOOTQ>
CASSETTE_BOOT:
    lda WARMST
    beq CASSETTE_BOOT_COLD
    lda BOOTQ
    and #BOOTQ_CASSETTE
    beq CASSETTE_BOOT_DONE
    jmp CALL_CASINI
CASSETTE_BOOT_COLD:
    lda CKEY
    beq CASSETTE_BOOT_EXIT
    lda #BOOT_SHORT_GAPS
    sta FTYPE
    inc CASSBT
    jsr CSOPIV
    jsr BOOT_LOAD
    lda #$00
    sta CASSBT
    sta CKEY
    asl BOOTQ                       ; BOOTQ_DISK becomes BOOTQ_CASSETTE
    lda DOSINI
    sta CASINI
    lda DOSINI+1
    sta CASINI+1
CASSETTE_BOOT_EXIT:
CASSETTE_BOOT_DONE:
    rts

;; Calls the cassette-booted program's initialization through CASINI.
;; See: <CASINI>
CALL_CASINI:
    jmp (CASINI)

.if OS_1200XL & (OS_1200XL_FIRST = 0)
    .res 17, $00                    ; unused
.endif
