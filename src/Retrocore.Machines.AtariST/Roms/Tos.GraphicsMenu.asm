; retrocore: style=strict
;; TOS: THE MEMORY FOR WHAT IS UNDER A MENU
;;
;; The buffer that keeps what a menu or an alert covers on the screen. Tos.asm describes the system as a whole.

;; Takes the memory for what is under a menu or an alert, and describes it in <MenuSave>. Up to TOS 1.04 it is a quarter
;; of the screen's bytes, but at least <SMALLEST_SAVE>. In TOS 1.06 and 1.62 it is always <SMALLEST_SAVE>, though the
;; quarter is still worked out. From TOS 2.05 on it is half of the screen's bytes.
.proc MakeMenuSave
    link a6,#-4
    clr.l [a7]
    clr.l -[a7]
    move.l #MenuSave,-[a7]
    CallGem SetForm
    addq.l #8,a7

    ; The pixels, times the planes, by 32: the bytes of a quarter of the screen; from TOS 2.05 on by 16: those of half
    ; of it.
    move.w [GemLastLine],d0
    addq.w #1,d0
    move.w [GemLastColumn],d1
    addq.w #1,d1
    muls d1,d0
    move.l d0,[MenuSaveBytes]
    .if TOS_VERSION >= $200
    move.l #16,-[a7]
    .else
    move.l #32,-[a7]
    .endif
    move.l [MenuSaveBytes],-[a7]
    movea.w [ScreenPlaneCount],a0
    move.l a0,-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[MenuSaveBytes]
    .if TOS_VERSION < $106
    cmpi.l #SMALLEST_SAVE,[MenuSaveBytes]
    bge TakeIt
    .endif
    .if TOS_VERSION < $200
    move.l #SMALLEST_SAVE,[MenuSaveBytes]
    TakeIt:
    .endif
    move.l [MenuSaveBytes],[a7]
    CallGem CallMalloc
    move.l d0,[MenuSave]
    ReturnGem 0
.endproc
