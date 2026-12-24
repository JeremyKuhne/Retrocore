; retrocore: style=strict
;; Macintosh SE ROM: AppleTalk's sessions with file servers ($437020-$437A27)
;;
;; The driver .XPP, resource 'DRVR' 40. A program opens a session with a server, sends it commands and data, and gets
;; its replies: the workstation's side of the AppleTalk <Session> Protocol. The driver also takes the commands of the
;; AppleTalk Filing Protocol, of which it knows a few: it opens a session to log in, closes it to log out, and divides
;; long reads and writes among several commands. The server does all the others.
;;
;; Everything goes through the driver .ATP (SeRom.Atp.asm), without waiting: <CallAtp> gets a routine that goes on when
;; the call is done. Each session has a record that the program gives, <Session>, with parameter blocks for
;; its own calls, and each command has another one behind its parameters (<XppCall::REQUEST>).
;;
;; A server closes a session, asks for the data of a write, or asks for attention with a request of its own, which the
;; session always waits for (<TakeSessionRequest>). Every 30 seconds the driver sends one that needs no answer, to say
;; that it is still there. If nothing at all is heard of the server for 2 minutes, the session ends (<EndDeadSession>).
;;
;; The Macintosh Plus's ROM doesn't have this driver. *Inside Macintosh*, Volume V (INSIDEMAC5), lists the calls.

;; The driver's variables, as offsets.
.enum XppVariable
    ;; The driver's <DeviceEntry>.
    ENTRY = 0
    ;; What the next session's number has in its high byte: a byte.
    NEXT_NUMBER = 4
    ;; How many sessions there can be, <XPP_SESSIONS>: a byte.
    PLACES = 6
    ;; The addresses of the sessions' <Session>s, or 0.
    SESSIONS = 8
    ;; How many bytes the variables have.
    SIZE = SESSIONS + 10 * 4
.endenum

;; How many sessions there can be.
XPP_SESSIONS = 10

;; A session's record, in memory of the program's: as offsets.
.enum Session
    ;; What the server last asked for attention with, or 0: a word.
    ATTENTION = 0
    ;; One of <SessionState>: a byte.
    STATE = 2
    ;; The server's number for the session: a byte.
    ID = 3
    ;; The driver's number for it: its place in <XppVariable::SESSIONS>, as an offset, in the low byte, and a count
    ;; in the high byte: a word.
    NUMBER = 4
    ;; The session's socket here: a byte.
    SOCKET = 6
    ;; The server's socket for new sessions: a byte. Nothing uses it.
    LISTENER = 7
    ;; The server's network, node and socket for this session.
    SERVER = 8
    ;; The number of the next command: a word.
    NEXT_COMMAND = 12
    ;; How many bytes of a write's data the server has room for: a word.
    ROOM = 14
    ;; A parameter block for .ATP: the request that is sent every 30 seconds.
    TICKLE = $10
    ;; One that opens the session, and then waits for the server's requests.
    REQUEST = $42
    ;; The <Task> that ends the session, <EndDeadSession>.
    TASK = $74
    ;; The first of the session's calls that aren't done, or 0. Each leads to the one before it.
    CALLS = $82
    ;; An <AnswerBuffer> for the answers to the requests that open and close the session.
    ANSWER = $86
    ;; A parameter block for .ATP that ends the one at <Session::TICKLE>.
    ENDING = $86
    ;; The program's routine for the server's attention, or 0.
    ROUTINE = $B8
    ;; How many bytes this has.
    ;; Also: scbMemSize (INSIDEMAC5)
    SIZE = $C0
.endenum

;; How many words of a <Session> are cleared at first.
CLEARED_WORDS = 93

;; What state a session is in: <Session::STATE>.
.enum SessionState
    ;; The server hasn't agreed yet.
    OPENING = 1
    ;; Commands can be sent.
    OPEN = 2
    ;; The program has given up opening it.
    CANCELED = 3
    ;; The program or the server closes it.
    CLOSING = 5
    ;; The server has closed it, or isn't heard any more.
    ENDED = 6
.endenum

;; The first of the four bytes with a request, between a workstation and a server. The second has <Session::ID>, or to
;; open a session this side's socket, or 0 to get the status. The last two are a command's number or a value.
.enum SessionMessage
    ;; Closes the session.
    ;; Also: aspCloseSess (INSIDEMAC5)
    CLOSE = 1
    ;; Sends a command.
    ;; Also: aspCommand (INSIDEMAC5)
    COMMAND = 2
    ;; Asks for the server's status.
    ;; Also: aspGetStat (INSIDEMAC5)
    GET_STATUS = 3
    ;; Opens a session.
    ;; Also: aspOpenSess (INSIDEMAC5)
    OPEN = 4
    ;; Says that this side is still there.
    ;; Also: aspTickle (INSIDEMAC5)
    TICKLE = 5
    ;; Sends a command that has data to write.
    ;; Also: aspWrite (INSIDEMAC5)
    WRITE = 6
    ;; From a server: asks for a write's data.
    ;; Also: aspDataWrite (INSIDEMAC5)
    SEND_DATA = 7
    ;; From a server: asks for attention.
    ;; Also: aspAttention (INSIDEMAC5)
    ATTENTION = 8
.endenum

;; The version of the protocol.
;; Also: aspVersion (INSIDEMAC5)
SESSION_VERSION = $0100

;; The codes of the driver's control calls.
.enum XppControl
    ;; Closes all sessions.
    ;; Also: closeAll (INSIDEMAC5)
    CLOSE_ALL = 247
    ;; Gives up opening a session.
    ;; Also: abortOS (INSIDEMAC5)
    CANCEL_OPEN = 248
    ;; Gets how long commands and data can be, and how many sessions there can be.
    ;; Also: getParms (INSIDEMAC5)
    GET_LIMITS = 249
    ;; Does a command of the AppleTalk Filing Protocol, <AfpCommand>.
    ;; Also: afpCall (INSIDEMAC5)
    AFP_COMMAND = 250
    ;; Gets a server's status, without a session.
    ;; Also: getStatus (INSIDEMAC5)
    GET_STATUS = 251
    ;; Sends a command and data, and gets a reply.
    ;; Also: userWrite (INSIDEMAC5)
    WRITE = 252
    ;; Sends a command and gets a reply.
    ;; Also: userCommand (INSIDEMAC5)
    COMMAND = 253
    ;; Closes a session.
    ;; Also: closeSess (INSIDEMAC5)
    CLOSE = 254
    ;; Opens a session.
    ;; Also: openSess (INSIDEMAC5)
    OPEN = 255
.endenum

;; How many bytes a parameter block for .ATP has.
;; Also: ioQElSize (INSIDEMAC5)
ATP_CALL_BYTES = 50

