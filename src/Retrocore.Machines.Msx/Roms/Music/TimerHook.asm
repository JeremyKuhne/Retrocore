; retrocore: style=strict

;; THE TIMER HOOK'S ENTRY ($7FED-$7FFF)
;;
;; It is at the same place in both ROMs.

    .res $7FED - *, $FF

;; Where <HookTimer> goes: <MusicTick>, by <TimerEntry>.
.proc TimerHook
    JP TimerEntry
    .res $8000 - *, $FF
.endproc
