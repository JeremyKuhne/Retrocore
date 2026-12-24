; retrocore: style=strict
;; Macintosh Classic ROM: the server's program, and AppleTalk's links ($4218A2-$421DEF)
;;
;; The control calls of the driver `.ATBOOT` (SeRom.AppleTalkStart.asm). The first one, <NetStartCall::READ>, gets the
;; server's program, checks it, and has it start; the others call the program again, by a <ProgramCall>.
;;
;; At the end is what opens AppleTalk's later version, which goes over other networks than LocalTalk too: a manager for
;; links, and a resource 'atlk' for each kind. <OpenAtBoot> calls it only if there is a resource 'lmgr'. No ROM has one,
;; so that this waits for a later ROM or for additions to this one.

;; The type of a driver's resource, 'DRVR'.
DRIVER_TYPE = $44525652

;; What the server's program does, as its first argument. It is a function in C, whose others are the
;; <AppleTalkStartVariable>s, and the addresses of two longs for what it gives.
.enum ProgramCall
    START = 1
    ;; Makes ready to mount the volume.
    PREPARE = 2
    ;; Mounts it: gives the <MountedVolume>, and the drive's entry for the drive queue.
    MOUNT = 3
.endenum

;; What <NetStartSettings::PASSWORD> has twice for any program: `PWD `.
NO_PASSWORD = $50574420

;; How many longs of a digest count, and how many bytes they are.
CHECKED_LONGS = 2
CHECKED_BYTES = 8

;; How many bytes at the program's end its digest leaves out: they have it in their last <DIGEST_BYTES>.
PROGRAM_END_BYTES = 64

;; How many times a call can fail before the settings are taken away.
MOST_FAILURES = 5

;; How long to wait for a server when the settings don't say it, in seconds.
USUAL_SECONDS = 2

;; How many characters a user's name can have.
MOST_USER_CHARACTERS = 31

;; A driver's error for a control call that it doesn't have.
ERROR_START_CALL = -50

;; What AppleTalk keeps of its links, as offsets from the address that <EXPANDED_LINKS> says.
.enum LinkVariable
    ;; 1 while it is LocalTalk's.
    LOCAL = 0
    ;; Where the link's own variables start.
    LINK = $030A
    ;; Which link was chosen, a long: its 'atlk' resource in the low byte. The first three bytes are the link's.
    CHOSEN = $0312
    ;; How many bytes there are.
    SIZE = $10 + LINK
.endenum

;; Of the variables from <LinkVariable::LINK> on: a byte with <LINK_UNKNOWN_BIT>.
LINK_FLAGS = 6

;; The bit that <LoadLinks> sets when <LinkVariable::CHOSEN> is 0, as with LocalTalk. What it tells the link
;; isn't known.
LINK_UNKNOWN_BIT = 5

;; The address of the variables for later systems, and where those have the address of the <LinkVariable>s.
ExpandedVariables = $02B6
EXPANDED_LINKS = $74

;; What a link's resource 'atlk' is called for, in D0. The routine is at its second byte.
.enum LinkCall
    ;; Starts it, with the long that chose it in D1.
    START = 1
    ;; Ends it.
    STOP = 2
.endenum

;; The kind of resource that is a link, 'atlk', and LocalTalk's number.
LINK_TYPE = $61746C6B
LOCAL_LINK = 1

;; What chooses LocalTalk: 'SC' and, in place of the two blanks here, 1 twice.
LOCAL_LINK_NAME = $53432020
LOCAL_LINK_CHOICE = $0101

;; Where the clock chip's memory has the chosen link: four bytes from $E0 on.
LINK_CHOICE_PLACE = 4 << 16 | $E0
;; The frame of <CheckProgram>.
.enum CheckFrame
    ;; The arguments: the program's digest, the one that it has to be, the program, or 0, and how many bytes it has.
    DIGEST = 8
    WANTED = 12
    PROGRAM = 16
    LENGTH = 20
    ;; Where the registers are kept.
    SAVED = -$10
.endenum

