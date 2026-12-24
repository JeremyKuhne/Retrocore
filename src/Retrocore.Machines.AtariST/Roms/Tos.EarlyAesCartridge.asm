; retrocore: style=strict
;; TOS 1.00 AND 1.02: PROGRAMS IN A CARTRIDGE
;;
;; How the AES finds the programs of a cartridge, starts its accessories, and puts its icon on the desktop.
;; Tos.AesCartridge.asm has the later versions'. Tos.asm describes the system as a whole.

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

;; Is to put the icon of a cartridge's program on the desktop. Only TOS 1.00 does something: it makes an <InstalledItem>
;; with the program's name, icon 3 and the place 0, 0. A fault: the address of the program's setup routine is cleared
;; before it is tested, so the flags are always the same. In TOS 1.02 nothing calls this.
;; In: a7 = the stack, with the return address and the address of the cartridge's <Application>
;; Uses: d0-d2, a0-a2
.proc LoadCartridgeAccessory
    .enum Frame
        PROGRAM = 8
    .endenum
    link a6,#0
    .if TOS_VERSION < $102
    movem.l d7/a4-a5,-[a7]
    .else
    movem.l d6-d7/a4-a5,-[a7]
    .endif
    movea.l [Frame::PROGRAM,a6],a5
    .if TOS_VERSION < $102
    move.w #1,[a7]
    CallGem TakeItemRecord
    movea.l d0,a4
    lea [Application::NAME,a5],a0
    move.l a0,[InstalledItem::NAME,a4]
    move.w #$10,[InstalledItem::FLAGS,a4]
    move.l [Application::INITIALIZE,a5],d0
    clr.l d0
    beq TestIfMissing
    ori.w #8,[InstalledItem::FLAGS,a4]
    TestIfMissing:
    move.l [Application::INITIALIZE,a5],d0
    clr.l d0
    bne HasFlags
    ori.w #3,[InstalledItem::FLAGS,a4]
    HasFlags:
    clr.w [InstalledItem::KIND,a4]
    move.w #3,[InstalledItem::ICON,a4]
    move.w #$FF,[InstalledItem::DOCUMENT_ICON,a4]
    clr.w [InstalledItem::X,a4]
    clr.w [InstalledItem::Y,a4]
    clr.w [InstalledItem::LETTER,a4]
    clr.l [InstalledItem::DOCUMENT,a4]
    ReturnGem SAVED_A4 | SAVED_A5
    .else
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
    .endif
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
    beq TakeProgram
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
    move.l a5,-[a7]
    addi.l #FileMatch::TIME,[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    .if TOS_VERSION < $102
    move.l [CartridgeProgram],[a7]
    CallGem LoadCartridgeAccessory
    .endif
    TakeProgram:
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
    CallGem FindCartridgePrograms
    CallGem FindNextCartridge
    ReturnGem 0
.endproc

;; Finds the next program of the cartridge, as `Fsnext` does with a file.
;; Out: d0 = 1, or 0 when there is none, with an error in <GemdosAnswer>
;; Uses: d1-d2, a0-a2
.proc FindNextCartridge
    link a6,#-4
    move.w #1,[a7]
    CallGem NextCartridgeProgram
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
    CallGem FindCartridgePrograms
    clr.w d7
    bra NextProgram
    TestName:
    move.l a4,[a7]
    addi.l #Application::NAME,[a7]
    move.l #AccessoryPattern2,-[a7]
    CallGem FitsPattern
    addq.l #4,a7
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
    move.l a4,-[a7]
    addi.l #Application::NAME,[a7]
    move.l #StartAccessory,-[a7]
    CallGem StartProcess
    addq.l #8,a7
    bra NextProgram
    NoRoom:
    bra Return
    NextProgram:
    clr.w [a7]
    CallGem NextCartridgeProgram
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
    CallGem FindCartridgePrograms
    bra NextProgram
    TestName:
    move.l a4,[a7]
    addi.l #Application::NAME,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne RunIt
    NextProgram:
    clr.w [a7]
    CallGem NextCartridgeProgram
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
    move.l a5,[a7]
    CallGem CallMfree, CallMfree2
    moveq #1,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc
