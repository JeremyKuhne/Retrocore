; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE DESKTOP'S MEMORY
;;
;; What takes and gives back the memory that the Desktop works with.

;; Takes the memory for the Desktop: that for <DesktopData>, cleared, for <DesktopBuffer>, for the windows' records,
;; from TOS 1.02 on for the list of the files, and for its own stack. It isn't tested whether there is enough.
;; Uses: d0-d2, a0-a2
.proc TakeDesktopMemory
    link a6,#-4
    move.l #DesktopData::SIZE,[a7]
    CallGem CallMalloc
    move.l d0,[DesktopState]
    move.l [DesktopState],[a7]
    clr.w -[a7]
    move.w #DesktopData::SIZE,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l #DESKTOP_BUFFER_BYTES,[a7]
    CallGem CallMalloc
    move.l d0,[DesktopBuffer]
    move.l #WINDOW_COUNT * DesktopWindow::SIZE,[a7]
    .if TOS_VERSION >= $102
    CallGem CallMalloc
    move.l d0,[DesktopWindows]
    move.l #400 * ListedFile::SIZE,[a7]
    .endif
    CallGem CallMalloc
    move.l d0,[ListedFiles]
    move.l #CALL_STACK_BYTES,[a7]
    CallGem CallMalloc
    move.l d0,[CallStack]

    ; A stack starts at its end.
    addi.l #CALL_STACK_BYTES,[CallStack]
    ReturnGem 0
.endproc

;; Gives back the memory that <TakeDesktopMemory> has taken, that of the icons' pictures and that of the resource.
;; Uses: d0-d2, a0-a2
.proc FreeDesktopMemory
    link a6,#-4
    movea.l [DesktopState],a0
    move.l [DesktopData::MASK_MEMORY,a0],[a7]
    CallGem CallMfree, CallMfree2
    movea.l [DesktopState],a0
    move.l [DesktopData::PICTURE_MEMORY,a0],[a7]
    CallGem CallMfree, CallMfree2
    CallGem FreeResourceAndYield
    subi.l #CALL_STACK_BYTES,[CallStack]
    move.l [CallStack],[a7]
    CallGem CallMfree, CallMfree2
    move.l [DesktopBuffer],[a7]
    CallGem CallMfree, CallMfree2
    move.l [DesktopState],[a7]
    CallGem CallMfree, CallMfree2
    .if TOS_VERSION >= $102
    move.l [DesktopWindows],[a7]
    CallGem CallMfree, CallMfree2
    .endif
    move.l [ListedFiles],[a7]
    CallGem CallMfree, CallMfree2
    ReturnGem 0
.endproc