;; Compares the first <CHECKED_BYTES> of a program's digest with those that it has to have. If they are <NO_PASSWORD>,
;; twice, it compares them with the program's last <DIGEST_BYTES> instead.
;; In: 4(a7) = the arguments, as <CheckFrame> has them
;; Out: d0 = 0, or <ERROR_WRONG_PROGRAM>, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc CheckProgram
    link a6,#0
    movem.l d6-d7/a3-a4,-[a7]
    move.l [CheckFrame::LENGTH,a6],d6
    movea.l [CheckFrame::DIGEST,a6],a4
    movea.l [CheckFrame::WANTED,a6],a3
    clr.w d7
    bra LookAtMark
    NextMark:
    addq.w #1,d7
    LookAtMark:
    cmpi.w #CHECKED_LONGS,d7
    bge MarksDone
    ext.l d7
    move.l d7,d0
    asl.l #2,d0
    add.l a3,d0
    movea.l d0,a0
    cmpi.l #NO_PASSWORD,[a0]
    beq NextMark
    MarksDone:
    cmpi.w #CHECKED_LONGS,d7
    blt Compare

    ; Any program will do. Calls itself to compare with the program's end.
    tst.l [CheckFrame::PROGRAM,a6]
    beq NoProgram
    move.l d6,-[a7]
    moveq #0,d0
    move.l d0,-[a7]
    move.l d6,d1
    add.l [CheckFrame::PROGRAM,a6],d1
    moveq #DIGEST_BYTES,d2
    sub.l d2,d1
    move.l d1,-[a7]
    move.l a4,-[a7]
    jsr [CheckProgram,pc]
    lea [$10,a7],a7
    bra Return
    NoProgram:
    moveq #ERROR_WRONG_PROGRAM,d0
    bra Return

    ; Nothing comes here: it would keep the digest in the settings.
    KeepDigest:
    move.l a4,-[a7]
    move.l a3,-[a7]
    moveq #CHECKED_BYTES,d0
    move.l d0,-[a7]
    jsr [MoveBytes,pc]
    moveq #0,d0
    bra Return
    Compare:
    clr.w d7
    bra LookAtLong
    NextLong:
    addq.w #1,d7
    LookAtLong:
    cmpi.w #CHECKED_LONGS,d7
    bge Compared
    ext.l d7
    move.l d7,d0
    asl.l #2,d0
    add.l a3,d0
    movea.l d0,a0
    ext.l d7
    move.l d7,d0
    asl.l #2,d0
    add.l a4,d0
    movea.l d0,a1
    move.l [a0],d0
    cmp.l [a1],d0
    beq NextLong
    Compared:
    cmpi.w #CHECKED_LONGS,d7
    blt Different
    moveq #0,d0
    bra Return
    Different:
    moveq #ERROR_WRONG_PROGRAM,d0
    Return:
    movem.l [CheckFrame::SAVED,a6],d6-d7/a3-a4
    unlk a6
    rts
.endproc

;; The frame of <CopyUserName>.
.enum UserNameFrame
    ;; The arguments: the characters, with a 0 after them, and where to put them.
    CHARACTERS = 8
    NAME = 12
    ;; Where the registers are kept.
    SAVED = -$0C
.endenum

;; Copies a string of C's to one with its length before it.
;; In: 4(a7) = the arguments, as <UserNameFrame> has them
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc CopyUserName
    link a6,#0
    movem.l d7/a3-a4,-[a7]
    movea.l [UserNameFrame::CHARACTERS,a6],a4
    clr.b d7
    movea.l a4,a3
    NextCharacter:
    tst.b [a4]+
    beq Counted
    move.b d7,d0
    addq.b #1,d7
    cmpi.b #MOST_USER_CHARACTERS,d0
    blt NextCharacter
    Counted:
    cmpi.b #MOST_USER_CHARACTERS,d7
    blt Copy
    moveq #MOST_USER_CHARACTERS,d7
    Copy:
    move.l a3,-[a7]
    move.l [UserNameFrame::NAME,a6],d0
    addq.l #1,d0
    move.l d0,-[a7]
    ext.w d7
    ext.l d7
    move.l d7,-[a7]
    jsr [MoveBytes,pc]
    movea.l [UserNameFrame::NAME,a6],a0
    move.b d7,[a0]
    movem.l [UserNameFrame::SAVED,a6],d7/a3-a4
    unlk a6
    rts
