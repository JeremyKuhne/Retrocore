; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the scrap ($416DAC-$416F8F and $4125F6-$4127D9)
;;
;; The scrap is what a program leaves for another one. It is in memory or in a file, and is a list of items: a type, a
;; length, a long each, and the data, with an even number of bytes. Its variables are <ScrapSize>, <ScrapHandle>,
;; <ScrapCount>, <ScrapState> and <ScrapName>.
;;
;; *Inside Macintosh*, Volume I, lists the calls.

;; The file type of the scrap's file, 'CLIP'.
SCRAP_FILE_TYPE = 'C' << 24 | 'L' << 16 | 'I' << 8 | 'P'

;; The program that the file is made by, 'MACS': the Finder.
SCRAP_FILE_CREATOR = 'M' << 24 | 'A' << 16 | 'C' << 8 | 'S'

;; How many bytes the type and the length of an item are.
SCRAP_ITEM_BYTES = 8

;; What <GetScrapRoutine> gives if the scrap has no item of a type.
;; Also: noTypeErr (INSIDEMAC3)
ERROR_NO_TYPE = -102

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
