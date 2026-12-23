; retrocore: style=strict
;; The Apple IIgs's Toolbox, ROM 01 (bank $FE)
;;
;; The calls that programs make from native mode through `$E10000` assemble byte-identically from these files, in
;; address order. The tool sets in bank $FF (memory, sound and the Apple Desktop Bus) have sources of their own.
;;
;; - Apple2gsToolbox/Dispatcher.asm, $0000-$012E: <StartRomTools> and <DispatchTool>.
;; - Apple2gsToolbox/Tables.asm, $012F-$01F2: <RomToolSets>, the table of the tool sets.
;; - Apple2gsToolbox/Locator.asm, $01F3-$06FC: the Tool Locator, with <SetTSPtr> and <GetWAP>.
;;
;; QuickDraw II, tool set 4:
;;
;; - Apple2gsToolbox/QuickDrawStart.asm, $06FD-$1134: <QDStartUp>, <QDShutDown> and <FindProcedures>.
;; - Apple2gsToolbox/QuickDrawScreen.asm, $1135-$12E3: <GrafOn>, the color tables and the scan line control bytes.
;; - Apple2gsToolbox/QuickDrawPorts.asm, $12E4-$1AD8: <OpenPort>, <SetOrigin>, the pen and the patterns.
;; - Apple2gsToolbox/QuickDrawRectangles.asm, $1AD9-$1E7C: <SetRect>, <SectRect>, <Random> and <GetPixel>.
;; - Apple2gsToolbox/QuickDrawSlabs.asm, $1E7D-$224A: <DrawCopy> and the other modes, <ChooseSlab> and <DrawShape>.
;; - Apple2gsToolbox/QuickDrawShapes.asm, $224B-$26A8: <FrameRect>, <FillBox> and <LineTo>.
;; - Apple2gsToolbox/QuickDrawPixelSlabs.asm, $26A9-$314C: <CopyShiftedForward> and the other ways to copy a line.
;; - Apple2gsToolbox/QuickDrawPixels.asm, $314D-$3BBC: <PPToPort>, <PaintPixels> and <ScrollRect>.
;; - Apple2gsToolbox/QuickDrawCursor.asm, $3BBD-$4249: <SetCursor>, <PutCursor> and <TakeCursorAway>.
;; - Apple2gsToolbox/QuickDrawRegions.asm, $424A-$523A: <PaintRgn>, <CopyRgn> and <NextRegionLine>.
;; - Apple2gsToolbox/QuickDrawRegionTests.asm, $523B-$5603: <PtInRgn>, <RectInRgn> and <AddLineToRegion>.
;; - Apple2gsToolbox/QuickDrawRegionMaker.asm, $5604-$6244: <PointsToRegion>, <CombineRegions> and <InsetRgn>.
;; - Apple2gsToolbox/QuickDrawMapping.asm, $6245-$64CC: <MapRgn>, <MapRect> and <MapPt>.
;; - Apple2gsToolbox/QuickDrawText.asm, $64CD-$6DCD: <DrawString>, <StringBounds> and <ReadFont>.
;; - Apple2gsToolbox/QuickDrawTextBuffer.asm, $6DCE-$72F5: <AddCharacter>, <EmboldenText> and <UnderlineText>.
;; - Apple2gsToolbox/QuickDrawTextSlabs.asm, $72F6-$77DF: <DrawTextBuffer> and the modes of text.
;; - Apple2gsToolbox/QuickDrawFont.asm, $77E0-$8063: the font Shaston 8, <SystemFontImage>.
;; - Apple2gsToolbox/QuickDrawOvals.asm, $8064-$84BC: <FrameOval>, <PaintRRect>, <FillArc> and <AngleToSlope>.
;; - Apple2gsToolbox/QuickDrawArcs.asm, $84BD-$8B9F: <StepOval> and <FillArcShape>.
;; - Apple2gsToolbox/QuickDrawPolygons.asm, $8BA0-$9009: <OpenPoly>, <PaintPoly> and <AddToPolygon>.
;;
;; The Miscellaneous Tool Set, tool set 3:
;;
;; - Apple2gsToolbox/Miscellaneous.asm, $900A-$91D6: its start, and the battery RAM's <ReadBParam>.
;; - Apple2gsToolbox/Clock.asm, $91D7-$967B: <ReadTimeHex>, <WriteTimeHex> and <ReadAsciiTime>.
;; - Apple2gsToolbox/HeartBeat.asm, $967C-$98F9: <SetVector> and <SetHeartBeat>.
;; - Apple2gsToolbox/SystemFailure.asm, $98FA-$9963: <SysFailMgr> and <GetAddr>.
;; - Apple2gsToolbox/MouseCalls.asm, $9964-$9D51: <ReadMouse> and <SetMouse>.
;; - Apple2gsToolbox/Identifiers.asm, $9D52-$A0EF: <GetNewID> and <IntSource>.
;; - Apple2gsToolbox/Packing.asm, $A0F0-$A4BB: <PackBytes> and <UnPackBytes>.
;; - Apple2gsToolbox/TextReplacement.asm, $A4BC-$A746: <Munger> and <SysBeep>.
;;
;; The Text Tool Set, tool set 12:
;;
;; - Apple2gsToolbox/TextTools.asm, $A747-$A9A7: <SetOutputDevice> and <InitTextDev>.
;; - Apple2gsToolbox/TextCharacters.asm, $A9A8-$AB6E: <WriteString> and <ReadLine>.
;; - Apple2gsToolbox/TextDrivers.asm, $AB6F-$AD16: <CallDriver>.
;;
;; The Desk Manager, tool set 5:
;;
;; - Apple2gsToolbox/DeskManager.asm, $AD17-$AFCA: <ShowAccessories> and <SaveScrn>.
;; - Apple2gsToolbox/DeskState.asm, $AFCB-$B4E3: <SaveAll> and <RestAll>.
;; - Apple2gsToolbox/DeskMenu.asm, $B4E4-$BAA5: <ChooseCDA> and <InstallCDA>.
;;
;; The Event Manager, tool set 6:
;;
;; - Apple2gsToolbox/EventStart.asm, $BAA6-$BECF: <EMStartUp>.
;; - Apple2gsToolbox/Events.asm, $BED0-$C206: <GetNextEvent> and <WaitMouseUp>.
;; - Apple2gsToolbox/EventQueue.asm, $C207-$C58C: <PostEvent> and <GetOSEvent>.
;; - Apple2gsToolbox/EventInterrupts.asm, $C58D-$C726: <KeyboardInterrupt> and <MouseTask>.
;;
;; The Integer Math Tool Set, tool set 11:
;;
;; - Apple2gsToolbox/IntegerMath.asm, $C727-$CA89: <Multiply>, <LongDivide> and <FixRatio>.
;; - Apple2gsToolbox/MathConversions.asm, $CA8A-$CF1A: <FracSqrt>, <FracCos> and <FixATan2>.
;; - Apple2gsToolbox/IntegerMathStrings.asm, $CF1B-$D2BA: <Int2Dec> and <Hex2Long>.
;;
;; The Standard Apple Numerics Environment, tool set 10:
;;
;; - Apple2gsToolbox/SaneStart.asm, $D2BB-$D4C8: <SANEFP816> and what it knows of each format.
;; - Apple2gsToolbox/SaneOperations.asm, $D4C9-$D84D: <CompareNumbers>, <ClassifyNumber> and <NextAfter>.
;; - Apple2gsToolbox/SaneNumbers.asm, $D84E-$DC92: <UnpackNumber> and <RoundResult>.
;; - Apple2gsToolbox/SaneArithmetic.asm, $DC93-$E0EE: <AddNumbers>, <DivideNumbers> and <FindSquareRoot>.
;; - Apple2gsToolbox/SaneDecimal.asm, $E0EF-$E946: <BinaryToDecimal> and back.
;; - Apple2gsToolbox/SaneText.asm, $E947-$EF14: <SANEDecStr816>.
;; - Apple2gsToolbox/SaneElementary.asm, $EF15-$F3A8: <SANEElems816> and <EvaluatePolynomial>.
;; - Apple2gsToolbox/SaneLogarithms.asm, $F3A9-$F941: <Logarithm>, <Exponential>, <PowerOfNumber> and <Annuity>.
;; - Apple2gsToolbox/SaneConstants.asm, $F942-$FCA7: the numbers that the functions need.
;; - Apple2gsToolbox/SaneAngles.asm, $FCA8-$FF1E: <Sine>, <Tangent>, <Arctangent> and <NextRandom>.
;;
;; And for all of them:
;;
;; - Apple2gsToolbox/Returns.asm, $FF1F-$FFFF: <Return4> and the others, which end a call.
;;
;; A call has its number in X: the tool set in the low byte, and the function in the high byte. The parameters are on
;; the stack, and space for the result under them. The *Apple IIgs Toolbox Reference* has the calls, and the names of
;; the functions here are its own. Other names are Retrocore's.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; `ROM_VERSION` is 1: ROM 00 and ROM 03 have other versions of this code, which this source does not build.
;;
;; Maintained by hand. Apple2gsSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 1, "ROM_VERSION is 1."
.cpu W65C816