.endproc

;; The frame of <GetProgram>.
.enum GetProgramFrame
    ;; The address of the tables' copies for the digest.
    COPIES = -$36
    REQUEST = -$32 ;; <UserRequest>
    ;; What the program gives: two longs, which aren't used.
    FIRST = -8
    SECOND = -4
    ;; The argument: the <AppleTalkStartVariable>s.
    VARIABLES = 8
    ;; Where the registers are kept.
    SAVED = -$3E
.endenum

;; Gets the server's program, checks it, and calls it to start. One that isn't the right one is given up.
;; In: 4(a7) = the argument, as <GetProgramFrame> has it
;; Out: d0 = 0, or an error, a word, d1-d2, a0-a1 = changed, and d4, a5 as by <GetServerProgram>
;; Keeps: d3, d5-d7, a2-a4, a6-a7
.proc GetProgram
    link a6,#GetProgramFrame::COPIES
    movem.l d7/a3,-[a7]
    movea.l [GetProgramFrame::VARIABLES,a6],a3
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[GetProgramFrame::REQUEST + UserRequest::SYSTEM,a6]
    pea [GetProgramFrame::REQUEST + UserRequest::NAME,a6]
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    pea [NetStartSettings::USER,a0]
    jsr [CopyUserName,pc]
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    tst.b [NetStartSettings::SECONDS,a0]
    addq.l #8,a7
    bne HaveSeconds
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    move.b #USUAL_SECONDS,[NetStartSettings::SECONDS,a0]
    HaveSeconds:
    pea [AppleTalkStartVariable::REPLY,a3]
    pea [AppleTalkStartVariable::SERVER,a3]
    pea [AppleTalkStartVariable::PROGRAM,a3]
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    moveq #0,d0
    move.b [NetStartSettings::LOOKS,a0],d0
    move.l d0,-[a7]
    pea [GetProgramFrame::REQUEST,a6]
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    move.w [NetStartSettings::SERVER,a0],d0
    ext.l d0
    move.l d0,-[a7]
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    moveq #0,d0
    move.b [NetStartSettings::SECONDS,a0],d0
    muls #TICKS_IN_SECOND,d0
    ext.l d0
    move.l d0,-[a7]
    jsr [GetServerProgram,pc]
    move.w d0,d7
    lea [$1C,a7],a7
    bne.w Done
    moveq #0,d0
    move.l d0,[GetProgramFrame::COPIES,a6]

    ; Makes the digest of all but the program's end.
    subq.l #4,a7
    move.l [AppleTalkStartVariable::PROGRAM,a3],-[a7]
    jsr [GetPointerSize,pc]
    move.l [a7]+,d0
    moveq #PROGRAM_END_BYTES,d1
    sub.l d1,d0
    move.l d0,-[a7]
    pea [AppleTalkStartVariable::DIGEST,a3]
    move.l [AppleTalkStartVariable::PROGRAM,a3],-[a7]
    pea [GetProgramFrame::COPIES,a6]
    jsr [FindHashTables,pc]
    move.l d0,-[a7]
    jsr [MakeDigest,pc]
    move.w d0,d7
    lea [$14,a7],a7
    beq HaveDigest
    move.w d7,d0
    bra Return

    ; Compares it.
    HaveDigest:
    move.l [GetProgramFrame::COPIES,a6],-[a7]
    jsr [DisposePointer,pc]
    subq.l #4,a7
    move.l [AppleTalkStartVariable::PROGRAM,a3],-[a7]
    jsr [GetPointerSize,pc]
    move.l [AppleTalkStartVariable::PROGRAM,a3],-[a7]
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    pea [NetStartSettings::PASSWORD,a0]
    pea [AppleTalkStartVariable::DIGEST,a3]
    jsr [CheckProgram,pc]
    move.w d0,d7
    lea [$10,a7],a7
    beq LookAtProgram
    move.l [AppleTalkStartVariable::PROGRAM,a3],-[a7]
    jsr [DisposePointer,pc]
    moveq #0,d0
    move.l d0,[AppleTalkStartVariable::PROGRAM,a3]
    move.w d7,d0
    bra Return
    LookAtProgram:
    tst.l [AppleTalkStartVariable::PROGRAM,a3]
    beq NoProgram
    pea [GetProgramFrame::SECOND,a6]
    pea [GetProgramFrame::FIRST,a6]
    move.l a3,-[a7]
    moveq #ProgramCall::START,d0
    move.l d0,-[a7]
    movea.l [AppleTalkStartVariable::PROGRAM,a3],a0
    jsr [a0]
    move.w d0,d7
    lea [$10,a7],a7
    bra Called
    NoProgram:
    moveq #ERROR_NO_PROGRAM,d7
    Called:
    tst.w d7
    beq Done
    move.w d7,d0
    bra Return
    Done:
    move.w d7,d0
    Return:
    movem.l [GetProgramFrame::SAVED,a6],d7/a3
    unlk a6
    rts