;; The parameters of the driver's calls, as offsets. Not all calls have all of them.
.enum XppCall
    ;; For <XppControl::AFP_COMMAND>, how many bytes have been read or written so far, in <IoParam::ROUTINE>'s place.
    DONE_COUNT = 8
    ;; The server's four bytes with its reply: for a command of the filing protocol, its result.
    ;; Also: cmdResult (INSIDEMAC5)
    REPLY_BYTES = $12
    ;; $FF while an <XppControl::AFP_COMMAND> is worked on, in the high byte of <IoParam::CONTROL_CODE>: a byte.
    IS_AFP = $1A
    ;; Which of <XppControl> the call is, or for an <XppControl::AFP_COMMAND> which one is made of it now: a byte.
    KIND = $1B
    ;; The session's number, <Session::NUMBER>.
    ;; Also: sessRefnum (INSIDEMAC5)
    SESSION = $1C
    ;; For <XppControl::CANCEL_OPEN>, the address of the <Session>.
    ;; Also: abortSCBPtr (INSIDEMAC5)
    OPENING = $1C
    ;; From <XppControl::GET_LIMITS>: how many bytes a command can have, and how many a reply or the data to write.
    ;; Also: aspMaxCmdSize (INSIDEMAC5)
    MOST_COMMAND = $1C
    ;; Also: aspQuantumSize (INSIDEMAC5)
    MOST_DATA = $1E
    ;; And how many sessions there can be: words.
    ;; Also: numSesss (INSIDEMAC5)
    MOST_SESSIONS = $20
    ;; After how many seconds a request is sent again: a byte.
    ;; Also: aspTimeout (INSIDEMAC5)
    SECONDS = $1E
    ;; How often it is, to open a session or to get the status: a byte. A command is sent until there is an answer.
    ;; Also: aspRetry (INSIDEMAC5)
    TRIES = $1F
    ;; The server's network, node and socket, to open a session or to get the status.
    ;; Also: serverAddr (INSIDEMAC5)
    SERVER = $20
    ;; To open a session: the address for its <Session>, and of the program's routine for attention, or 0.
    ;; Also: scbPointer (INSIDEMAC5)
    RECORD = $24
    ;; Also: attnRoutine (INSIDEMAC5)
    ROUTINE = $28
    ;; The command: how many bytes it has, a word, and their address.
    ;; Also: cbSize (INSIDEMAC5)
    COMMAND_LENGTH = $20
    ;; Also: cbPtr (INSIDEMAC5)
    COMMAND = $22
    ;; The reply: how many bytes there is room for, and then how many it has, a word, and the address.
    ;; Also: rbSize (INSIDEMAC5)
    REPLY_LENGTH = $26
    ;; Also: rbPtr (INSIDEMAC5)
    REPLY = $28
    ;; The data to write: how many bytes there are, and then how many were sent, a word, and the address.
    ;; Also: wdSize (INSIDEMAC5)
    DATA_LENGTH = $2C
    ;; Also: wdPtr (INSIDEMAC5)
    DATA = $2E
    ;; To log in: the server's address, the address for the <Session>, and the routine for attention.
    ;; Also: afpAddrBlock (INSIDEMAC5)
    LOGIN_SERVER = $2C
    ;; Also: afpSCBPtr (INSIDEMAC5)
    LOGIN_RECORD = $30
    ;; Also: afpAttnRoutine (INSIDEMAC5)
    LOGIN_ROUTINE = $34
    ;; Memory for the driver: the parameter block, <AtpRequest>, that sends the command.
    ;; Also: ccbStart (INSIDEMAC5)
    REQUEST = $32
    ;; And the <AnswerBuffer>s for the reply. For a write, an <AtpAnswer> with the data and its <AnswerBuffer>s follow.
    BUFFERS = REQUEST + ATP_CALL_BYTES
.endenum

;; The commands of the AppleTalk Filing Protocol that the driver does something about. A command's first byte has it.
.enum AfpCommand
    ;; Gets the server's name and what it can do: only <XppControl::GET_STATUS> does.
    ;; Also: getSrvrInfo (INSIDEMAC5)
    GET_SERVER_INFORMATION = 15
    ;; Opens a session and logs in.
    ;; Also: afpLogin (INSIDEMAC5)
    LOG_IN = 18
    ;; Goes on with that.
    ;; Also: afpContLogin (INSIDEMAC5)
    CONTINUE_LOG_IN = 19
    ;; Ends the session.
    ;; Also: afpLogout (INSIDEMAC5)
    LOG_OUT = 20
    ;; Reads from a file.
    ;; Also: afpRead (INSIDEMAC5)
    READ = 27
    ;; Writes to a file.
    ;; Also: afpWrite (INSIDEMAC5)
    WRITE = 33
    ;; This and all above it have data to write.
    ;; Also: afpUseWrite (INSIDEMAC5)
    FIRST_WRITE = $C0
    ;; Not a command.
    NONE = $FF
.endenum

;; What the commands to read and write have, as offsets.
.enum AfpTransfer
    ;; For a write, bit 7 is set if <AfpTransfer::OFFSET> is from the file's end: a byte.
    ;; Also: startEndFlag (INSIDEMAC5)
    FROM_END = 1
    ;; Where to start.
    ;; Also: rwOffset (INSIDEMAC5)
    OFFSET = 4
    ;; How many bytes there are to read or write, and at the end how many were.
    ;; Also: reqCount (INSIDEMAC5)
    COUNT = 8
    ;; For a read, bit 7 is set if it ends at a character, <AfpTransfer::LAST_CHARACTER>: a byte.
    ;; Also: newLineFlag (INSIDEMAC5)
    HAS_LAST = 12
    ;; Also: newLineChar (INSIDEMAC5)
    LAST_CHARACTER = 13
.endenum

;; The server's result of a command to log in when there is more to do, a word.
LOG_IN_CONTINUES = -5001

;; The bit of <PortBUse> for this driver.
;; Also: XPPLoadedBit (INSIDEMAC5)
XPP_OPEN_BIT = 5

;; The driver's version, which goes into its <DeviceEntry>.
XPP_VERSION = 5

;; How many bytes a reply or the data of a write has at the most.
;; Also: QuantumSize (INSIDEMAC5)
MOST_SESSION_BYTES = MOST_ATP_BYTES * MOST_ANSWERS

;; After how many ticks a session that nothing is heard of ends: 2 minutes.
SESSION_TICKS = 120 * TICKS_IN_SECOND

;; How many seconds there are between the requests that only say that this side is still there.
TICKLE_SECONDS = 30

;; The result when a reply is longer than there is room for.
;; Also: aspBufTooSmall (INSIDEMAC5)
ERROR_REPLY_ROOM = -1067

;; The result when there are too many sessions already.
;; Also: aspNoMoreSess (INSIDEMAC5)
ERROR_MANY_SESSIONS = -1068

;; The result when the server doesn't answer.
;; Also: aspNoServers (INSIDEMAC5)
ERROR_NO_SERVER = -1069

;; The result for a session that isn't open, or if a server has a result above 0.
;; Also: aspParamErr (INSIDEMAC5)
ERROR_SESSION = -1070

;; The result for a session that is being closed.
;; Also: aspSessClosed (INSIDEMAC5)
ERROR_SESSION_CLOSING = -1072

;; The result of a command that is too long.
;; Also: aspSizeErr (INSIDEMAC5)
ERROR_LONG_COMMAND = -1073

;; The result for a command of the filing protocol that has no bytes, or can't be one.
;; Also: afpParmError (INSIDEMAC5)
ERROR_AFP_COMMAND = -5019

    RomBlock 10, XppDriver, ButtonDefinition

;; The driver .XPP, from its <DriverHeader> on.
XppDriver:
    DriverStart XppDriver, RomDriver::CONTROLS, OpenXpp, XppNotDone, ControlXpp, XppNotDone, CloseXpp
    .byte 4, ".XPP", 0, XPP_VERSION, 0

