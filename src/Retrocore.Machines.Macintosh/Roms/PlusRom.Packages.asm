; retrocore: style=strict
;; Macintosh Plus ROM: the scrap, the packages' calls and the dates ($416DAC-$41712B)
;;
;; The scrap is what a program leaves for another one. It is in memory or in a file, and is a list of items: a type, a
;; length, a long each, and the data, with an even number of bytes. Its variables are <ScrapSize>, <ScrapHandle>,
;; <ScrapCount>, <ScrapState> and <ScrapName>.
;;
;; A package is a set of routines that the System file or the ROM has as a resource. Its trap loads it and goes to its
;; start.
;;
;; *Inside Macintosh* lists the calls: Volume I the scrap, Volume II dates and packages (INSIDEMAC2).

;; A type of resource, 'PACK': a package.
PACKAGE_RESOURCE = 'P' << 24 | 'A' << 16 | 'C' << 8 | 'K'

;; The last of the packages, from 0.
LAST_PACKAGE = 15

;; The package from which on <MorePackageHandles> has the handles.
PACKAGES_IN_FIRST = 8

;; The file type of the scrap's file, 'CLIP'.
SCRAP_FILE_TYPE = 'C' << 24 | 'L' << 16 | 'I' << 8 | 'P'

;; The program that the file is made by, 'MACS': the Finder.
SCRAP_FILE_CREATOR = 'M' << 24 | 'A' << 16 | 'C' << 8 | 'S'

;; How many bytes the type and the length of an item are.
SCRAP_ITEM_BYTES = 8

;; What <GetScrapRoutine> gives if the scrap has no item of a type.
;; Also: noTypeErr (INSIDEMAC3)
ERROR_NO_TYPE = -102

;; The first of the system errors for packages that can't be loaded: package 0's.
;; Also: DSNoPackErr (INSIDEMAC2)
ERROR_NO_PACKAGE = 17

;; The system error for floating point arithmetic that stops.
;; Also: dsFPErr (INSIDEMAC3)
ERROR_FLOATING_POINT = 16

;; Of the first byte of the Finder's flags of the scrap's file, set by <BeginScrapCall>.
SCRAP_FILE_FLAG_BIT = 4

;; The frame of the scrap's calls, from A6. <BeginScrapCall> makes it.
.enum ScrapCall
    LOCALS = -88
    ;; An item's type and length.
    ITEM = -88
    ;; A <FileParam> for the file.
    REQUEST = -80
    ;; The result of a call without parameters.
    RESULT = 8
    ;; For <GetScrapRoutine>, where to put the item's place, a long, and for <PutScrap> the data's address.
    PLACE = 8
    ;; The item's type.
    TYPE = 12
    ;; For <GetScrapRoutine>, the handle to put the data in, or 0, and for <PutScrap> the data's length.
    BLOCK = 16
    ;; The result, a long.
    ITEM_RESULT = 20
.endenum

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

;; Gets the address of the scrap's variables: the InfoScrap trap. If there is no scrap yet, an empty one is made.
;; Out: (a7) = the address of <ScrapSize>, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc InfoScrap
    tst.w [ScrapState].w
    bge HasScrap
    subq.w #4,a7
    Trap ZeroScrap
    addq.w #4,a7
    HasScrap:
    movea.l [a7]+,a0
    lea [ScrapSize].w,a1
    move.l a1,[a7]
    jmp [a0]
.endproc

;; Begins a call: makes its <ScrapCall> frame, gets the scrap's variables, and opens the file if the scrap is in one.
;; In: (a7) = the return address of the call itself, under this routine's
;; Out: a6 = the frame, d0 = 0 or an error, and the zero flag for it, and the rest as for
;;   <BeginScrapCall::GetScrapState>
.proc BeginScrapCall
    movea.l [a7]+,a1
    link a6,#ScrapCall::LOCALS
    movem.l d2-d7/a2-a4,-[a7]
    move.l a1,-[a7]

    ;; Gets the scrap's variables, and opens the file if the scrap is in one.
    ;; In: a6 = the frame
    ;; Out: d4 = how many bytes it has, a long, d5 = its handle, d6 = its state, a word, a2 = its file's name, a4 = the
    ;;   address of <ScrapHandle>, a3 = the request for the file, a0 = the same, d0 = 0 or an error, and the zero flag
    ;;   for it
    GetScrapState:
    movem.l [ScrapSize].w,d4-d6/a2
    lea [ScrapHandle].w,a4
    lea [ScrapCall::REQUEST,a6],a0
    movea.l a0,a3
    move.l a2,[IoParam::NAME,a0]
    move.w [BootDrive].w,[IoParam::VOLUME,a0]
    clr.w [IoParam::FILE_VERSION,a0]
    clr.l [IoParam::MISCELLANEOUS,a0]
    tst.w d6
    bne UnlodeScrap::Fine

    ;; Opens the scrap's file, or makes one. It stays open, so it is no error if it already is.
    ;; In: a0 = the request, with its name
    ;; Out: d0 = 0 or an error, and the zero flag for it
    OpenScrapFile:
    Trap Open
    beq UnlodeScrap::Return
    cmpi.w #ERROR_OPEN_TO_WRITE,d0
    beq UnlodeScrap::Fine
    cmpi.w #ERROR_NO_FILE,d0
    bne UnlodeScrap::Return
    Trap Create
    bne UnlodeScrap::Return
    Trap GetFileInfo
    move.l #SCRAP_FILE_TYPE,[FileParam::FINDER,a0]
    move.l #SCRAP_FILE_CREATOR,[FileParam::FINDER + 4,a0]
    bset #SCRAP_FILE_FLAG_BIT,[FileParam::FINDER + 8,a0]
    Trap SetFileInfo
    bne UnlodeScrap::Return
    bra OpenScrapFile