.endproc

;; The frame of <DoNetStartCall>.
.enum StartCallFrame
    ;; What the program gives: two longs. The first one is also the address of a part of the settings.
    FIRST = -8
    SECOND = -4
    ;; The arguments: the request, an <IoParam>, and the <AppleTalkStartVariable>s.
    REQUEST = 8
    VARIABLES = 12
    ;; Where the registers are kept.
    SAVED = -$14
.endenum

;; How many calls <DoNetStartCall> has, with one between them that it refuses.
START_CALLS = 5

;; Does a control call, <NetStartCall>. When <MOST_FAILURES> calls and one more have failed, it goes on without the
;; settings' <NetStartSettings::PASSWORD>, server and user, unless <KEEP_USER_BIT> is set there or no server was chosen.
;; That is only in memory: the clock chip keeps them.
;; In: 4(a7) = the arguments, as <StartCallFrame> has them
;; Out: d0 = 0, or an error, a word, d1-d2, a0-a1 = changed, and d4, a5 as by <GetServerProgram>
;; Keeps: d3, d5-d7, a2-a4, a6-a7
.proc DoNetStartCall
    link a6,#StartCallFrame::FIRST
    movem.l d7/a3-a4,-[a7]
    movea.l [StartCallFrame::REQUEST,a6],a4
    movea.l [StartCallFrame::VARIABLES,a6],a3
    move.w [AppleTalkStartVariable::RESULT,a3],d7
    tst.l [AppleTalkStartVariable::SETTINGS,a3]
    bne HaveSettings
    pea [AppleTalkStartVariable::SETTINGS,a3]
    jsr [GetNetStartSettings,pc]
    move.w d0,d7
    addq.l #4,a7
    beq HaveSettings
    move.w d7,d0
    bra.w Return
    HaveSettings:
    move.w [IoParam::CONTROL_CODE,a4],d0
    subq.w #1,d0
    bmi.w BadCall
    cmpi.w #START_CALLS - 1,d0
    bgt.w BadCall
    add.w d0,d0
    move.w [Calls,pc,d0.w],d0
    jmp [Calls - 2,pc,d0.w]

    ;; Where the calls' routines are, from the word before this.
    Calls:
    .dbyt Read - Calls + 2, Prepare - Calls + 2, Mount - Calls + 2, NoCall - Calls + 2, GiveVariables - Calls + 2

    ; <NetStartCall::READ>. The startup blocks come from the server's reply, which is shorter than what is asked for, so
    ; that the end of what is copied is whatever comes after the reply.
    Read:
    move.l a3,-[a7]
    jsr [GetProgram,pc]
    move.w d0,d7
    addq.l #4,a7
    bne CountFailures
    pea [AppleTalkStartVariable::REPLY + ServerReply::STARTUP_BLOCKS,a3]
    move.l [IoParam::BUFFER,a4],-[a7]
    move.l [IoParam::COUNT,a4],-[a7]
    jsr [MoveBytes,pc]
    bra CountFailures

    ; <NetStartCall::PREPARE>.
    Prepare:
    tst.l [AppleTalkStartVariable::PROGRAM,a3]
    beq NoProgram
    pea [StartCallFrame::SECOND,a6]
    pea [StartCallFrame::FIRST,a6]
    move.l a3,-[a7]
    moveq #ProgramCall::PREPARE,d0
    move.l d0,-[a7]
    movea.l [AppleTalkStartVariable::PROGRAM,a3],a0
    jsr [a0]
    move.w d0,d7
    lea [$10,a7],a7
    bra CountFailures
    NoProgram:
    moveq #ERROR_NO_PROGRAM,d7
    bra CountFailures

    ; <NetStartCall::MOUNT>.
    Mount:
    tst.l [AppleTalkStartVariable::PROGRAM,a3]
    beq NothingToMount
    pea [StartCallFrame::SECOND,a6]
    pea [StartCallFrame::FIRST,a6]
    move.l a3,-[a7]
    moveq #ProgramCall::MOUNT,d0
    move.l d0,-[a7]
    movea.l [AppleTalkStartVariable::PROGRAM,a3],a0
    jsr [a0]
    move.w d0,d7
    lea [$10,a7],a7
    bne CountFailures
    move.l [StartCallFrame::FIRST,a6],[IoParam::CONTROL_PARAMETERS,a4]
    move.l [StartCallFrame::SECOND,a6],[IoParam::CONTROL_PARAMETERS + 4,a4]
    bra CountFailures
    NothingToMount:
    moveq #ERROR_NO_PROGRAM,d7
    bra CountFailures
    NoCall:
    moveq #ERROR_START_CALL,d7
    bra CountFailures

    ; <NetStartCall::VARIABLES>.
    GiveVariables:
    move.l a3,[IoParam::CONTROL_PARAMETERS,a4]
    bra CountFailures
    BadCall:
    moveq #ERROR_START_CALL,d7
    CountFailures:
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    moveq #1 << KEEP_USER_BIT,d0
    and.b [NetStartSettings::FLAGS,a0],d0
    bne Counted
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    tst.w [NetStartSettings::SERVER,a0]
    beq Counted
    tst.w d7
    beq Counted
    move.w [AppleTalkStartVariable::FAILURES,a3],d0
    addq.w #1,[AppleTalkStartVariable::FAILURES,a3]
    cmpi.w #MOST_FAILURES,d0
    blt Counted
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    addq.l #NetStartSettings::PASSWORD,a0
    move.l a0,[StartCallFrame::FIRST,a6]
    addq.l #4,[StartCallFrame::FIRST,a6]
    move.l #NO_PASSWORD,[a0]
    movea.l [StartCallFrame::FIRST,a6],a0
    move.l #NO_PASSWORD,[a0]
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    clr.w [NetStartSettings::SERVER,a0]
    movea.l [AppleTalkStartVariable::SETTINGS,a3],a0
    clr.b [NetStartSettings::USER,a0]
    clr.w [AppleTalkStartVariable::FAILURES,a3]
    move.w d7,[AppleTalkStartVariable::ERROR,a3]
    Counted:
    move.w d7,d0
    Return:
    movem.l [StartCallFrame::SAVED,a6],d7/a3-a4
    unlk a6
    rts
