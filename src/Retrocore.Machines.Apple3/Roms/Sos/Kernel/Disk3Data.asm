; DISK3, continued: the driver's variables, its tables of each drive's state, and the boot ROM routines it calls.

;; The unit of the last read, write or status request, which a repeat request must name.
;;
;; Its initial contents are whatever was in memory when Apple built SOS.KERNEL; the init request sets it.
;; See: <PREVCMD>, <MAIN>
PREVUNIT:
    .if VERSION >= 110
    .res 1, $A0
    .else
    .res 1, $CC
    .endif
;; The last request's code, which a repeat request does again if it was a read or a write.
;;
;; Its initial contents are whatever was in memory when Apple built SOS.KERNEL; the first request sets it.
;; See: <PREVUNIT>, <MAIN>
PREVCMD:
    .if VERSION >= 130
    .res 1, $99
    .else
    .res 1, $A0
    .endif
;; The caller's environment register, without the screen bit, restored by <EXIT>.
;;
;; Its initial contents are whatever was in memory when Apple built SOS.KERNEL; <MAIN> sets it.
ESAVE:
    .if VERSION >= 130
    .res 1, $CE
    .elseif VERSION >= 110
    .res 1, $A4
    .else
    .res 1, $C9
    .endif
;; The system VIA's vertical-blanking interrupt enable bits, saved while a seek or a sector transfer has them off.
;;
;; Its initial contents are whatever was in memory when Apple built SOS.KERNEL; SOS sets it at run time.
;; See: <SECTORIO>, <MYSEEK>
VBLSAVE:
    .res 1, $A0
;; Negative once the init request has set the driver up.
;; See: <INIT>
INITFLAG:
    .byte 0
    .if REV0ROM
;; Which boot ROM is present, found by the init request: 0 for the first revision, nonzero for the later one.
ROMREV:
    .res 1
    .endif
T50MS = $02                             ;; 50 milliseconds, in units of the motor-on count's high byte (about 25 ms)
T200MS = $08                            ;; 200 milliseconds, in the same units
T1SEC = $27                             ;; a second, in the same units
;; How long the motor must have been on for each request: a read, a write and status.
;;
;; Writes need the motor fully up to speed; reads can start sooner.
;; See: <UNITSEL>
MTIMES:
    .byte T200MS, T1SEC, T50MS
;; For each drive .D1-.D4, nonzero when it is the selected one, whose motor may be turning.
;;
;; Its initial contents are whatever was in memory when Apple built SOS.KERNEL; the init request clears it.
;; See: <UNITSEL>, <EXTDESEL>, <ADDTIME>
DRIVESEL:
    .if VERSION >= 130
    .byte $A0, $C3, $A0, $CC
    .elseif VERSION >= 110
    .byte $B8, $A5, $C8, $A0
    .else
    .byte $A0, $A0, $AA, $A0
    .endif
;; For each drive .D1-.D4, how long its motor has been on, in units of about 25 ms, up to just over a second.
;;
;; Its initial contents are whatever was in memory when Apple built SOS.KERNEL; the init request clears it.
;; See: <ADDTIME>, <UNITSEL>, <MTIMES>
UPTIME:
    .if VERSION >= 130
    .byte $A0, $A0, $91, $A0
    .elseif VERSION >= 110
    .byte $85, $A0, $A0, $E0
    .else
    .byte $A0, $8E, $A0, $A0
    .endif
;; For each drive .D1-.D4, the track its head is on.
;;
;; Its initial contents are whatever was in memory when Apple built SOS.KERNEL; the init request sets it.
;; See: <MYSEEK>, <RECAL>, <INIT>
DRVTRACK:
    .if VERSION >= 130
    .byte $E0, $99, $A0, $AC
    .elseif VERSION >= 110
    .byte $84, $B0, $92, $85
    .else
    .byte $D3, $90, $A0, $BA
    .endif
    .if REV0ROM
;; The jump table to the boot ROM's disk routines, which the init request fills from <REV0> or <REV1>.
;;
;; A build for the first ROM revision calls the ROM through here, since the two revisions put some routines at
;; different addresses.
;; See: <INIT>
JMPTAB:
RDADR:
    jmp *
READ:
    jmp *
WRITE:
    jmp *
SEEK:
    jmp *
MSWAIT:
    jmp *
PRENIB:
    jmp *
POSTNIB:
    jmp *
;; The first boot ROM revision's addresses for <JMPTAB>, in its order.
REV0:
    jmp $F1BD
    jmp $F148
    jmp $F219
    jmp $F400
    jmp $F456
    jmp $F2C6
    jmp $F311
VSIZE = * - REV0                        ;; the jump table's size in bytes
;; The later boot ROM revision's addresses for <JMPTAB>, in its order.
REV1:
    jmp $F1B9
    jmp $F148
    jmp $F216
    jmp $F400
    jmp $F456
    jmp $F2C4
    jmp $F30F
    .else
; The later boot ROM's disk routines, called directly; each one's name in BootRom.asm follows in parentheses.
RDADR = $F1B9                           ;; reads the next address field into CSSTV (RDADR16)
READ = $F148                            ;; reads a sector's data field, still encoded (READ16)
WRITE = $F216                           ;; writes a sector's data field, already encoded (WRITE16)
SEEK = $F400                            ;; moves the head to a half-track, counting the motor time (SEEK)
MSWAIT = $F456                          ;; waits A times 100 microseconds, counting the motor time; keeps Y (MSWAIT)
PRENIB = $F2C4                          ;; encodes the 256 bytes at BUF for writing (PRENIB16)
POSTNIB = $F30F                         ;; decodes a sector just read into the 256 bytes at BUF (POSTNIB16)
    .endif
ZZEND:                                  ;; the end of the module
ZZLEN = * - ZZORG                       ;; the module's length, which must match LENDISK3 in SosOrg.asm
    .assert ZZLEN == LENDISK3, "SOSORG gives the module another length"
