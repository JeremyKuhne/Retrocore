; retrocore: style=strict
;; TOS: HOW THE AES DRAWS OBJECTS
;;
;; Where <DrawObject> goes for the kinds of objects. Tos.asm describes the system as a whole.

;; The parts of <DrawObject> for the boxes of the objects' kinds, from <ObjectKind::BOX> on.
ShapeRoutines:
    Long DrawObject::PlainBox ; <ObjectKind::BOX>
    Long DrawObject::DrawContent ; <ObjectKind::TEXT>
    Long DrawObject::DrawBox ; <ObjectKind::BOXED_TEXT>
    Long DrawObject::DrawContent ; <ObjectKind::PICTURE>
    Long DrawObject::DrawContent ; <ObjectKind::OWN_DRAWING>
    Long DrawObject::PlainBox ; <ObjectKind::FRAME>
    Long DrawObject::TestButton ; <ObjectKind::BUTTON>
    Long DrawObject::PlainBox ; <ObjectKind::BOXED_LETTER>
    Long DrawObject::DrawContent ; <ObjectKind::LABEL>
    Long DrawObject::DrawContent ; <ObjectKind::FORM_TEXT>
    Long DrawObject::DrawBox ; <ObjectKind::BOXED_FORM_TEXT>

;; The parts of <DrawObject> for what is in the kinds' boxes, from <ObjectKind::TEXT> on.
ContentRoutines:
    Long DrawObject::PlainText ; <ObjectKind::TEXT>
    Long DrawObject::PlainText ; <ObjectKind::BOXED_TEXT>
    Long DrawObject::DrawPicture ; <ObjectKind::PICTURE>
    Long DrawObject::OwnDrawingObject ; <ObjectKind::OWN_DRAWING>
    Long DrawObject::TestIfLabel ; <ObjectKind::FRAME>
    Long DrawObject::TestIfLabel ; <ObjectKind::BUTTON>
    Long DrawObject::BoxedLetter ; <ObjectKind::BOXED_LETTER>
    Long DrawObject::TestIfLabel ; <ObjectKind::LABEL>
    Long DrawObject::FormText ; <ObjectKind::FORM_TEXT>
    Long DrawObject::FormText ; <ObjectKind::BOXED_FORM_TEXT>
    Long DrawObject::DrawIconObject ; <ObjectKind::ICON>
