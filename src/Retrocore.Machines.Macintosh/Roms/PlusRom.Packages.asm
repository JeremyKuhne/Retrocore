; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the packages' calls and the dates ($416F90-$41712B and $419FFE-$41A19B)
;;
;; A package is a set of routines that the System file or the ROM has as a resource. Its trap loads it and goes to its
;; start.
;;
;; *Inside Macintosh* lists the calls (INSIDEMAC2).

;; A type of resource, 'PACK': a package.
PACKAGE_RESOURCE = 'P' << 24 | 'A' << 16 | 'C' << 8 | 'K'

;; The last of the packages, from 0.
LAST_PACKAGE = 15

;; The package from which on <MorePackageHandles> has the handles.
PACKAGES_IN_FIRST = 8

;; The first of the system errors for packages that can't be loaded: package 0's.
;; Also: DSNoPackErr (INSIDEMAC2)
ERROR_NO_PACKAGE = 17

;; The system error for floating point arithmetic that stops.
;; Also: dsFPErr (INSIDEMAC3)
ERROR_FLOATING_POINT = 16

;; How many seconds half a day has, so that it fits in a word.
HALF_DAY_SECONDS = 43200

;; How many seconds an hour has.
HOUR_SECONDS = 3600

;; The year in which the clock starts.
FIRST_YEAR = 1904

;; How many days four years have.
FOUR_YEARS_DAYS = 1461

;; How many days January and February have.
TWO_MONTHS_DAYS = 59

;; What <Secs2Date> gives and <Date2Secs> takes, seven words.
.enum DateRecord
    ;; The year, from 1904.
    YEAR = 0
    ;; The month, from 1.
    MONTH = 2
    ;; The day, from 1.
    DAY = 4
    ;; The hour, from 0.
    HOUR = 6
    ;; The minute.
    MINUTE = 8
    ;; The second.
    SECOND = 10
    ;; The day of the week, 1 for Sunday.
    WEEKDAY = 12
.endenum

;; Finds a package, but doesn't load it: the InitPack trap.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc InitPack
    subq.l #4,a7
    move.l #PACKAGE_RESOURCE,-[a7]
    move.w [$000C,a7],-[a7]
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Trap GetResource
    move.w [8,a7],d0
    bsr FindPackageHandle
    move.l [a7]+,[a0]
    movea.l [a7]+,a0
    addq.l #2,a7
    jmp [a0]
.endproc

;; Finds all packages, but doesn't load them: the InitAllPacks trap.
;; Keeps: d3-d7, a2-a7
.proc InitAllPacksRoutine
    movea.l [a7]+,a0
    moveq #LAST_PACKAGE,d0

    ; Pushes <InitPack>'s parameter and return address for each, so that each one returns to the next.
    NextPackage:
    move.w d0,-[a7]
    move.l a0,-[a7]
    lea [InitPack,pc],a0
    dbf d0,NextPackage
    move.l a0,-[a7]
    clr.w [FloatingState].w
    lea [FloatingPointHalt,pc],a0
    move.l a0,[FloatingHaltVector].w
    rts
.endproc

;; Stops the program for floating point arithmetic: what <FloatingHaltVector> has until a program changes it.
FloatingPointHalt:
    moveq #ERROR_FLOATING_POINT,d0
    Trap SysError

;; Finds where a package's handle is.
;; In: d0 = its number, a word
;; Out: a0 = the address of the handle, d0 = changed
;; Keeps: d1-d7, a1-a7
.proc FindPackageHandle
    lea [MorePackageHandles].w,a0
    subq.w #PACKAGES_IN_FIRST,d0
    bge TableKnown
    lea [PackageHandles].w,a0
    addq.w #PACKAGES_IN_FIRST,d0
    TableKnown:
    lsl.w #2,d0
    adda.w d0,a0
    rts
.endproc

;; Loads a package if it has to, and goes to its start. If it can't be loaded, that is a system error.
;; In: (a7) = the return address into the list from <Pack0> on, which says which package it is, 4(a7) = the program's
;; Keeps: d0-d7, a0-a6
.proc CallPackage
    movem.l d0/a0,-[a7]
    move.l [8,a7],d0
    lea [Pack1,pc],a0
    sub.l a0,d0
    lsr.w #1,d0
    bsr FindPackageHandle
    tst.l [a0]
    beq CantLoad
    movea.l [a0],a0
    tst.l [a0]
    bne IsLoaded
    move.l a0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap LoadResource
    tst.l [a0]
    beq CantLoad

    ; The package's address goes over the return address, without the handle's flags.
    IsLoaded:
    .if SE_ROM
    move.l [a0],d0
    Trap StripAddress
    move.l d0,[8,a7]
    .else
    move.l [a0],[8,a7]
    .endif
    movem.l [a7]+,d0/a0
    .if SE_ROM = 0
    clr.b [a7]
    .endif
    rts
    CantLoad:
    move.l [8,a7],d0
    lea [Pack1,pc],a0
    sub.l a0,d0
    lsr.w #1,d0
    addi.w #ERROR_NO_PACKAGE,d0
    Trap SysError
.endproc

;; Calls package 0, the List Manager: the Pack0 trap.
Pack0:
    bsr CallPackage