.endproc

;; The place of `.MPP` in the unit table: its tenth.
MPP_UNIT = 9 * 4

;; Installs AppleTalk's drivers from resources, makes the variables of their links, and starts the one that the clock
;; chip's memory says, or LocalTalk if that says 0. For one that isn't there it starts none.
;; Out: d0-d4, a0-a3 = changed
;; Keeps: d5-d7, a4-a7
.proc LoadLinks
    bsr.w InstallAppleTalk
    bne.w Return
    bsr.w ReadLinkChoice
    moveq #1,d2
    moveq #LinkVariable::SIZE - LinkVariable::LINK,d0
    addi.w #LinkVariable::LINK,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne.w Return
    move.w d2,[a0]
    movea.l [ExpandedVariables].w,a1
    lea [EXPANDED_LINKS,a1],a1
    move.l a0,[a1]
    move.l d1,-[a7]

    ; The word before the routine that opens the driver `.MPP` has the place of the link's routine.
    movea.l [ExpandedVariables].w,a0
    movea.l [EXPANDED_LINKS,a0],a0
    lea [AppleTalkSendHook].w,a1
    movea.l [UTableBase].w,a2
    moveq #MPP_UNIT,d1
    movea.l [0,a2,d1.w],a2
    movea.l [a2],a2
    movea.l [a2],a2
    move.w [DriverHeader::OPEN,a2],d1
    move.w [-2,a2,d1.w],d1
    lea [0,a2,d1.w],a3
    move.l a3,d0
    Trap StripAddress
    move.l d0,[a1]

    ; What this call of it does isn't known.
    moveq #$10,d0
    jsr [2,a3]
    movea.l [ExpandedVariables].w,a3
    movea.l [EXPANDED_LINKS,a3],a3
    move.l [a7]+,d1
    tst.b d1
    bne Chosen
    bsr.w StartLocalLink
    bra Started
    Chosen:
    bsr.w StartChosenLink
    Started:
    lea [LinkVariable::LINK,a3],a3
    tst.l [LinkVariable::CHOSEN - LinkVariable::LINK,a3]
    bne Return
    bset #LINK_UNKNOWN_BIT,[LINK_FLAGS,a3]
    Return:
    rts
.endproc

;; Starts the chosen link, or LocalTalk if that fails. If there is no such link, <TryLink> gives no error, and none is
;; started.
;; In: d1 = what chose it, a long, a3 = <LinkVariable>
;; Out: d0-d3, a0-a3 = changed
;; Keeps: d4-d7, a4-a7
.proc StartChosenLink
    move.l d4,-[a7]
    moveq #-1,d4
    bsr.w TryLink
    move.l d1,[LinkVariable::CHOSEN,a3]
    tst.w d0
    beq Return
    bsr.w GoBackToLocalLink
    Return:
    move.l [a7]+,d4
    rts
.endproc

;; Forgets the chosen link, in the clock chip too, and starts LocalTalk.
;; Out: d0-d1, d4, a0-a3 = changed
;; Keeps: d2-d3, d5-d7, a4-a7
.proc GoBackToLocalLink
    moveq #0,d1
    bsr.w WriteLinkChoice
    bsr.w StartLocalLink
    movea.l [ExpandedVariables].w,a3
    movea.l [EXPANDED_LINKS,a3],a3
    clr.l [LinkVariable::CHOSEN,a3]
    move.w #1,[a3]
    rts
.endproc

;; Starts LocalTalk, if there is a link for it.
;; Out: d0-d1, d4, a0-a1 = changed
;; Keeps: d2-d3, d5-d7, a2-a7
.proc StartLocalLink
    move.w #LOCAL_LINK,d0
    bsr FindLink
    move.l a0,d0
    beq Return
    move.l #LOCAL_LINK_NAME,d1
    move.w #LOCAL_LINK_CHOICE,d1
    move.w #$FFFF,d4
    bsr StartLink
    Return:
    rts
.endproc

;; Finds a link's resource, in the ROM too.
;; In: d0 = its number, a word
;; Out: a0 = its handle, or 0, d0 = changed
;; Keeps: d1-d7, a1-a7
.proc FindLink
    move.l d2,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    subq.w #4,a7
    move.l #LINK_TYPE,-[a7]
    move.w d0,-[a7]
    Trap GetResource
    movea.l [a7]+,a0
    move.l [a7]+,d2
    rts
.endproc

;; Calls a link to start.
;; In: a0 = its handle, d1 = what chose it, a long, d4 = a word, of which one below 0 goes to it as 0
;; Out: d0 = 0, or its error, a word, zero = set for 0, d1 = what it gives there
;; Keeps: d2-d4, a0, a2-a3
.proc StartLink
    movem.l d2-d4/a0/a2-a3,-[a7]
    movea.l a0,a3
    movea.l [a0],a0
    tst.w d4
    bpl Call
    moveq #0,d4
    Call:
    moveq #LinkCall::START,d0
    jsr [2,a0]
    movem.l [a7]+,d2-d4/a0/a2-a3
    tst.w d0
    rts
.endproc