; The tool sets run in native mode with 16-bit registers.
.a16
.i16

.include "Apple2gsToolbox/Equates.asm"

.org $0000

.include "Apple2gsToolbox/Dispatcher.asm"
.include "Apple2gsToolbox/Tables.asm"
.include "Apple2gsToolbox/Locator.asm"
.include "Apple2gsToolbox/QuickDrawStart.asm"
.include "Apple2gsToolbox/QuickDrawScreen.asm"
.include "Apple2gsToolbox/QuickDrawPorts.asm"
.include "Apple2gsToolbox/QuickDrawRectangles.asm"
.include "Apple2gsToolbox/QuickDrawSlabs.asm"
.include "Apple2gsToolbox/QuickDrawShapes.asm"
.include "Apple2gsToolbox/QuickDrawPixelSlabs.asm"
.include "Apple2gsToolbox/QuickDrawPixels.asm"
.include "Apple2gsToolbox/QuickDrawCursor.asm"
.include "Apple2gsToolbox/QuickDrawRegions.asm"
.include "Apple2gsToolbox/QuickDrawRegionTests.asm"
.include "Apple2gsToolbox/QuickDrawRegionMaker.asm"
.include "Apple2gsToolbox/QuickDrawMapping.asm"
.include "Apple2gsToolbox/QuickDrawText.asm"
.include "Apple2gsToolbox/QuickDrawTextBuffer.asm"
.include "Apple2gsToolbox/QuickDrawTextSlabs.asm"
.include "Apple2gsToolbox/QuickDrawFont.asm"
.include "Apple2gsToolbox/QuickDrawOvals.asm"
.include "Apple2gsToolbox/QuickDrawArcs.asm"
.include "Apple2gsToolbox/QuickDrawPolygons.asm"
.include "Apple2gsToolbox/Miscellaneous.asm"
.include "Apple2gsToolbox/Clock.asm"
.include "Apple2gsToolbox/HeartBeat.asm"
.include "Apple2gsToolbox/SystemFailure.asm"
.include "Apple2gsToolbox/MouseCalls.asm"
.include "Apple2gsToolbox/Identifiers.asm"
.include "Apple2gsToolbox/Packing.asm"
.include "Apple2gsToolbox/TextReplacement.asm"
.include "Apple2gsToolbox/TextTools.asm"
.include "Apple2gsToolbox/TextCharacters.asm"
.include "Apple2gsToolbox/TextDrivers.asm"
.include "Apple2gsToolbox/DeskManager.asm"
.include "Apple2gsToolbox/DeskState.asm"
.include "Apple2gsToolbox/DeskMenu.asm"
.include "Apple2gsToolbox/EventStart.asm"
.include "Apple2gsToolbox/Events.asm"
.include "Apple2gsToolbox/EventQueue.asm"
.include "Apple2gsToolbox/EventInterrupts.asm"
.include "Apple2gsToolbox/IntegerMath.asm"
.include "Apple2gsToolbox/MathConversions.asm"
.include "Apple2gsToolbox/IntegerMathStrings.asm"
.include "Apple2gsToolbox/SaneStart.asm"
.include "Apple2gsToolbox/SaneOperations.asm"
.include "Apple2gsToolbox/SaneNumbers.asm"
.include "Apple2gsToolbox/SaneArithmetic.asm"
.include "Apple2gsToolbox/SaneDecimal.asm"
.include "Apple2gsToolbox/SaneText.asm"
.include "Apple2gsToolbox/SaneElementary.asm"
.include "Apple2gsToolbox/SaneLogarithms.asm"
.include "Apple2gsToolbox/SaneConstants.asm"
.include "Apple2gsToolbox/SaneAngles.asm"
.include "Apple2gsToolbox/Returns.asm"