;; Opens the driver: makes its variables and marks it as open in <PortBUse>. If it is open already, it does nothing. The
;; first time it also makes the <XppMaster>, which stays.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, <ERROR_PORT_IN_USE> if AppleTalk isn't open, or an error of <NewHandleRoutine>'s or <NewPtrRoutine>'s,
;;     a word, zero = set for 0, d1, a0, a2 = changed
.proc OpenXpp
    movea.l [XppHandle].w,a0
    move.l a0,d1
    addq.l #1,d1
    bne HasMaster
    moveq #XppMaster::SIZE,d0
    Trap NewHandle, IN_SYSTEM | CLEAR
    bne Done
    move.l a0,[XppHandle].w
    HasMaster:
    movea.l [a0],a2
    tst.l [a2]
    bne IsOpen

    ; The port must be AppleTalk's.
    moveq #ERROR_PORT_IN_USE,d0
    move.b [PortBUse].w,d1
    bmi Done
    andi.b #$0F,d1
    subq.b #USE_APPLETALK,d1
    bne Done
    bset #XPP_OPEN_BIT,[PortBUse].w
    movea.l a0,a2
    moveq #XppVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne Done
    movea.l [a2],a2
    move.l a0,[a2]
    move.b #XPP_VERSION,[DeviceEntry::REQUESTS + 1,a1]
    move.b #XPP_SESSIONS,[XppVariable::PLACES,a0]
    move.l a1,[a0]
    IsOpen:
    moveq #0,d0
    Done:
    rts
.endproc

;; The driver's control calls, <XppControl>.
;; In: a0 = the parameter block, <XppCall>, a1 = the driver's <DeviceEntry>
.proc ControlXpp
    bsr CallXppHook
    move.w [IoParam::CONTROL_CODE,a0],d2
    subq.w #1,d2
    bne NotKill ; <CONTROL_KILL> doesn't finish anything.
    rts
    NotKill:
    moveq #ERROR_CONTROL,d0
    subi.w #XppControl::CLOSE_ALL - 1,d2
    blt.w EndXppCall
    cmpi.w #XppControl::OPEN - XppControl::CLOSE_ALL,d2
    bgt.w EndXppCall
    add.w d2,d2
    lea [XppRoutines,pc],a3
    adda.w d2,a3
    movea.w [a3],a3
    lea [XppDriver,pc],a2
    adda.l a2,a3
    jmp [a3]
.endproc

;; The routines for <XppControl>, as offsets from the driver's start. Each gets the <XppCall> in A0, the driver's
;; <DeviceEntry> in A1, and <ERROR_CONTROL> in D0.
XppRoutines:
    .dbyt CloseAllSessions - XppDriver, CancelOpening - XppDriver, GetSessionLimits - XppDriver
    .dbyt CallAfp - XppDriver, GetServerStatus - XppDriver, SendSessionCommand - XppDriver
    .dbyt SendSessionCommand - XppDriver, CloseSession - XppDriver, OpenSession - XppDriver

;; Calls the routine at <XppMaster::XPP_HOOK>, if there is one.
;; Out: d3, a2 = changed
.proc CallXppHook
    movea.l [XppHandle].w,a2
    movea.l [a2],a2
    move.l [XppMaster::XPP_HOOK,a2],d3
    beq Done
    movea.l d3,a2
    jsr [a2]
    Done:
    rts
.endproc

;; Closes the driver, unless there is a session. The memory of its variables isn't given back.
;; Out: d0 = 0, or <ERROR_CLOSE> if there is a session, a long, a1-a2 = changed
.proc CloseXpp
    bsr.w GetAnySession
    bne NoSession
    moveq #ERROR_CLOSE,d0
    rts
    NoSession:
    bclr #XPP_OPEN_BIT,[PortBUse].w
    movea.l [XppHandle].w,a2
    movea.l [a2],a2
    clr.l [a2]
    moveq #0,d0
    rts
.endproc

;; Closes all sessions: <XppControl::CLOSE_ALL>. <EndSession> comes back here after each.
.proc CloseAllSessions
    bsr.w GetAnySession
    bne.w EndXppCallWell
    move.b #SessionState::CLOSING,[Session::STATE,a2]
    bra.w EndSession
.endproc

;; Gives up opening a session: <XppControl::CANCEL_OPEN>. It works only once the request to open it has been sent. The
;; call to open it ends with <ERROR_REQUEST_ENDED>.
.proc CancelOpening
    movea.l [XppCall::OPENING,a0],a2
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    movea.l [Session::CALLS,a2],a1
    move.l a1,d0
    beq NothingToCancel
    cmpi.b #XppControl::OPEN,[XppCall::KIND,a1]
    bne NothingToCancel
    lea [Session::REQUEST,a2],a1
    cmpi.w #AtpControl::OPEN_SOCKET,[IoParam::CONTROL_CODE,a1]
    beq NothingToCancel
    move.b #SessionState::CANCELED,[Session::STATE,a2]
    move [a7]+,sr
    lea [Session::TICKLE,a2],a0
    lea [EndXppCallWell,pc],a3
.endproc

;; Ends a request that the driver .ATP has sent, and doesn't wait.
;; In: a0 = a parameter block for this, a1 = the request's, a3 = where to go on, as for <CallAtp>
;; Out: d0 = changed, and if the driver isn't open, what that routine changes
.proc EndAtpRequest
    move.l a1,[AtpAnswer::CALL,a0]
    move.w #AtpControl::END_ANY_REQUEST,d0
.endproc

;; Calls the driver .ATP without waiting. If the driver isn't open, it goes on at once, with the error.
;; In: a0 = the parameter block, d0 = one of <AtpControl>, a word, a3 = where to go on when the call is done, or 0. That
;;     routine gets the parameter block in A0 and the result in D0 and the flags, and can change D0-D3 and A0-A3.
;; Out: d0 = changed, and if the driver isn't open, what that routine changes
.proc CallAtp
    move.w d0,[IoParam::CONTROL_CODE,a0]
    move.l a3,[IoParam::COMPLETION,a0]
    move.w #ATP_REFERENCE,[IoParam::REFERENCE,a0]
    Trap Control, ASYNCHRONOUS
    beq Done
    cmpi.w #ERROR_NOT_OPEN,d0
    beq NotOpen
    cmpi.w #ERROR_BAD_UNIT,d0
    beq NotOpen
    Done:
    rts
    NotOpen:
    tst.l [IoParam::COMPLETION,a0]
    beq Done
    tst.w d0
    jmp [a3]
.endproc

;; The end of <CancelOpening> when there is nothing to give up.
;; In: (a7) = the status register
.proc NothingToCancel
    move [a7]+,sr
    move.w #ERROR_NO_TRANSACTION,d0
    bra EndXppCall
.endproc

;; Gets how long commands and data can be, and how many sessions there can be: <XppControl::GET_LIMITS>.
.proc GetSessionLimits
    move.w #MOST_ATP_BYTES,[XppCall::MOST_COMMAND,a0]
    move.w #MOST_SESSION_BYTES,[XppCall::MOST_DATA,a0]
    bsr.w GetXppVariables
    moveq #0,d0
    move.b [XppVariable::PLACES,a1],d0
    move.w d0,[XppCall::MOST_SESSIONS,a0]
.endproc

;; Ends the driver's call without an error.
.proc EndXppCallWell
    moveq #0,d0
.endproc

;; Ends the driver's call.
;; In: d0 = the result, a word
.proc EndXppCall
    bsr.w GetXppVariables
    movea.l [a1],a1
    movea.l [JIODone].w,a0
    jmp [a0]
.endproc

;; Ends the driver's call, with the code that the program gave it. For a command of the filing protocol that goes on
;; that is a mistake, as its call isn't the driver's request any more, and then never ends.
;; In: a0 = the <XppCall>, d0 = the result, a word
.proc RefuseXppCall
    tst.b [XppCall::IS_AFP,a0]
    bpl EndXppCall
    move.w #XppControl::AFP_COMMAND,[IoParam::CONTROL_CODE,a0]
    bra EndXppCall
