; retrocore: style=strict
;; TOS: WHAT PROCESSES CAN WAIT FOR
;;
;; Where the AES starts to wait for each kind of event. Tos.asm describes the system as a whole.

;; Where <StartEvent> goes for each <EventKind>.
EventRoutines:
    Long StartEvent::StartReading ; <EventKind::READ>
    Long StartEvent::StartWriting ; <EventKind::WRITE>
    Long StartEvent::StartTime ; <EventKind::TIME>
    Long StartEvent::StartLock ; <EventKind::LOCK>
    Long StartEvent::StartKey ; <EventKind::KEY>
    Long StartEvent::StartPlace ; <EventKind::PLACE>
    Long StartEvent::StartButton ; <EventKind::BUTTON>
