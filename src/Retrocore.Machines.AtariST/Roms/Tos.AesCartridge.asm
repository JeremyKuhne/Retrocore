; retrocore: style=strict
;; TOS: THE PROGRAMS IN A CARTRIDGE
;;
;; The programs in a cartridge, <Application>. The Desktop shows them like the files of a disk, and the AES starts those
;; whose names end with `.ACC` as accessories.

;; Tells whether the cartridge has programs, and starts with the first one: sets <CartridgeProgram>.
;; Out: d0 = 1, or 0 when there are none
;; Uses: d1-d2, a0-a2
.proc FindCartridgePrograms
    link a6,#-4
    move.l #Cartridge,[CartridgeProgram]
    movea.l [CartridgeProgram],a0
    move.l [a0],d0
    cmp.l #CARTRIDGE_APPLICATIONS,d0
    bne HasNone
    move.l #Cartridge + 4,[CartridgeProgram]
    moveq #1,d0
    bra Return
    bra Return
    HasNone:
    clr.l [CartridgeProgram]
    clr.w d0
    Return:
    ReturnGem 0
.endproc

;; Goes to the next program of the cartridge.
;; In: a7 = the stack, with the return address, and a word: 1 to fill in <CartridgeMatch>, or 0
;; Out: d0 = the address of the program's <Application>, or 0 after the last one
;; Uses: d1-d2, a0-a2
.proc NextCartridgeProgram
    .enum Frame
        FILLS = 8
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    tst.l [CartridgeProgram]
    beq AtEnd
    tst.w [Frame::FILLS,a6]
    beq GoOn
    movea.l [CartridgeMatch],a5
    move.l a5,[a7]
    clr.w -[a7]
    move.w #42,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.b #1,[FileMatch::ATTRIBUTES,a5]
    move.w #21,[a7]
    move.l [CartridgeProgram],-[a7]

    ; The time, the date, the size and the name have the same order in both records.
    addi.l #Application::TIME,[a7]
    pea [FileMatch::TIME,a5]
    CallGem CopyBytesDown
    addq.l #8,a7
    GoOn:
    movea.l [CartridgeProgram],a4
    movea.l [CartridgeProgram],a0
    move.l [a0],[CartridgeProgram]
    move.l a4,d0
    bra Return
    AtEnd:
    clr.l d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Finds the first program of the cartridge, as `Fsfirst` does with a file.
;; In: a7 = the stack, with the return address and the address for the <FileMatch>
;; Out: d0 = 1, or 0 when there is none, with an error in <GemdosAnswer>
;; Uses: d1-d2, a0-a2
.proc FindFirstCartridge
    .enum Frame
        MATCH = 8
    .endenum
    link a6,#-4
    move.l [Frame::MATCH,a6],[CartridgeMatch]
    CallNear FindCartridgePrograms
    CallNearest FindNextCartridge
    ReturnGem 0
.endproc

;; Finds the next program of the cartridge, as `Fsnext` does with a file.
;; Out: d0 = 1, or 0 when there is none, with an error in <GemdosAnswer>
;; Uses: d1-d2, a0-a2
.proc FindNextCartridge
    link a6,#-4
    move.w #1,[a7]
    CallNear NextCartridgeProgram
    tst.l d0
    beq AtEnd
    moveq #1,d0
    bra Return
    bra Return
    AtEnd:
    move.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    clr.w d0
    Return:
    ReturnGem 0
.endproc

;; Starts the cartridge's accessories, `*.ACC`, as long as there is room for processes.
;; Out: d0 = how many it has started
;; Uses: d1-d2, a0-a2
.proc LoadCartridgeAccessories
    ; D7: the count.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    CallNear FindCartridgePrograms
    clr.w d7
    bra NextProgram
    TestName:
    pea [Application::NAME,a4]
    move.l #AccessoryPattern2,-[a7]
    CallGem FitsPattern
    addq.l #8,a7
    tst.w d0
    beq NextProgram
    CallGem MakeProcessMemory
    tst.w d0
    beq NoRoom
    addq.w #1,d7

    ; An empty process gets the address of the program in the cartridge.
    move.l #NoCommandLine2,[a7]
    move.w #PEXEC_BASE_PAGE,-[a7]
    move.l #NoProgram2,-[a7]
    CallGem RunProgramNow
    addq.l #6,a7
    movea.l d0,a5
    move.l [Application::START,a4],[BasePage::CODE,a5]
    move.l a5,[a7]
    pea [Application::NAME,a4]
    move.l #StartAccessory,-[a7]
    CallGem StartProcess
    addq.l #8,a7
    bra NextProgram
    NoRoom:
    bra Return
    NextProgram:
    clr.w [a7]
    CallNear NextCartridgeProgram
    movea.l d0,a4
    move.l a4,d0
    bne TestName
    Return:
    move.w d7,d0
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Runs a program of the cartridge until it ends. The name must be one that it has.
;; In: a7 = the stack, with the return address, the program's name, and the command line's address
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc RunCartridgeProgram
    .enum Frame
        NAME = 8
        COMMAND = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    CallNear FindCartridgePrograms
    bra NextProgram
    TestName:
    pea [Application::NAME,a4]
    move.l [Frame::NAME,a6],-[a7]
    CallGem IsSameText
    addq.l #8,a7
    tst.w d0
    bne RunIt
    NextProgram:
    clr.w [a7]
    CallNear NextCartridgeProgram
    movea.l d0,a4
    move.l a4,d0
    bne TestName
    RunIt:
    move.l [Frame::COMMAND,a6],[a7]
    move.w #PEXEC_BASE_PAGE,-[a7]
    move.l #NoProgram3,-[a7]
    CallGem RunProgramNow
    addq.l #6,a7
    movea.l d0,a5
    move.l [Application::START,a4],[BasePage::CODE,a5]
    move.l a5,[a7]
    move.w #PEXEC_RUN,-[a7]
    move.l #NoProgram4,-[a7]
    CallGem RunProgramNow
    addq.l #6,a7
    .if TOS_VERSION >= $200
    move.l [BasePage::ENVIRONMENT,a5],[a7]
    CallGem CallMfree
    .endif
    move.l a5,[a7]
    CallGem CallMfree, CallMfree2
    moveq #1,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

.if TOS_VERSION >= $200
;; Tells whether a program is one of the cartridge's, by its name.
;; In: a7 = the stack, with the return address, and the address of the program's path
;; Out: d0 = 1 when the cartridge has a program with this name, or else 0
;; Uses: d1-d2, a0-a2
.proc IsOnCartridge
    .enum Frame
        LOCALS = -$C
        PROGRAM = -8
        NAME = -4
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PATH,a6],[a7]
    CallGem FindNameInPath
    move.l d0,[Frame::NAME,a6]
    bsr.w FindCartridgePrograms
    bra NextProgram
    TestName:
    move.l [Frame::PROGRAM,a6],[a7]
    addi.l #Application::NAME,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq NextProgram
    moveq #1,d0
    bra Return
    NextProgram:
    clr.w [a7]
    bsr.w NextCartridgeProgram
    move.l d0,[Frame::PROGRAM,a6]
    bne TestName
    clr.w d0
    Return:
    unlk a6
    rts
.endproc
.endif