;; Calls package 1: the Pack1 trap.
Pack1:
    bsr CallPackage

;; Calls package 2, the Disk Initialization Package: the Pack2 trap.
Pack2:
    bsr CallPackage

;; Calls package 3, the Standard File Package: the Pack3 trap.
Pack3:
    bsr CallPackage

;; Calls package 4, floating point arithmetic: the FP68K trap.
FP68K:
    bsr CallPackage

;; Calls package 5, the functions of floating point arithmetic: the Elems68K trap.
Elems68K:
    bsr CallPackage

;; Calls package 6, the International Utilities Package: the Pack6 trap.
Pack6:
    bsr CallPackage

;; Calls package 7, numbers as text: the Pack7 trap.
Pack7:
    bsr CallPackage

;; Calls package 8: the Pack8 trap.
Pack8:
    bsr CallPackage

;; Calls package 9: the Pack9 trap.
Pack9:
    bsr CallPackage

;; Calls package 10: the Pack10 trap.
Pack10:
    bsr CallPackage

;; Calls package 11: the Pack11 trap.
Pack11:
    bsr CallPackage

;; Calls package 12: the Pack12 trap.
Pack12:
    bsr CallPackage

;; Calls package 13: the Pack13 trap.
Pack13:
    bsr CallPackage

;; Calls package 14: the Pack14 trap.
Pack14:
    bsr CallPackage

;; Calls package 15: the Pack15 trap.
Pack15:
    bsr CallPackage

;; Makes a date from the clock's seconds: the Secs2Date trap.
;; In: d0 = the seconds since the start of 1904, a long, a0 = where to put the <DateRecord>
;; Keeps: d0-d7, a0-a6
.proc Secs2Date
    movem.l d0-d4/a0,-[a7]

    ; Half the seconds and half of a day fit the division. The bit that goes comes back in the rest, the seconds of the
    ; day in D1.
    moveq #0,d1
    lsr.l #1,d0
    roxr.l #1,d1
    divu #HALF_DAY_SECONDS,d0

    ; D0 becomes the days.
    swap d0
    move.w d0,d1
    rol.l #1,d1
    clr.w d0
    swap d0

    ; Four times the days, by the days of four years, are the years. The rest is four times the day of the year.
    move.l d0,d2
    asl.l #2,d2
    divu #FOUR_YEARS_DAYS,d2
    addi.w #FIRST_YEAR,d2
    move.w d2,[a0]+
    moveq #TWO_MONTHS_DAYS,d3
    andi.w #3,d2
    bne FebruaryKnown
    addq.w #1,d3
    FebruaryKnown:
    clr.w d2
    swap d2
    lsr.w #2,d2

    ; After February the month is found as if the year started in March.
    moveq #1,d4
    cmp.w d3,d2
    blt MonthKnown
    addq.w #2,d4
    sub.w d3,d2

    ; A line through the months' starts: (128 times the day and 71) by 3919 is the month, and the rest by 128 the day.
    MonthKnown:
    lsl.l #7,d2
    moveq #71,d3
    add.l d3,d2
    divu #3919,d2
    add.w d4,d2
    swap d2
    lsr.w #7,d2
    addq.w #1,d2
    move.l d2,[a0]+
    divu #HOUR_SECONDS,d1
    move.w d1,[a0]+
    clr.w d1
    swap d1
    divu #60,d1
    swap d1
    move.l d1,[a0]+

    ; 1904 started on a Friday.
    addq.w #5,d0
    divu #7,d0
    swap d0
    addq.w #1,d0
    move.w d0,[a0]
    movem.l [a7]+,d0-d4/a0
    rts
.endproc

;; Makes the clock's seconds from a date: the Date2Secs trap.
;; In: a0 = the <DateRecord>, whose day of the week isn't used
;; Out: d0 = the seconds since the start of 1904, a long
;; Keeps: d1-d7, a0-a6
.proc Date2Secs
    movem.l d1-d4,-[a7]
    moveq #0,d0
    addq.l #DateRecord::MINUTE,a0
    move.l [a0],d1
    move.w d1,d0
    swap d1
    move.w -[a0],d2
    moveq #60,d3
    mulu d3,d2
    add.w d1,d2
    mulu d3,d2
    add.l d2,d0

    ; The days up to the year, and then up to the month.
    move.w -[a0],d1
    subq.w #1,d1
    move.w -[a0],d2
    move.w -[a0],d3
    move.w d3,d4
    subi.w #FIRST_YEAR,d3
    mulu #FOUR_YEARS_DAYS,d3
    addq.l #3,d3
    lsr.l #2,d3
    add.w d3,d1
    subq.w #1,d2
    cmpi.w #1,d2
    ble MonthKnown
    subq.w #2,d2
    moveq #TWO_MONTHS_DAYS,d3
    andi.w #3,d4
    bne AddFebruary
    addq.w #1,d3
    AddFebruary:
    add.w d3,d1

    ; The same line the other way round.
    MonthKnown:
    mulu #3917,d2
    addi.w #52,d2
    lsr.w #7,d2
    add.w d2,d1
    mulu #HALF_DAY_SECONDS,d1
    add.l d1,d1
    add.l d1,d0
    movem.l [a7]+,d1-d4
    rts
.endproc