.endproc

;; Writes the scrap to its file and frees its memory: the UnlodeScrap trap. Its count becomes 0.
;; Out: (a7) = 0 or an error, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc UnlodeScrap
    bsr BeginScrapCall
    bne GiveResult
    tst.w d6
    ble NoError
    bsr BeginScrapCall::OpenScrapFile
    move.l d4,d0
    bsr PrepareScrap
    Trap Write
    bne GiveResult
    movea.l d5,a0
    Trap DisposHandle

    ; The count and the state are cleared together.
    clr.l [a4]+
    clr.l [a4]+
    NoError:
    moveq #0,d0
    GiveResult:
    ext.l d0
    move.l d0,[ScrapCall::RESULT,a6]
    moveq #0,d0

    ;; Ends a call that <BeginScrapCall> began, and returns to its caller.
    ;; In: d0 = how many bytes of parameters to take off the stack, a word
    EndScrapCall:
    movem.l [a7]+,d2-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w d0,a7
    jmp [a0]
    Fine:
    moveq #0,d0
    Return:
    rts
.endproc

;; Reads the scrap from its file to memory: the LodeScrap trap.
;; Out: (a7) = 0 or an error, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc LodeScrapRoutine
    bsr.w BeginScrapCall
    bne UnlodeScrap::GiveResult
    tst.w d6
    bne UnlodeScrap::NoError
    move.l d4,d0
    Trap NewHandle
    bne UnlodeScrap::GiveResult
    move.l a0,[a4]+

    ; Sets the state to 1.
    addq.l #1,[a4]+
    move.l d4,d0
    bsr PrepareScrap::PrepareBlock
    Trap Read
    bra UnlodeScrap::GiveResult
.endproc

;; Prepares the request for all of the scrap in memory, from the file's start.
;; In: d5 = its handle, d0 = how many bytes, a long, a3 = the request
;; Out: a0 = the request
;; Keeps: d0-d7, a1-a7
.proc PrepareScrap
    movea.l d5,a0

    ;; Does it for another block.
    ;; In: a0 = its handle
    PrepareBlock:
    move.l [a0],[IoParam::BUFFER,a3]
    move.l d0,[IoParam::COUNT,a3]
    move.w #FROM_START,[IoParam::POSITION_MODE,a3]
    clr.l [IoParam::POSITION,a3]
    movea.l a3,a0
    rts
.endproc

;; Empties the scrap, or makes one: the ZeroScrap trap.
;; Out: (a7) = 0 or an error, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc ZeroScrapRoutine
    bsr.w BeginScrapCall
    bne UnlodeScrap::GiveResult
    move.l d0,[ScrapSize].w

    ; The count changes, so that a program sees that the scrap isn't its own any more.
    addq.w #8,[ScrapCount - ScrapHandle,a4]
    bpl CountKnown
    neg.w [ScrapCount - ScrapHandle,a4]

    ; No scrap yet makes a new block, and one in memory makes its block empty.
    CountKnown:
    tst.w d6
    beq InFile
    bgt InMemory
    Trap NewHandle
    bra HaveBlock
    InMemory:
    movea.l d5,a0
    Trap SetHandleSize
    HaveBlock:
    move.l a0,[a4]+

    ; The count is the new state. It is more than 0, for a scrap in memory, until it gets to $8000.
    move.w [a4]+,[a4]
    bra UnlodeScrap::GiveResult
    InFile:
    clr.l [IoParam::MISCELLANEOUS,a0]
    Trap SetEOF
    bra UnlodeScrap::GiveResult
.endproc