.endproc

;; Opens a session: <XppControl::OPEN>.
.proc OpenSession
    movea.l [XppCall::RECORD,a0],a2
    move.l [XppCall::SERVER,a0],d3
    move.l [XppCall::ROUTINE,a0],d2

    ;; To log in, too.
    ;; In: a0 = the <XppCall>, a2 = where to make the <Session>, d2 = the program's routine for attention, or 0,
    ;;     d3 = the server's address
    FromAfp:
    bsr.w AddSession
    bne RefuseXppCall
    move.b #SessionState::OPENING,[Session::STATE,a2]
    move.l d2,[Session::ROUTINE,a2]
    move.w d1,[XppCall::SESSION,a0]
    move.l d3,[Session::SERVER,a2]
    move.b d3,[Session::LISTENER,a2]
    move.l a0,[Session::CALLS,a2]
    bsr.w TakeXppCall
    lea [Session::REQUEST,a2],a0
    move.w #AtpControl::OPEN_SOCKET,d0
    lea [SocketOpened,pc],a3
    bra.w CallAtp

    ; The server gets a request with this side's socket and the protocol's version.
    SocketOpened:
    lea [-Session::REQUEST,a0],a2
    bmi.w Failed
    move.b [AtpAnswer::SOCKET,a0],[Session::SOCKET,a2]
    lea [AtpRequest::MISSING,a0],a3
    move.w #1 << ATP_ONCE_BIT,[a3]+
    move.l [Session::SERVER,a2],[a3]+
    clr.w [a3]+
    clr.l [a3]+
    lea [Session::ANSWER,a2],a1
    move.l a1,[a3]+
    move.b #1,[a3]+
    movea.l [Session::CALLS,a2],a1
    move.b [XppCall::SECONDS,a1],[a3]
    addq.w #AtpRequest::TRIES - AtpRequest::SECONDS,a3
    move.b [XppCall::TRIES,a1],[a3]+
    lea [AtpRequest::USER_BYTES,a0],a1
    move.b #SessionMessage::OPEN,[a1]+
    move.b [Session::SOCKET,a2],[a1]+
    move.w #SESSION_VERSION,[a1]+
    lea [ServerAnswered,pc],a3
    move.w #AtpControl::SEND_REQUEST,d0
    bra.w CallAtp

    ; Its answer's four bytes are its socket for the session, the session's ID, and a result.
    ServerAnswered:
    lea [-Session::REQUEST,a0],a2
    bmi NotOpened
    move.w #ERROR_REQUEST_ENDED,d0
    cmpi.b #SessionState::CANCELED,[Session::STATE,a2]
    beq NotOpened
    lea [Session::ANSWER + AnswerBuffer::SIZE,a2],a1
    move.w -[a1],d0
    beq Opened
    bmi NotOpened
    move.w #ERROR_SESSION,d0
    NotOpened:
    cmpi.w #ERROR_REQUEST_FAILED,d0
    bne ErrorSet
    move.w #ERROR_NO_SERVER,d0
    ErrorSet:
    move.b [Session::SOCKET,a2],[AtpAnswer::SOCKET,a0]
    move.w d0,[Session::ANSWER,a2]
    move.w #AtpControl::CLOSE_SOCKET,d0
    lea [SocketClosed,pc],a3
    bra.w CallAtp
    SocketClosed:
    lea [-Session::REQUEST,a0],a2
    move.w [Session::ANSWER,a2],d0
    Failed:
    move.w d0,d1
    bsr.w ForgetSession
    move.w d1,d0
    bra EndOpening

    ; It waits for the server's requests, says every 30 seconds that it is there, and ends after 2 minutes of silence.
    Opened:
    move.b -[a1],[Session::ID,a2]
    move.l [Session::SERVER,a2],d3 ; With the server's socket for new sessions, which gets those requests.
    move.b -[a1],[Session::SERVER + 3,a2]
    move.b [Session::SOCKET,a2],[AtpAnswer::SOCKET,a0]
    lea [Session::ROOM,a2],a3
    move.l a3,[AtpAnswer::DATA,a0]
    bsr.w AwaitSessionRequest
    lea [Session::TICKLE,a2],a0
    lea [AtpAnswer::SOCKET,a0],a3
    move.b [Session::SOCKET,a2],[a3]+
    clr.b [a3]+
    move.l d3,[a3]+
    clr.w [a3]+
    clr.l [a3]+
    clr.l [a3]+
    move.w #TICKLE_SECONDS,[a3]+ ; No packets are wanted.
    move.w #$FF00 | TRY_FOREVER,[a3]+
    lea [AtpRequest::USER_BYTES,a0],a3
    move.b #SessionMessage::TICKLE,[a3]+
    move.b [Session::ID,a2],[a3]+
    clr.w [a3]+
    move.w #AtpControl::SEND_REQUEST_FROM,d0
    suba.l a3,a3
    bsr.w CallAtp
    lea [Session::TASK + Task::TYPE,a2],a0
    move.w #VERTICAL_BLANKING_TASK,[a0]+
    lea [EndDeadSession,pc],a3
    move.l a3,[a0]+
    move.w #SESSION_TICKS,[a0]
    lea [Session::TASK,a2],a0
    Trap VInstall
    moveq #0,d0
    move.b #SessionState::OPEN,[Session::STATE,a2]
    EndOpening:
    movea.l [Session::CALLS,a2],a0
.endproc

;; Takes a call out of its session's list and finishes it.
;; In: a0 = the <XppCall>, a2 = the <Session>, d0 = the result, a word
.proc FinishSessionCall
    move.l a1,-[a7]
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    lea [Session::CALLS,a2],a1
    NextCall:
    cmpa.l [a1],a0
    beq Found
    movea.l [a1],a1
    bra NextCall
    Found:
    move.l [a0],[a1]
    move [a7]+,sr
    movea.l [a7]+,a1
.endproc

;; Finishes a call that isn't in a session's list any more. One of the filing protocol may have more to do.
;; In: a0 = the <XppCall>, a2 = its <Session>, d0 = the result, a word
.proc FinishXppCall
    tst.w [IoParam::CONTROL_CODE,a0]
    bmi.w CallAfp::GoOn
.endproc

;; Gives a call its result, and calls the program's routine if it has one.
;; In: a0 = the <XppCall>, d0 = the result, a word
;; Keeps: d1-d3, a0-a3
.proc GiveXppResult
    movem.l d1-d3/a0-a3,-[a7]
    move.w d0,[IoParam::RESULT,a0]
    move.l [IoParam::COMPLETION,a0],d1
    beq Done
    movea.l d1,a1
    tst.w d0
    jsr [a1]
    Done:
    movem.l [a7]+,d1-d3/a0-a3
    rts
.endproc

;; Closes a session: <XppControl::CLOSE>.
.proc CloseSession
    move.w [XppCall::SESSION,a0],d1
    bsr.w FindSession
    bne.w RefuseXppCall
    move.b #SessionState::CLOSING,[Session::STATE,a2]
    bsr.w TakeXppCall
    bsr.w AddSessionCall
.endproc