;; Starts the chosen link, and keeps in the clock chip what it gives for itself if that is something else.
;; In: d1 = what chose it, a long, d4 = a word below 0, or another one to try it only
;; Out: d0 = 0, also if there is no such link, or an error, a word, d1-d3, a0-a1 = changed
;; Keeps: d4-d7, a2-a7
.proc TryLink
    moveq #0,d2
    clr.w d0
    move.b d1,d0
    bsr FindLink
    move.l a0,d0
    beq Return
    move.l d1,d3
    bsr StartLink
    beq StartedLink
    Failed:
    move.w d0,d2
    bra Return
    StartedLink:
    bsr EndTrial
    bne Failed
    cmp.l d1,d3
    beq NothingNew
    bsr.w WriteLinkChoice
    NothingNew:
    moveq #0,d0
    nop
    Return:
    tst.w d0
    rts
.endproc

;; Ends the link again if it was only to be tried and gave something else for itself. No one asks for that.
;; In: a0 = its handle, d1 = what it gave, d3 = what chose it, longs, d4 = as for <TryLink>
;; Out: zero = set if the link stays, d0 = 0 then, d1 = with the low byte of D3, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc EndTrial
    moveq #0,d0
    move.b d3,d1
    tst.w d4
    bmi Return
    cmp.l d1,d3
    beq Return
    movea.l [a0],a0
    bsr.w StopLink
    moveq #-1,d0
    Return:
    tst.w d0
    rts
.endproc

;; Calls a link to end.
;; In: a0 = its address
;; Keeps: d0-d3, a0-a3
.proc StopLink
    movem.l d0-d3/a0-a3,-[a7]
    moveq #LinkCall::STOP,d0
    jsr [2,a0]
    movem.l [a7]+,d0-d3/a0-a3
    rts
.endproc

;; Installs AppleTalk's drivers `.ATP` and `.MPP` from the resources.
;; Out: zero = set if both are there, d0-d3, a0-a1 = changed
;; Keeps: d4-d7, a2-a7
.proc InstallAppleTalk
    moveq #ATP_REFERENCE,d3
    bsr InstallResourceDriver
    bne Failed
    moveq #MPP_REFERENCE,d3
    bsr InstallResourceDriver
    bne Failed
    moveq #0,d0
    rts
    Failed:
    moveq #-1,d0
    rts
.endproc

;; Installs a driver from the resource with the number of its place in the unit table. When there is no such resource,
;; it goes to address 0: it leaves the handle on the stack, where the return address should be.
;; In: d3 = the driver's reference number, a word
;; Out: zero = set, d0 = 0, d1-d3, a0-a1 = changed
;; Keeps: d4-d7, a2-a7
.proc InstallResourceDriver
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    subq.w #4,a7
    move.l #DRIVER_TYPE,-[a7]
    move.w d3,-[a7]
    not.w [a7]
    Trap GetResource
    movea.l [a7]+,a0
    move.l a0,-[a7]
    move.l a0,d0
    beq InstallAppleTalk::Failed
    move.w d3,d0
    Trap DrvrInstall, IN_SYSTEM
    movea.l [UTableBase].w,a0
    not.w d3
    lsl.w #2,d3
    movea.l [0,a0,d3.w],a0
    movea.l [a0],a0
    movea.l [a7]+,a1
    move.l [a1],[a0]
    movea.l [a0],a1
    move.b [a1],[DeviceEntry::FLAGS,a0]
    bclr #IN_HEAP_BIT,[DeviceEntry::STATE,a0]
    moveq #0,d0
    rts
.endproc

;; Reads which link was chosen from the clock chip's memory, if it is a chip with 256 bytes.
;; Out: d1 = it, a long, or 0, d0, d2, a0 = changed
;; Keeps: d3-d7, a1-a7
.proc ReadLinkChoice
    clr.l -[a7]
    btst #MORE_SETTINGS_BIT + 8,[HardwareFlags].w
    beq Return
    movea.l a7,a0
    move.l #LINK_CHOICE_PLACE,d0
    Trap ReadMoreSettings
    Return:
    move.l [a7]+,d1
    rts
.endproc

;; Writes which link is chosen to the clock chip's memory.
;; In: d1 = it, a long
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc WriteLinkChoice
    move.l a0,-[a7]
    move.l d1,-[a7]
    movea.l a7,a0
    move.l #LINK_CHOICE_PLACE,d0
    Trap WriteMoreSettings
    addq.w #4,a7
    movea.l [a7]+,a0
    rts
.endproc
