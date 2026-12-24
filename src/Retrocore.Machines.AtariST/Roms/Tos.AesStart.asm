; retrocore: style=strict
;; TOS: THE START OF THE AES
;;
;; The BIOS starts the AES as a program, at <StartGem>, as it would any other. Up to TOS 1.04 it prepares the
;; instructions $F000 to $FFFF, which call its routines. Then it runs <RunGem> again and again: each time GEM starts,
;; runs the Desktop and the programs, and ends when the screen's resolution is to change. Tos.asm describes the system
;; as a whole.

;; The start of the program: gives back the memory behind it, goes to supervisor mode, and up to TOS 1.04 prepares the
;; calls through <GemCalls>. It never ends.
;;
;; When there is a hard disk's drive C, the environment's path is changed from the drive A to the drive C.
;; In: a7 = the stack of a program's start, with the address of its <BasePage>
.proc StartGem
    movea.l a7,a5
    movea.l #GemStack,a7
    movea.l [4,a5],a5
    move.l [BasePage::CODE_BYTES,a5],d0
    add.l [BasePage::DATA_BYTES,a5],d0
    add.l [BasePage::CLEARED_BYTES,a5],d0
    add.l #BasePage::SIZE,d0
    move.l d0,-[a7]
    move.l a5,-[a7]
    move.w d0,-[a7]
    move.w #GEMDOS_MSHRINK,-[a7]
    trap #1
    .if TOS_VERSION >= $200
    adda.w #12,a7
    clr.l -[a7]
    .else
    adda.l #12,a7
    move.l a7,-[a7]
    .endif
    move.w #GEMDOS_SUPER,-[a7]
    trap #1
    addq.w #6,a7
    movea.l [BasePage::ENVIRONMENT,a5],a0

    ; The environment of the BIOS is `PATH=`, a 0, and the start disk's root. The letter is changed only when it is
    ; exactly that.
    move.l a0,[GemEnvironment]
    .if TOS_VERSION >= $200
    move.l [_drvbits].w,d0
    .else
    move.l [_drvbits],d0
    .endif
    and.l #DRIVE_C_BIT,d0
    beq PrepareStart
    cmpi.l #EnvironmentPath,[a0]+
    bne PrepareStart
    cmpi.l #EnvironmentRoot,[a0]+
    bne PrepareStart
    .if TOS_VERSION >= $200
    move.l [a0],d0
    clr.b d0
    cmp.l #EnvironmentEnd,d0
    .else
    cmpi.l #EnvironmentEnd,[a0]
    .endif
    bne PrepareStart
    move.b #'C',[-2,a0]

    ; At the first start the number is 1. Up to TOS 1.06 that keeps the resolution that the BIOS has set
    ; (<SetScreenMode>). Later it stands for the low one, which a monochrome monitor doesn't take.
    PrepareStart:
    clr.w [ChangesResolution]
    move.w #1,d0
    move.w d0,[NextResolution]
    move.w d0,[FirstStart]
    move.w d0,[WantsGraphics]
    move.w d0,[InGraphics]
    clr.w [RunsProgram]
    clr.w [FromCartridge]

    .if TOS_VERSION < $106
    ; The vector's high byte is 0 once it was set. Until then it has the number that the BIOS gives each vector. The
    ; routine goes into memory because the calls through it are quicker there.
    move.b [LineFVector],d0
    beq ReadTheDisk
    move.l #2 * VECTOR_CODE_WORDS,-[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    trap #1
    addq.l #6,a7
    movea.l d0,a0
    move.w #VECTOR_CODE_WORDS - 1,d1
    movea.l #GemCallTrap,a1
    CopyTrap:
    move.w [a1]+,[a0]+
    dbf d1,CopyTrap
    move.l d0,[LineFVector]
    ReadTheDisk:
    nop
    .endif
    move.w #1,[ReadsDesktopFile]
    .if TOS_VERSION < $206
    clr.w [StepIsSent]
    .endif
    .if TOS_VERSION >= $200

    ; From GEMDOS 0.24 on, `Pexec` takes the program's flags as well: the AES may be given fast memory.
    move.w #GEMDOS_SVERSION,-[a7]
    trap #1
    addq.w #2,a7
    move.b d0,d1
    lsr.w #8,d0
    lsl.w #8,d1
    move.b d0,d1
    cmp.w #FLAGS_VERSION,d1
    blt WithoutFlags
    moveq #GEM_PROGRAM_FLAGS,d0
    move.w d0,[GemExecMode]
    move.l d0,[GemProgramFlags]
    bra RunProcess
    WithoutFlags:
    move.w #PEXEC_BASE_PAGE,[GemExecMode]
    clr.l [GemProgramFlags]

    ; Each time, the AES runs as a program of its own, so that GEMDOS takes back what it had at its end.
    RunProcess:
    clr.l -[a7]
    move.l #EmptyTail,-[a7]
    move.l [GemProgramFlags],-[a7]
    move.w [GemExecMode],-[a7]
    move.w #GEMDOS_PEXEC,-[a7]
    trap #1
    lea [16,a7],a7
    movea.l d0,a5
    move.l #RunAgain,[BasePage::CODE,a5]
    move.l #BasePage::SIZE + 128,d0
    movea.l [a5],a0
    adda.l d0,a0
    move.l a0,[BasePage::END,a5]
    move.l d0,-[a7]
    move.l a5,-[a7]
    clr.w -[a7]
    move.w #GEMDOS_MSHRINK,-[a7]
    trap #1
    lea [12,a7],a7
    clr.l -[a7]
    move.l a5,-[a7]
    clr.l -[a7]
    move.w #PEXEC_RUN_AND_FREE,-[a7]
    move.w #GEMDOS_PEXEC,-[a7]
    trap #1
    lea [16,a7],a7
    bra RunProcess
    .endif

    ; Each time, the AES's memory is cleared. The first instruction leaves the condition for `dbmi` false, so that this
    ; one counts.
    RunAgain:
    .if TOS_VERSION >= $200
    clr.l -[a7]
    move.w #GEMDOS_SUPER,-[a7]
    trap #1
    addq.w #6,a7
    StartAnew:
    .endif
    jsr [MeasureGemMemory]
    movea.l #GemData,a0
    clr.l d1
    ClearMemory:
    move.w d1,[a0]+
    dbmi d0,ClearMemory
    move.l #IgnorePointer,[PointerRoutine]
    move.l #CountTick,[TickRoutine]
    .if TOS_VERSION < $200
    move.l #DrawListedFile,[FileTextDrawing]
    .endif

    ; The main process's supervisor stack ends where its <ProcessContext> does, or from TOS 2.05 on a word before.
    movea.l #GemData,a6
    movea.l a6,a5
    .if TOS_VERSION >= $200
    adda.w #GemMemory::SCREEN_CONTEXT - 2,a6
    .else
    adda.l #GemMemory::SCREEN_CONTEXT,a6
    .endif
    move.l a6,[$3E,a5]
    movea.l a6,a7
    jsr [RunGem]
    .if TOS_VERSION >= $200
    clr.w [a7]
    trap #1
    bra StartAnew
    .else
    bra RunAgain
    .endif
.endproc

;; Calls GEMDOS and keeps its answer in <GemdosAnswer> and <GemdosFailed>.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
.proc AskGemdos
    move.l [a7]+,[GemdosReturn]
    clr.w [GemdosFailed]
    clr.w [GemdosAnswer]
    trap #1
    move.w d0,[GemdosAnswer]
    tst.l d0
    bge Return
    move.w #1,[GemdosFailed]
    Return:
    move.l [GemdosReturn],-[a7]
    rts
.endproc
