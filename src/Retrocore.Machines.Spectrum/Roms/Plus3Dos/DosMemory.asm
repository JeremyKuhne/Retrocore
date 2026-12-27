; retrocore: style=strict

;; How +3DOS starts, its version, and the copying of bytes between pages.

;; Sets +3DOS up: no files, the cache, drive M, and drives A and B if there is a disk interface.
;;
;; With an interface, the first 8 of the 128 buffers in pages 1, 3, 4 and 6 are the cache, and drive M has the others.
;; Without one, it has them all.
;; Out: carry = set
.proc InitializeDos
    ; Everything is 0.
    LD HL,WindowCopy
    LD DE,WindowCopy+1
    LD BC,DOS_VARIABLES_SIZE-1
    LD [HL],0
    LDIR
    CALL TestInterface
    LD HL,128                           ; drive M from buffer 0 on; no cache
    LD D,H
    LD E,H
    JR NC,HaveSizes
    CALL InitializeDriver
    CALL InitializeDrives
    LD HL,8<<8|120
    LD DE,8
    HaveSizes:
    PUSH DE
    CALL InitializeDriveM
    POP DE
    CALL InitializeCache
    JP FindFirstDrive
.endproc

;; Gives the version of +3DOS.
;; Out: D = the issue, E = the version
.proc GetVersion
    XOR A
    LD B,A
    LD C,A
    LD DE,1<<8                          ; 1.0
    LD HL,$0069                         ; not in the manual
    SCF
    RET
.endproc

;; Gives the buffers of the cache and of drive M, of the 128 in pages 1, 3, 4 and 6.
;; Out: D = the cache's first buffer, E = how many it has, H = drive M's first buffer, L = how many it has
.proc GetMemoryUse
    CALL GetDriveMSize
    JP GetCacheSize
.endproc

;; Sets the buffers of the cache and of drive M. If M's change, its files are gone.
;; In: D = the cache's first buffer, E = how many it has, H = drive M's first buffer, L = how many it has
;; Out: carry = set if it worked, A = the error if it didn't
;; Errors: <DosError::DRIVE_IN_USE>, or a disk's error
.proc SetMemoryUse
    PUSH DE
    EX DE,HL
    CALL GetDriveMSize
    OR A
    SBC HL,DE
    EX DE,HL
    SCF                                 ; drive M stays if its buffers are the same
    CALL NZ,SetDriveMSize
    POP DE
    RET NC
    EX DE,HL
    CALL GetCacheSize
    EX DE,HL
    OR A
    SBC HL,DE
    ADD HL,DE
    SCF
    CALL NZ,ChangeCache
    RET
.endproc

;; Copies bytes with a page at $C000.
;; In: A = the page, HL = the source, DE = the target, BC = how many, or 0 for none
;; Out: HL, DE = the places after them, BC = 0
;; Keeps: IX
.proc CopyFromPage
    INC C
    DEC C
    JR NZ,Copy
    TestLength:
    INC B
    DEC B
    RET Z
    Copy:
    CALL SelectPage
    LDIR                                ; and the old page comes back
.endproc

;; Puts a page of the RAM at $C000.
;; In: A = the page
;; Out: A = the page that was there
;; Keeps: BC, DE, HL, IX
.proc SelectPage
    PUSH HL
    PUSH BC
    LD B,A
    LD HL,BankSwitch
    LD A,[HL]
    AND BANK_PAGE
    PUSH AF
    CP B
    JR Z,Done
    LD A,[HL]
    AND ~BANK_PAGE & $FF
    OR B
    LD B,A
    LD A,R                              ; parity = set if interrupts are on
    LD A,B
    LD BC,BankPort
    DI
    LD [HL],A
    OUT [C],A
    JP PO,Done
    EI
    Done:
    POP AF
    POP BC
    POP HL
    RET
.endproc

;; Gives where one of the 128 buffers in pages 1, 3, 4 and 6 is.
;; In: A = its number
;; Out: HL = its address, A = its page
;; Keeps: BC, DE, IX
.proc GetBufferAddress
    ADD A,A
    LD L,A
    OR $C0                              ; the low five bits, times <SECTOR_SIZE>, from $C000 on
    LD H,A
    LD A,L
    LD L,0
    RLCA
    RLCA
    RLCA
    AND %110                            ; the two bits above them, times 2
    CP 4
    RET NC                              ; 4 and 6
    INC A                               ; 1 and 3
    RET
.endproc

;; Copies bytes from one page to another. What is in both pages' $C000 to $FFFF goes through <Window>, with interrupts
;; off.
;; In: C = the page for the source, HL = the source, B = the page for the target, DE = the target, IX = how many
;; Out: HL, DE = the places after them
.proc CopyBetweenPages
    ; The same page?
    LD A,C
    CP B
    JR NZ,TwoPages
    PUSH IX
    POP BC
    JP CopyFromPage

    ; The part whose source is below $C000 needs only the target's page, and the other way round.
    TwoPages:
    PUSH BC
    CALL GetLowPart
    CALL CopyFromPage
    POP BC
    PUSH BC
    LD A,B
    EX DE,HL
    CALL GetLowPart
    EX DE,HL
    CALL CopyFromPage

    ; The rest goes through the window.
    PUSH IX
    POP BC
    LD A,B
    OR C
    POP BC
    RET Z
    LD A,R                              ; parity = set if interrupts are on
    DI
    PUSH AF
    OR A                                ; what is in the window is kept
    CALL SwapWindow
    CALL CopyThroughWindow
    SCF                                 ; and comes back
    CALL SwapWindow
    POP AF
    RET PO
    EI
    RET
.endproc

;; Keeps what is in <Window>, or brings it back.
;; In: carry = set to bring it back
;; Keeps: A, BC, DE, HL, IX, carry, zero
.proc SwapWindow
    PUSH HL
    PUSH DE
    PUSH BC
    LD BC,WINDOW_SIZE
    LD DE,WindowCopy
    LD HL,Window
    JR NC,Copy
    EX DE,HL
    Copy:
    LDIR
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Copies bytes from one page to another, <WINDOW_SIZE> at a time.
;; In: C = the page for the source, HL = the source, B = the page for the target, DE = the target, IX = how many
;; Out: HL, DE = the places after them, IX = 0
.proc CopyThroughWindow
    PUSH IX
    EX [SP],HL
    LD A,H
    OR A
    JR NZ,WholeWindow
    LD A,L
    CP WINDOW_SIZE
    JR C,HaveLength
    WholeWindow:
    LD A,WINDOW_SIZE
    HaveLength:
    PUSH BC
    LD C,A
    LD B,0
    OR A
    SBC HL,BC
    POP BC
    EX [SP],HL
    POP IX
    OR A
    RET Z

    ; Into the window.
    PUSH DE
    PUSH BC
    PUSH AF
    LD B,A
    LD A,C
    LD C,B                              ; BC = the length
    LD B,0
    LD DE,Window
    CALL CopyFromPage
    POP AF
    POP BC
    POP DE
    PUSH HL                             ; HL = the place in the source
    PUSH BC

    ; Out of it.
    LD C,A
    LD A,B
    LD B,0
    LD HL,Window
    CALL CopyFromPage
    POP BC
    POP HL
    JR CopyThroughWindow
.endproc

;; Works out how many of the bytes are below $C000. A stays as it is.
;; In: DE = the first address, IX = how many
;; Out: BC = those below $C000, IX = the others
;; Keeps: DE, HL
.proc GetLowPart
    PUSH HL
    LD BC,0
    LD HL,PAGED_MEMORY
    OR A
    SBC HL,DE
    JR C,Done
    JR Z,Done
    PUSH IX
    POP BC
    OR A
    SBC HL,BC
    ADD HL,BC
    JR NC,HavePart                      ; all of them are
    LD B,H
    LD C,L
    HavePart:
    PUSH IX
    POP HL
    OR A
    SBC HL,BC
    PUSH HL
    POP IX
    Done:
    POP HL
    RET
.endproc