;; Copies some of the scrap, from memory or from its file.
;; In: d3 = where it is in the scrap, d0 = how many bytes, longs, a1 = where to put it, d4-d6 = as from
;;   <BeginScrapCall::GetScrapState>, a3 = the request
;; Out: d0 = 0 or an error, and the zero flag for it
.proc ReadScrap
    tst.w d6
    beq FromFile
    movea.l d5,a2
    movea.l [a2],a0
    adda.l d3,a0
    Trap BlockMove
    bra UnlodeScrap::Fine

    ; A scrap in its file has no handle: what <PrepareScrap> reads through D5 isn't used.
    FromFile:
    bsr PrepareScrap
    move.l d3,[IoParam::POSITION,a0]
    move.l a1,[IoParam::BUFFER,a0]
    Trap Read
    rts
.endproc

;; Finds an item of the scrap, and copies its data: the GetScrap trap.
;; In: 4(a7) = where to put the data's place in the scrap, a long, 8(a7) = the type, a long, 12(a7) = the handle of a
;;   block for the data, or 0 to only find it
;; Out: a7 = without the parameters, (a7) = the data's length, or an error, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetScrapRoutine
    bsr.w BeginScrapCall
    bne GiveError
    bsr.w EnsureScrap
    bmi GiveError
    moveq #0,d3
    NextItem:
    cmp.l d4,d3
    bge NoSuchType
    moveq #SCRAP_ITEM_BYTES,d0
    lea [ScrapCall::ITEM,a6],a1
    bsr ReadScrap
    bne GiveError
    addq.l #SCRAP_ITEM_BYTES,d3
    move.l [a1]+,d7
    cmp.l [ScrapCall::TYPE,a6],d7
    beq Found

    ; The next item is at an even address. D0 is 0 here.
    add.l [a1]+,d3
    addq.l #1,d3
    bclr d0,d3
    bra NextItem
    NoSuchType:
    moveq #ERROR_NO_TYPE,d0
    bra GiveResult
    Found:
    movea.l [ScrapCall::PLACE,a6],a2
    move.l d3,[a2]
    move.l [a1],d0
    move.l d0,[ScrapCall::ITEM_RESULT,a6]
    move.l [ScrapCall::BLOCK,a6],d1
    beq End
    movea.l d1,a0
    Trap SetHandleSize
    bne GiveError
    move.l [a1],d0
    movea.l [a0],a1
    bsr ReadScrap
    beq End
    GiveError:
    ext.l d0
    GiveResult:
    move.l d0,[ScrapCall::ITEM_RESULT,a6]
    End:
    moveq #4 + 4 + 4,d0
    bra.w UnlodeScrap::EndScrapCall
.endproc

;; Makes an empty scrap if there is none yet. If that goes wrong, the call ends with the error, but this routine's
;; return address is still on the stack, so the registers come back wrong.
;; In: d6 = the scrap's state, a word, a6 = <ScrapCall>'s frame
;; Out: negative = clear, and the rest as for <BeginScrapCall::GetScrapState>
.proc EnsureScrap
    tst.w d6
    bge HasScrap
    subq.w #4,a7
    Trap ZeroScrap
    move.l [a7]+,d0
    bmi GetScrapRoutine::GiveError
    bsr.w BeginScrapCall::GetScrapState
    HasScrap:
    rts
.endproc

;; Adds an item to the scrap: the PutScrap trap.
;; In: 4(a7) = the data's address, 8(a7) = the type, a long, 12(a7) = the data's length, a long
;; Out: a7 = without the parameters, (a7) = 0 or an error, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc PutScrap
    bsr.w BeginScrapCall
    bsr EnsureScrap
    bmi GetScrapRoutine::GiveError
    bsr.w PrepareScrap
    moveq #SCRAP_ITEM_BYTES,d0

    ; The type and the length are parameters one after the other. An error in adding them isn't seen.
    lea [ScrapCall::TYPE,a6],a0
    bsr AddBytes

    ; The data with an even number of bytes.
    movea.l [ScrapCall::PLACE,a6],a0
    move.l [ScrapCall::BLOCK,a6],d0
    moveq #-2,d1
    addq.l #1,d0
    and.l d1,d0
    bsr AddBytes
    move.l d4,-[a4]
    bra GetScrapRoutine::GiveError

    ;; Adds bytes to the scrap's end.
    ;; In: a0 = their address, d0 = how many, d4 = the end, longs, d5 = the scrap's handle, d6 = its state, a3 = the
    ;;   request
    ;; Out: d4 = the new end, d0 = 0 or an error
    AddBytes:
    move.l d4,[IoParam::POSITION,a3]
    add.l d0,d4
    tst.w d6
    beq ToFile
    movea.l d5,a1
    Trap PtrAndHand
    rts
    ToFile:
    move.l a0,[IoParam::BUFFER,a3]
    move.l d0,[IoParam::COUNT,a3]
    movea.l a3,a0
    Trap Write
    rts
.endproc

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
    move.l [a0],[8,a7]
    movem.l [a7]+,d0/a0
    clr.b [a7]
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

;; Calls package 7, the Binary-Decimal Conversion Package: the Pack7 trap.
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