;; Ends a session: tells the server, unless <Session::STATE> is <SessionState::ENDED>, gives up its calls, closes its
;; socket, and calls the program's routine for attention. Unless the state is that, it then finishes the call to close
;; the session, or if there is none, goes on with <CloseAllSessions>.
;; In: a2 = the <Session>
.proc EndSession
    lea [Session::TASK,a2],a0
    Trap VRemove

    ;; The same after the task has gone.
    ;; In: a2 = the <Session>
    TaskGone:
    lea [TickleEnded,pc],a3
    lea [Session::ENDING,a2],a0
    lea [Session::TICKLE,a2],a1
    bra.w EndAtpRequest

    ; The server is told, and once more a second later if it doesn't answer.
    TickleEnded:
    lea [-Session::ENDING,a0],a2
    movea.l a0,a1
    lea [Session::TICKLE,a2],a0
    cmpi.b #SessionState::ENDED,[Session::STATE,a2]
    beq EndCalls
    lea [AtpRequest::MISSING,a0],a3
    clr.w [a3]+
    move.l [Session::SERVER,a2],[a3]+
    clr.w [a3]+
    clr.l [a3]+
    move.l a1,[a3]+
    clr.w [a1]+ ; The <AnswerBuffer> has no room for data.
    clr.l [a1]+
    move.b #1,[a3]+
    move.b #1,[a3]+
    move.w #1,[a3]+
    lea [AtpRequest::USER_BYTES,a0],a3
    move.b #SessionMessage::CLOSE,[a3]+
    move.b [Session::ID,a2],[a3]+
    clr.w [a3]+
    move.w #AtpControl::SEND_REQUEST,d0
    lea [EndCalls,pc],a3
    bra.w CallAtp

    ; Each call but the one to close the session is given up, and this starts again. A write's data may still have to
    ; be, too.
    EndCalls:
    lea [-Session::TICKLE,a0],a2
    lea [Session::CALLS,a2],a1
    NextCall:
    move.l [a1],d1
    beq CallsEnded
    movea.l d1,a1
    cmpi.b #XppControl::CLOSE,[XppCall::KIND,a1]
    beq NextCall
    cmpi.b #XppControl::WRITE,[XppCall::KIND,a1]
    bne EndCommand
    move.l a0,d2
    movea.l a1,a0
    movea.l a1,a3
    bsr.w GetDataAnswer
    exg a1,a3
    movea.l d2,a0
    tst.w [IoParam::RESULT,a3]
    ble EndCommand
    move.b [AtpAnswer::SOCKET,a3],[AtpAnswer::SOCKET,a0]
    move.l [AtpAnswer::ADDRESS,a3],[AtpAnswer::ADDRESS,a0]
    move.w [AtpAnswer::ID,a3],[AtpAnswer::ID,a0]
    move.w #AtpControl::FORGET_ANSWER,d0
    lea [EndCalls,pc],a3
    bra.w CallAtp
    EndCommand:
    lea [XppCall::REQUEST,a1],a1
    lea [EndCalls,pc],a3
    bra.w EndAtpRequest
    CallsEnded:
    move.b [Session::SOCKET,a2],[AtpAnswer::SOCKET,a0]
    move.w #AtpControl::CLOSE_SOCKET,d0
    lea [SocketClosed,pc],a3
    bra.w CallAtp
    SocketClosed:
    lea [-Session::TICKLE,a0],a2
    movea.l [Session::CALLS,a2],a0
    move.b [Session::STATE,a2],d2
    move.w [Session::NUMBER,a2],d1
    movea.l [Session::ROUTINE,a2],a3
    bsr.w ForgetSession
    move.l a3,d3
    beq ProgramKnows
    exg d0,d1
    movem.l d2/a0/a2,-[a7]
    jsr [a3]
    movem.l [a7]+,d2/a0/a2
    clr.w d0
    ProgramKnows:
    subq.b #SessionState::ENDED,d2
    beq XppNotDone::Done
    move.l a0,d1
    beq.w CloseAllSessions
    bra.w FinishXppCall
.endproc

;; Reads, writes and status calls: only marks the driver as free.
;; In: a1 = the driver's <DeviceEntry>
.proc XppNotDone
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    Done:
    rts
.endproc

;; Sends a command, with or without data to write: <XppControl::COMMAND> and <XppControl::WRITE>. The data waits in an
;; <AtpAnswer> until the server asks for it (<SendWriteData>).
.proc SendSessionCommand
    lea [XppCall::SESSION,a0],a3
    move.w [a3],d1
    bsr.w FindSession
    bne.w RefuseXppCall
    addq.w #XppCall::COMMAND_LENGTH - XppCall::SESSION,a3
    move.w #ERROR_LONG_COMMAND,d0
    cmpi.w #MOST_ATP_BYTES,[a3]
    bhi.w RefuseXppCall
    move.w [Session::NEXT_COMMAND,a2],d1
    addq.w #1,[Session::NEXT_COMMAND,a2]
    bsr.w TakeXppCall
    move.w d1,d0
    lea [XppCall::REQUEST + AtpAnswer::SOCKET,a0],a1
    move.b [Session::SOCKET,a2],[a1]+
    move.b #1 << ATP_ONCE_BIT,[a1]+
    move.l [Session::SERVER,a2],[a1]+
    move.w [a3]+,[a1]+
    move.l [a3]+,[a1]+

    ; The buffers for the reply.
    move.l a4,-[a7]
    lea [XppCall::BUFFERS,a0],a4
    move.l a4,[a1]+
    move.w [a3]+,d3
    move.l [a3]+,d2
    bsr.w MakeAnswerBuffers
    moveq #SessionMessage::COMMAND,d2
    cmpi.b #XppControl::WRITE,[XppCall::KIND,a0]
    bne KindKnown

    ; A write's <AtpAnswer> has the call's address where others have the data's.
    move.w [a3],d3
    move.w d3,[AtpAnswer::LENGTH,a4]
    clr.w [a3]+
    move.l [a3]+,d2
    clr.w [IoParam::RESULT,a4]
    move.l a0,[AtpAnswer::DATA,a4]
    adda.w #ATP_CALL_BYTES,a4
    swap d1
    bsr MakeAnswerBuffers
    swap d1
    moveq #SessionMessage::WRITE,d2
    KindKnown:
    movea.l [a7]+,a4
    move.b d1,[a1]+
    move.b [XppCall::SECONDS,a0],[a1]+
    move.w #$FF00 | TRY_FOREVER,[a1]+
    bsr.w AddSessionCall
    lea [XppCall::REQUEST,a0],a0
    lea [AtpRequest::USER_BYTES,a0],a1
    move.b d2,[a1]+
    move.b [Session::ID,a2],[a1]+
    move.w d0,[a1]+
    lea [CommandAnswered,pc],a3
    move.w #AtpControl::SEND_REQUEST_FROM,d0
    bra.w CallAtp

    ; If a write's data is still on its way, <SendWriteData::DataSent> finishes the call.
    CommandAnswered:
    bsr.w GetReplyLength
    move.l [AnswerBuffer::USER_BYTES,a1],[XppCall::REPLY_BYTES,a0]
    move.w [XppCall::SESSION,a0],d1
    move.w d0,d2
    bsr.w FindSession
    move.w d2,d0
    cmpi.w #ERROR_REQUEST_ENDED,d0
    bne NotEnded
    move.w #ERROR_SESSION_CLOSING,d0
    bra Finish
    NotEnded:
    move.w #SESSION_TICKS,[Session::TASK + Task::COUNT,a2]
    cmpi.b #XppControl::WRITE,[XppCall::KIND,a0]
    bne Finish
    bsr.w GetDataAnswer
    tst.w [IoParam::RESULT,a1]
    bgt.w XppNotDone::Done
    Finish:
    bra.w FinishSessionCall
.endproc

;; Divides memory into <AnswerBuffer>s of <MOST_ATP_BYTES>. The last one has the rest, which may be nothing: that is how
;; one can tell that there is no more.
;; In: a4 = where to make them, d2 = the memory, d3 = how many bytes it has, a word, of which <MOST_SESSION_BYTES> count
;; Out: a4 = after them, d1 = how many there are, a word, d2-d3 = changed
.proc MakeAnswerBuffers
    cmpi.w #MOST_SESSION_BYTES,d3
    bls NotTooLong
    move.w #MOST_SESSION_BYTES,d3
    NotTooLong:
    ext.l d3
    divs #MOST_ATP_BYTES,d3
    move.w d3,d1
    beq TheRest
    NextBuffer:
    move.w #MOST_ATP_BYTES,[a4]+
    move.l d2,[a4]+
    addq.w #AnswerBuffer::USER_BYTES - AnswerBuffer::RECEIVED,a4
    clr.l [a4]+
    addi.l #MOST_ATP_BYTES,d2
    subq.w #1,d3
    bne NextBuffer
    TheRest:
    cmpi.w #MOST_ANSWERS,d1
    beq Done
    addq.w #1,d1
    swap d3
    move.w d3,[a4]+
    move.l d2,[a4]+
    addq.w #AnswerBuffer::USER_BYTES - AnswerBuffer::RECEIVED,a4
    clr.l [a4]+
    Done:
    rts
.endproc

;; Takes the parameter block out of the driver's requests, without finishing it, and starts the next one.
;;
;; A command of the filing protocol that goes on comes here again, though it isn't in the queue any more: a mistake. The
;; driver's first request is then the call that this one's old link leads to, one of the session's before it, or none,
;; and the requests that wait are lost.
;; In: a0 = the <XppCall>
;; Out: d0 = 0, a long, a1 = changed
;; Keeps: d1-d3, a0, a2-a3
.proc TakeXppCall
    bsr.w GetXppVariables
    movea.l [a1],a1
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    move.l [a0],[DeviceEntry::FIRST_REQUEST,a1]
    bne LastSet
    clr.l [DeviceEntry::LAST_REQUEST,a1]
    LastSet:
    clr.l [a0]
    move.l [DeviceEntry::FIRST_REQUEST,a1],d0
    beq NoMore
    bset #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    move [a7]+,sr
    movem.l d1-d3/a0/a2-a3,-[a7]
    movea.l d0,a0
    moveq #0,d0
    bsr.w ControlXpp
    movem.l [a7]+,d1-d3/a0/a2-a3
    moveq #0,d0
    rts
    NoMore:
    move [a7]+,sr
    rts
.endproc

;; Gets a server's status, without a session: <XppControl::GET_STATUS>.
.proc GetServerStatus
    lea [XppCall::REPLY_LENGTH,a0],a3
    bsr TakeXppCall
    lea [XppCall::REQUEST + AtpRequest::MISSING,a0],a1
    clr.w [a1]+
    move.l [XppCall::SERVER,a0],[a1]+
    clr.w [a1]+
    clr.l [a1]+
    move.l a4,-[a7]
    lea [XppCall::BUFFERS,a0],a4
    move.l a4,[a1]+
    move.w [a3]+,d3
    move.l [a3]+,d2
    bsr.w MakeAnswerBuffers
    movea.l [a7]+,a4
    move.b d1,[a1]+
    move.b [XppCall::SECONDS,a0],[a1]
    addq.w #AtpRequest::TRIES - AtpRequest::SECONDS,a1
    move.b [XppCall::TRIES,a0],[a1]+
    lea [XppCall::REQUEST,a0],a0
    lea [AtpRequest::USER_BYTES,a0],a1
    clr.l [a1]
    move.b #SessionMessage::GET_STATUS,[a1]+
    move.w #AtpControl::SEND_REQUEST,d0
    lea [StatusAnswered,pc],a3
    bra.w CallAtp
    StatusAnswered:
    bsr GetReplyLength
    bra.w GiveXppResult
.endproc

;; Finds how long a reply is, from its last packet, and puts it into <XppCall::REPLY_LENGTH>. After an error it leaves
;; that as it is.
;; In: a0 = the <AtpRequest> at <XppCall::REQUEST>, d0 = its result, a word
;; Out: a0 = the <XppCall>, a1 = its first <AnswerBuffer>, d0 = the result, a word: also <ERROR_REPLY_ROOM>, or
;;     <ERROR_NO_SERVER> for <ERROR_REQUEST_FAILED>, d1-d3 = changed
.proc GetReplyLength
    movea.l [AtpRequest::BUFFERS,a0],a1
    move.b [AtpRequest::RECEIVED,a0],d3
    lea [-XppCall::REQUEST,a0],a0
    tst.w d0
    bne LengthSet
    ext.w d3
    subq.w #1,d3
    move.w d3,d2
    mulu #AnswerBuffer::SIZE,d3
    move.w [AnswerBuffer::RECEIVED,a1,d3.w],d1
    cmp.w [0,a1,d3.w],d1
    bls HasRoom
    move.w #ERROR_REPLY_ROOM,d0
    move.w [0,a1,d3.w],d1
    HasRoom:
    mulu #MOST_ATP_BYTES,d2
    add.w d2,d1
    move.w d1,[XppCall::REPLY_LENGTH,a0]
    LengthSet:
    cmpi.w #ERROR_REQUEST_FAILED,d0
    bne Done
    move.w #ERROR_NO_SERVER,d0
    Done:
    rts
.endproc

;; Does a command of the filing protocol: <XppControl::AFP_COMMAND>. It makes one of the driver's other calls of it, in
;; <XppCall::KIND>, and <CallAfp::GoOn> gets control after each.
.proc CallAfp
    tst.w [XppCall::COMMAND_LENGTH,a0]
    bne HasCommand
    NoCommand:
    move.w #ERROR_AFP_COMMAND,d0
    bra.w EndXppCall
    HasCommand:
    st [XppCall::IS_AFP,a0]
    clr.l [XppCall::DONE_COUNT,a0]

    ; A long read or write comes back here for its next part.
    NextPart:
    movea.l [XppCall::COMMAND,a0],a1
    move.b [a1],d1
    beq NoCommand
    cmpi.b #AfpCommand::GET_SERVER_INFORMATION,d1
    beq NoCommand
    cmpi.b #AfpCommand::NONE,d1
    beq NoCommand
    cmpi.b #AfpCommand::LOG_IN,d1
    beq LogIn
    cmpi.b #AfpCommand::LOG_OUT,d1
    beq LogOut
    move.b #XppControl::WRITE,[XppCall::KIND,a0]
    lea [XppCall::DATA_LENGTH,a0],a3
    cmpi.b #AfpCommand::WRITE,d1
    beq SetLength
    cmpi.b #AfpCommand::FIRST_WRITE,d1
    bcc Send
    move.b #XppControl::COMMAND,[XppCall::KIND,a0]
    cmpi.b #AfpCommand::READ,d1
    bne Send
    subq.w #XppCall::DATA_LENGTH - XppCall::REPLY_LENGTH,a3

    ; A read or a write has its length in the command: this call does no more than a session can.
    SetLength:
    move.l [AfpTransfer::COUNT,a1],d2
    cmpi.l #MOST_SESSION_BYTES,d2
    bls NotTooLong
    move.w #MOST_SESSION_BYTES,d2
    NotTooLong:
    move.w d2,[a3]
    Send:
    bra.w SendSessionCommand

    ;; Goes on when one of the calls is done that a command of the filing protocol was made into.
    ;; In: a0 = the <XppCall>, d0 = the result, a word
    GoOn:
    bsr.w CallXppHook
    movea.l [XppCall::COMMAND,a0],a1
    move.b [a1],d1
    cmpi.b #AfpCommand::LOG_IN,d1
    beq LoggingIn
    cmpi.b #AfpCommand::CONTINUE_LOG_IN,d1
    beq LoggingIn
    lea [XppCall::DATA_LENGTH,a0],a3
    cmpi.b #AfpCommand::WRITE,d1
    beq PartDone
    subq.w #XppCall::DATA_LENGTH - XppCall::REPLY_LENGTH,a3
    cmpi.b #AfpCommand::READ,d1
    beq PartDone
    Finish:
    move.w #XppControl::AFP_COMMAND,[IoParam::CONTROL_CODE,a0]
    bra.w GiveXppResult

    LogOut:
    move.b #XppControl::CLOSE,[XppCall::KIND,a0]
    bra.w CloseSession

    ; To log in is to open a session and send the command. If that is too long, the call ends with the <ERROR_CONTROL>
    ; that is still in D0.
    LogIn:
    cmpi.w #MOST_ATP_BYTES,[XppCall::COMMAND_LENGTH,a0]
    bhi.w RefuseXppCall
    move.b #XppControl::OPEN,[XppCall::KIND,a0]
    movea.l [XppCall::LOGIN_RECORD,a0],a2
    move.l [XppCall::LOGIN_SERVER,a0],d3
    move.l [XppCall::LOGIN_ROUTINE,a0],d2
    bra.w OpenSession::FromAfp

    ; After the session's opening comes the command. If the server refuses it, the session is closed.
    LoggingIn:
    tst.w d0
    bne Finish
    lea [XppCall::KIND,a0],a1
    cmpi.b #XppControl::COMMAND,[a1]
    beq CommandDone
    cmpi.b #XppControl::CLOSE,[a1]
    beq Finish
    move.b #XppControl::COMMAND,[a1]
    bra.w SendSessionCommand
    CommandDone:
    move.l [XppCall::REPLY_BYTES,a0],d1
    beq Finish
    cmpi.w #LOG_IN_CONTINUES,d1
    beq Finish
    move.b #XppControl::CLOSE,[a1]
    bra.w CloseSession

    ; A part of a read or a write. It is the last one after an error, if it has all that was missing, or if a read has
    ; come to the character that ends it.
    PartDone:
    tst.w d0
    bne LastPart
    moveq #0,d3
    move.w [a3]+,d3
    add.l d3,[XppCall::DONE_COUNT,a0]
    tst.l [XppCall::REPLY_BYTES,a0]
    bne LastPart
    cmp.l [AfpTransfer::COUNT,a1],d3
    bcc LastPart
    cmpi.b #AfpCommand::READ,d1
    bne WasWrite
    tst.b [AfpTransfer::HAS_LAST,a1]
    bpl MoveOffset
    movea.l [a3],a2
    move.b [-1,a2,d3.w],d1
    cmp.b [AfpTransfer::LAST_CHARACTER,a1],d1
    beq LastPart
    MoveOffset:
    add.l d3,[AfpTransfer::OFFSET,a1]
    OffsetSet:
    sub.l d3,[AfpTransfer::COUNT,a1]
    add.l d3,[a3]
    bra.w NextPart

    ; After a write from the file's end, the reply has the place where it ended. The rest goes there.
    WasWrite:
    bclr #7,[AfpTransfer::FROM_END,a1]
    beq MoveOffset
    movea.l [XppCall::REPLY,a0],a2
    move.l [a2],d1
    move.l d1,[AfpTransfer::OFFSET,a1]
    bra OffsetSet
    LastPart:
    move.l [XppCall::DONE_COUNT,a0],[AfpTransfer::COUNT,a1]
    bra.w Finish
.endproc

;; Goes on when a request from the session's server has come. One that isn't from there is passed over.
;; In: a0 = <Session::REQUEST>, which had <AtpControl::GET_REQUEST>
.proc TakeSessionRequest
    move.w #2,[AtpAnswer::LENGTH,a0]
    lea [-Session::REQUEST,a0],a2
    move.b [AtpAnswer::USER_BYTES + 1,a0],d1
    cmp.b [Session::ID,a2],d1
    bne AwaitNext

    ; A network of 0, on either side, fits any.
    move.w [AtpAnswer::ADDRESS,a0],d2
    beq NetworkFits
    move.w [Session::SERVER,a2],d3
    beq NetworkFits
    cmp.w d2,d3
    bne AwaitNext
    NetworkFits:
    move.b [AtpAnswer::ADDRESS + 2,a0],d2
    cmp.b [Session::SERVER + 2,a2],d2
    bne AwaitNext
    move.w #SESSION_TICKS,[Session::TASK + Task::COUNT,a2]
    move.b [AtpAnswer::USER_BYTES,a0],d1
    subq.b #SessionMessage::CLOSE,d1
    beq ServerCloses
    subq.b #SessionMessage::SEND_DATA - SessionMessage::CLOSE,d1
    beq.w SendWriteData
    subq.b #SessionMessage::ATTENTION - SessionMessage::SEND_DATA,d1
    beq TakeAttention
    AwaitNext:
    Trap Control, ASYNCHRONOUS
    Done:
    rts

    ; The server gets an empty answer, and the session ends.
    ServerCloses:
    lea [Session::STATE,a2],a1
    cmpi.b #SessionState::CLOSING,[a1]
    beq Done
    cmpi.b #SessionState::ENDED,[a1]
    beq Done
    move.b #SessionState::CLOSING,[a1]
    lea [Session::ANSWER,a2],a1
    move.l a1,[AtpAnswer::BUFFERS,a0]
    clr.l [a1]+
    clr.l [a1]+
    clr.l [a1]+
    move.w #1 << 8 | 1,[AtpAnswer::COUNT,a0]
    move.w #AtpControl::SEND_ANSWER,d0
    lea [ClosingAnswered,pc],a3
    bra.w CallAtp
    ClosingAnswered:
    lea [Session::TASK - Session::REQUEST,a0],a0
    Trap VRemove
.endproc

;; Ends a session that the server has closed, or that nothing has been heard of for <SESSION_TICKS>.
;; In: a0 = <Session::TASK>
.proc EndDeadSession
    lea [-Session::TASK,a0],a2
    move.b #SessionState::ENDED,[Session::STATE,a2]
    bra.w EndSession::TaskGone
.endproc

;; Answers a server that asks for attention, and calls the program's routine, with the session's number in D0 and what
;; the server has sent in D1, words. A value of 0 isn't passed on.
;; In: a0 = <Session::REQUEST>, a2 = the <Session>
.proc TakeAttention
    move.w [AtpAnswer::USER_BYTES + 2,a0],d1
    move.w d1,[a2]
    movea.l [Session::ROUTINE,a2],a1
    clr.l [AtpAnswer::USER_BYTES,a0]
    clr.w [AtpAnswer::LENGTH,a0]
    clr.b [AtpAnswer::FLAGS,a0]
    clr.b [AtpAnswer::COUNT,a0]
    move.w #AtpControl::ADD_ANSWER,d0
    lea [AwaitSessionRequest,pc],a3
    bsr.w CallAtp
    move.l a1,d0
    beq Done
    tst.w d1
    beq Done
    move.w [Session::NUMBER,a2],d0
    jmp [a1]
    Done:
    rts
.endproc

;; Waits for the server's next request, which has at the most two bytes of data that matter.
;; In: a0 = <Session::REQUEST>
;; Out: d0, a3 = changed
.proc AwaitSessionRequest
    move.w #2,[AtpAnswer::LENGTH,a0]
    move.w #AtpControl::GET_REQUEST,d0
    lea [TakeSessionRequest,pc],a3
    bra.w CallAtp
.endproc

;; Sends a write's data when the server asks for it, as much as it has room for.
;; In: a0 = <Session::REQUEST>, a2 = the <Session>
.proc SendWriteData
    move.w [AtpAnswer::USER_BYTES + 2,a0],d1
    move.w [Session::ROOM,a2],d2
    movea.l a0,a3
    lea [Session::CALLS,a2],a0

    ; Which command it is about.
    NextCall:
    move.l [a0],d0
    beq AwaitNext
    movea.l d0,a0
    cmpi.b #XppControl::WRITE,[XppCall::KIND,a0]
    bne NextCall
    cmp.w [XppCall::REQUEST + AtpRequest::USER_BYTES + 2,a0],d1
    bne NextCall
    bsr.w GetDataAnswer
    move.w [AtpAnswer::LENGTH,a1],d1
    cmp.w d1,d2
    bcc HasRoom
    move.w d2,d1
    HasRoom:
    move.w d1,[XppCall::DATA_LENGTH,a0]
    movea.l a1,a0
    move.l [AtpAnswer::ADDRESS,a3],[AtpAnswer::ADDRESS,a0]
    move.w [AtpAnswer::ID,a3],[AtpAnswer::ID,a0]
    move.b [Session::SOCKET,a2],[AtpAnswer::SOCKET,a0]

    ; The last packet's <AnswerBuffer> gets its length.
    lea [ATP_CALL_BYTES,a0],a1
    subq.w #1,d1
    ext.l d1
    divs #MOST_ATP_BYTES,d1
    move.w d1,d2
    mulu #AnswerBuffer::SIZE,d2
    swap d1
    addq.w #1,d1
    move.w d1,[0,a1,d2.w]
    move.l a1,[AtpAnswer::BUFFERS,a0]
    swap d1
    addq.w #1,d1
    move.b d1,[AtpAnswer::COUNT,a0]
    move.b d1,[AtpAnswer::PLACES,a0]
    move.b #1 << ATP_END_BIT,[AtpAnswer::FLAGS,a0]
    movea.l a3,a1
    move.w #AtpControl::SEND_ANSWER,d0
    lea [DataSent,pc],a3
    bsr.w CallAtp
    movea.l a1,a3
    AwaitNext:
    movea.l a3,a0
    Trap Control, ASYNCHRONOUS
    rts

    ; If the reply came before this, the call ends here, with <FindSession>'s result.
    DataSent:
    movea.l [AtpAnswer::DATA,a0],a0
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    tst.w [XppCall::REQUEST + IoParam::RESULT,a0]
    bgt NoReplyYet
    move.w [XppCall::SESSION,a0],d1
    bsr FindSession
    bsr.w FinishSessionCall
    NoReplyYet:
    move [a7]+,sr
    rts
.endproc

;; Finds the <AtpAnswer> with a write's data, behind the <AnswerBuffer>s for the reply.
;; In: a0 = the <XppCall>
;; Out: a1 = the <AtpAnswer>, d3 = changed
.proc GetDataAnswer
    moveq #0,d3
    move.b [XppCall::REQUEST + AtpRequest::COUNT,a0],d3
    mulu #AnswerBuffer::SIZE,d3
    lea [XppCall::BUFFERS,a0,d3.w],a1
    rts
.endproc

;; Gets the address of the driver's variables.
;; Out: a1 = <XppVariable>
.proc GetXppVariables
    movea.l [XppHandle].w,a1
    movea.l [a1],a1
    movea.l [a1],a1
    rts
.endproc

;; Finds an open session.
;; In: d1 = the session's number, a word
;; Out: d0 = 0, <ERROR_SESSION> if there is none or it is only being opened, or <ERROR_SESSION_CLOSING>, a word,
;;     zero = set for 0, a2 = the <Session>, or changed
;; Keeps: d1, a1
.proc FindSession
    move.l a1,-[a7]
    bsr GetLastPlace
    cmp.b d0,d1
    bhi NoSession
    move.b d1,d0
    andi.w #$FC,d0
    movea.l [XppVariable::SESSIONS,a1,d0.w],a2
    move.l a2,d0
    beq NoSession
    cmp.w [Session::NUMBER,a2],d1
    bne NoSession
    cmpi.b #SessionState::OPENING,[Session::STATE,a2]
    beq NoSession
    move.w #ERROR_SESSION_CLOSING,d0
    cmpi.b #SessionState::OPEN,[Session::STATE,a2]
    bne Done
    clr.w d0
    Done:
    movea.l [a7]+,a1
    rts
    NoSession:
    move.w #ERROR_SESSION,d0
    bra Done
.endproc

;; Gives a session a place and a number, and clears the record.
;; In: a2 = where to make the <Session>
;; Out: d0 = 0 or <ERROR_MANY_SESSIONS>, a word, zero = set for 0, d1 = the session's number, a word
;; Keeps: a1-a2
.proc AddSession
    move.l a1,-[a7]
    bsr GetLastPlace
    move.b [XppVariable::NEXT_NUMBER,a1],d1
    addq.b #1,[XppVariable::NEXT_NUMBER,a1]
    asl.w #8,d1
    NextPlace:
    tst.l [XppVariable::SESSIONS,a1,d0.w]
    beq Free
    subq.w #4,d0
    bpl NextPlace
    move.w #ERROR_MANY_SESSIONS,d0
    bra Done
    Free:
    move.l a2,[XppVariable::SESSIONS,a1,d0.w]
    move.b d0,d1
    movea.l a2,a1
    moveq #CLEARED_WORDS,d0
    NextWord:
    clr.w [a1]+
    subq.w #1,d0
    bne NextWord
    move.w d1,[Session::NUMBER,a2]
    Done:
    movea.l [a7]+,a1
    tst.w d0
    rts
.endproc

;; Gets the offset of the last place in <XppVariable::SESSIONS>.
;; Out: a1 = <XppVariable>, d0 = the offset, a long
.proc GetLastPlace
    bsr GetXppVariables
    moveq #0,d0
    move.b [XppVariable::PLACES,a1],d0
    subq.w #1,d0
    asl.w #2,d0
    rts
.endproc

;; Gives up a session's place.
;; In: a2 = the <Session>
;; Out: d0 = 0 if it had one, a long, a1 = changed
;; Keeps: d1
.proc ForgetSession
    bsr GetLastPlace
    NextPlace:
    cmpa.l [XppVariable::SESSIONS,a1,d0.w],a2
    beq Found
    subq.w #4,d0
    bpl NextPlace
    rts
    Found:
    clr.l [XppVariable::SESSIONS,a1,d0.w]
    moveq #0,d0
    rts
.endproc

;; Puts a call at the front of its session's list.
;; In: a0 = the <XppCall>, a2 = the <Session>
.proc AddSessionCall
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    move.l [Session::CALLS,a2],[a0]
    move.l a0,[Session::CALLS,a2]
    move [a7]+,sr
    rts
.endproc

;; Finds any session.
;; Out: zero = set if there is one, d0 = 0 and a2 = the <Session>, or d0 = changed, a1 = <XppVariable>
.proc GetAnySession
    bsr GetLastPlace
    NextPlace:
    tst.l [XppVariable::SESSIONS,a1,d0.w]
    bne Found
    subq.w #4,d0
    bpl NextPlace
    rts
    Found:
    movea.l [XppVariable::SESSIONS,a1,d0.w],a2
    moveq #0,d0
    rts
.endproc
