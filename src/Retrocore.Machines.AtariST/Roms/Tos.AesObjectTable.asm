; retrocore: style=strict
;; TOS: THE DETAILS OF OBJECTS
;;
;; Where the AES finds the details of an object by its kind. Tos.asm describes the system as a whole.

;; The parts of <TakeObjectDetails> for the kinds of objects from <ObjectKind::BOX> on.
ObjectBorderRoutines:
    Long TakeObjectDetails::FromDetails ; <ObjectKind::BOX>
    Long TakeObjectDetails::FromText ; <ObjectKind::TEXT>
    Long TakeObjectDetails::FromText ; <ObjectKind::BOXED_TEXT>
    Long TakeObjectDetails::TestIfInside ; <ObjectKind::PICTURE>
    Long TakeObjectDetails::TestIfInside ; <ObjectKind::OWN_DRAWING>
    Long TakeObjectDetails::FromDetails ; <ObjectKind::FRAME>
    Long TakeObjectDetails::Button ; <ObjectKind::BUTTON>
    Long TakeObjectDetails::FromDetails ; <ObjectKind::BOXED_LETTER>
    Long TakeObjectDetails::TestIfInside ; <ObjectKind::LABEL>
    Long TakeObjectDetails::FromText ; <ObjectKind::FORM_TEXT>
    Long TakeObjectDetails::FromText ; <ObjectKind::BOXED_FORM_TEXT>
    Long TakeObjectDetails::TestIfInside ; <ObjectKind::ICON>
    Long TakeObjectDetails::Title ; <ObjectKind::TITLE>
