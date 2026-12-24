; retrocore: style=strict
;; TOS 1.02: THE NUMBERS OF GEM'S CALLS
;;
;; <GemCall> for TOS 1.02, whose table <GemCalls> has another order than that of TOS 1.04.

;; The routines that <CallGem> calls through <GemCalls>, by the places of their entries in it, as distances from its
;; start. The table has two or more entries for some routines, and the calls use this one or that: the names of the
;; later ones end with a number.
.enum GemCall
    ;; <CallVdiWithWord>.
    CallVdiWithWord = $000
    ;; <FillWithPattern>.
    FillWithPattern = $004
    ;; <FitText>.
    FitText = $008
    ;; <PlaceText>.
    PlaceText = $00C
    ;; <DrawLettersAt>.
    DrawLettersAt = $010
    ;; <SetColors>.
    SetColors = $014
    ;; <CopyPixels>.
    CopyPixels = $018
    ;; <HideMouse>.
    HideMouse = $01C
    ;; <ShrinkRectangle>.
    ShrinkRectangle = $020
    ;; <DrawEdge>.
    DrawEdge = $024
    ;; <ShowMouse>.
    ShowMouse = $028
    ;; <VdiClip>.
    VdiClip = $02C
    ;; <VdiPolyline>.
    VdiPolyline = $030
    ;; <ShowMouse>, again.
    ShowMouse2 = $034
    ;; <RunVdiCall>.
    RunVdiCall = $038
    ;; <HideMouse>, again.
    HideMouse4 = $03C
    ;; <VdiCopyTransparent>.
    VdiCopyTransparent = $040
    ;; <VdiCopyOpaque>.
    VdiCopyOpaque = $044
    ;; <ShowMouse>, again.
    ShowMouse3 = $048
    ;; <VdiConvertForm>.
    VdiConvertForm = $04C
    ;; <CallVdi>.
    CallVdi = $050
    ;; <VdiTextHeight>.
    VdiTextHeight = $054
    ;; <CallVdiWithWord>, again.
    CallVdiWithWord3 = $058
    ;; <VdiLineWidth>.
    VdiLineWidth = $05C
    ;; <CallVdiWithWord>, again.
    CallVdiWithWord4 = $060
    ;; <VdiFill>.
    VdiFill = $064
    ;; <TextToWords>.
    TextToWords = $068
    ;; <VdiTextHeight>, again.
    VdiTextHeight2 = $06C
    ;; <VdiPolyline>, again.
    VdiPolyline2 = $070
    ;; <CallVdiWithWord>, again.
    CallVdiWithWord5 = $074
    ;; <ChooseSteps>.
    ChooseSteps = $078
    ;; <MoveBox>, again.
    MoveBox2 = $07C
    ;; <DrawDottedCorners>.
    DrawDottedCorners = $080
    ;; <DrawDottedBox>.
    DrawDottedBox = $084
    ;; <DrawBoxes>.
    DrawBoxes = $088
    ;; <PrepareInverting>.
    PrepareInverting = $08C
    ;; <SetDrawingArea>, again.
    SetDrawingArea2 = $090
    ;; <GetObjectArea>.
    GetObjectArea = $094
    ;; <ChangeObject>, again.
    ChangeObject2 = $098
    ;; <WaitForEvents>, again.
    WaitForEvents2 = $09C
    ;; <DrawDottedBox>, again.
    DrawDottedBox2 = $0A0
    ;; <DrawDottedBox>, again.
    DrawDottedBox3 = $0A4
    ;; <HideMouse>, again.
    HideMouse5 = $0A8
    ;; <IsSameRectangle>.
    IsSameRectangle = $0AC
    ;; <HoldMouse>.
    HoldMouse = $0B0
    ;; <SetDrawingArea>, again.
    SetDrawingArea3 = $0B4
    ;; <SetColors>, again.
    SetColors3 = $0B8
    ;; <LockScreen>, again.
    LockScreen2 = $0BC
    ;; <MeasureToMouse>.
    MeasureToMouse = $0C0
    ;; <HoldBox>.
    HoldBox = $0C4
    ;; <LockScreen>, again.
    LockScreen3 = $0C8
    ;; <LockScreen>, again.
    LockScreen4 = $0CC
    ;; <PrepareInverting>, again.
    PrepareInverting2 = $0D0
    ;; <MeasureToMouse>, again.
    MeasureToMouse2 = $0D4
    ;; <GetMousePlace>.
    GetMousePlace = $0D8
    ;; <KeepInRectangle>.
    KeepInRectangle = $0DC
    ;; <HoldBox>, again.
    HoldBox2 = $0E0
    ;; <LockScreen>, again.
    LockScreen5 = $0E4
    ;; <GetMousePlace>, again.
    GetMousePlace2 = $0E8
    ;; <GetObjectPlace>.
    GetObjectPlace = $0EC
    ;; <DragBox>, again.
    DragBox2 = $0F0
    ;; <ScaleRounded>.
    ScaleRounded = $0F4
    ;; <SetForm>.
    SetForm = $0F8
    ;; <CallMalloc>, again.
    CallMalloc2 = $0FC
    ;; <CallMfree>.
    CallMfree = $100
    ;; <MeasureScreen>.
    MeasureScreen = $104
    ;; <SetForm>, again.
    SetForm2 = $108
    ;; <MeasureText>.
    MeasureText = $10C
    ;; <CopyRectangle>.
    CopyRectangle = $110
    ;; <GetDrawingArea>.
    GetDrawingArea = $114
    ;; <CallWithRequest>.
    CallWithRequest = $118
    ;; <TakeObjectDetails>.
    TakeObjectDetails = $11C
    ;; <ShrinkRectangle>, again.
    ShrinkRectangle2 = $120
    ;; <IsInClip>.
    IsInClip = $124
    ;; <CopyBytesDown>.
    CopyBytesDown = $128
    ;; <SplitColors>.
    SplitColors = $12C
    ;; <DrawFrame>.
    DrawFrame = $130
    ;; <FillArea>.
    FillArea = $134
    ;; <CopyText>.
    CopyText = $138
    ;; <FillTemplate>.
    FillTemplate = $13C
    ;; <DrawTextIn>.
    DrawTextIn = $140
    ;; <DrawIcon>.
    DrawIcon = $144
    ;; <CallOwnDrawing>.
    CallOwnDrawing = $148
    ;; <DrawStraightLine>.
    DrawStraightLine = $14C
    ;; <FindParent>.
    FindParent = $150
    ;; <FindObjectPlace>, again.
    FindObjectPlace2 = $154
    ;; <VisitObjects>.
    VisitObjects = $158
    ;; <MakeRectangle>.
    MakeRectangle = $15C
    ;; <IsInRectangle>.
    IsInRectangle = $160
    ;; <FindObjectBefore>.
    FindObjectBefore = $164
    ;; <RemoveObject>, again.
    RemoveObject2 = $168
    ;; <DrawObject>.
    DrawObject = $16C
    ;; <CopyWordsDown>.
    CopyWordsDown = $170
    ;; <SetFieldText>.
    SetFieldText = $174
    ;; <FindSelected>.
    FindSelected = $178
    ;; <CallFopen>, again.
    CallFopen2 = $17C
    ;; <AskXbios>.
    AskXbios = $180
    ;; <CallCrawio>.
    CallCrawio = $184
    ;; <ToCapital>.
    ToCapital = $188
    ;; <CallFclose>, again.
    CallFclose2 = $18C
    ;; <CallMfree>, again.
    CallMfree3 = $190
    ;; <CallFread>, again.
    CallFread2 = $194
    ;; <AskGemdos>.
    AskGemdos = $198
    ;; <ToCapital>, again.
    ToCapital2 = $19C
    ;; <AskBios>, again.
    AskBios2 = $1A0
    ;; <AskGemdos>, again.
    AskGemdos2 = $1A4
    ;; <ShowSystemAlert>.
    ShowSystemAlert = $1A8
    ;; <ShowBusy>, again.
    ShowBusy2 = $1AC
    ;; <AskGemdos>, again.
    AskGemdos3 = $1B0
    ;; <PassMessage>.
    PassMessage = $1B4
    ;; <FindProgramNumber>.
    FindProgramNumber = $1B8
    ;; <PlayEvents>.
    PlayEvents = $1BC
    ;; <RecordEvents>.
    RecordEvents = $1C0
    ;; <CloseAccessories>.
    CloseAccessories = $1C4
    ;; <LetOthersRun>.
    LetOthersRun = $1C8
    ;; <WaitForKey>.
    WaitForKey = $1CC
    ;; <WaitForButton>.
    WaitForButton = $1D0
    ;; <WaitForPlace>.
    WaitForPlace = $1D4
    ;; <WaitForMessage>.
    WaitForMessage = $1D8
    ;; <WaitForTime>.
    WaitForTime = $1DC
    ;; <WaitForEvents>.
    WaitForEvents = $1E0
    ;; <SetClickSpeed>.
    SetClickSpeed = $1E4
    ;; <ShowMenuBar>.
    ShowMenuBar = $1E8
    ;; <ChangeObjectState>.
    ChangeObjectState = $1EC
    ;; <RegisterAccessory>.
    RegisterAccessory = $1F0
    ;; <AddObject>.
    AddObject = $1F4
    ;; <RemoveObject>.
    RemoveObject = $1F8
    ;; <SetDrawingArea>.
    SetDrawingArea = $1FC
    ;; <DrawObjects>.
    DrawObjects = $200
    ;; <FindObject>.
    FindObject = $204
    ;; <FindObjectPlace>.
    FindObjectPlace = $208
    ;; <ReorderObject>.
    ReorderObject = $20C
    ;; <EditField>.
    EditField = $210
    ;; <ChangeObject>.
    ChangeObject = $214
    ;; <RunDialog>.
    RunDialog = $218
    ;; <PrepareDialog>.
    PrepareDialog = $21C
    ;; <ShowAlert>.
    ShowAlert = $220
    ;; <ShowGemdosError>.
    ShowGemdosError = $224
    ;; <CenterDialog>.
    CenterDialog = $228
    ;; <HandleDialogKey>.
    HandleDialogKey = $22C
    ;; <HandleDialogButton>.
    HandleDialogButton = $230
    ;; <DragRubberBox>.
    DragRubberBox = $234
    ;; <DragBox>.
    DragBox = $238
    ;; <MoveBox>.
    MoveBox = $23C
    ;; <WatchObject>.
    WatchObject = $240
    ;; <DragObject>.
    DragObject = $244
    ;; <HideMouse>, again.
    HideMouse2 = $248
    ;; <FindResource>.
    FindResource = $24C
    ;; <SetMouseShape>.
    SetMouseShape = $250
    ;; <ReadMouseState>.
    ReadMouseState = $254
    ;; <GetScrapPath>.
    GetScrapPath = $258
    ;; <SetScrapPath>.
    SetScrapPath = $25C
    ;; <RunFileSelector>.
    RunFileSelector = $260
    ;; <CreateWindow>.
    CreateWindow = $264
    ;; <OpenWindow>.
    OpenWindow = $268
    ;; <CloseWindow>.
    CloseWindow = $26C
    ;; <DeleteWindow>.
    DeleteWindow = $270
    ;; <GetWindowField>.
    GetWindowField = $274
    ;; <SetWindowField>.
    SetWindowField = $278
    ;; <FindWindowAt>.
    FindWindowAt = $27C
    ;; <LockScreen>.
    LockScreen = $280
    ;; <FindWindowSize>.
    FindWindowSize = $284
    ;; <LoadResource>.
    LoadResource = $288
    ;; <FreeResource>.
    FreeResource = $28C
    ;; <SetResource>.
    SetResource = $290
    ;; <FixObject>.
    FixObject = $294
    ;; <ReadProgramToRun>.
    ReadProgramToRun = $298
    ;; <SetProgramToRun>.
    SetProgramToRun = $29C
    ;; <GetDesktopText>.
    GetDesktopText = $2A0
    ;; <PutDesktopText>.
    PutDesktopText = $2A4
    ;; <FindProgramFile>.
    FindProgramFile = $2A8
    ;; <FindVariable>.
    FindVariable = $2AC
    ;; <RunGemCall>.
    RunGemCall = $2B0
    ;; <HandleGemCall>.
    HandleGemCall = $2B4
    ;; <GiveWay>.
    GiveWay = $2B8
    ;; <EndTrapCall>.
    EndTrapCall = $2BC
    ;; <FindObjectAndYield>.
    FindObjectAndYield = $2C0
    ;; <IsOnIcon>.
    IsOnIcon = $2C4
    ;; <WaitForEventsAndYield>.
    WaitForEventsAndYield = $2C8
    ;; <PlaceInGrid>.
    PlaceInGrid = $2CC
    ;; <RedrawPlace>.
    RedrawPlace = $2D0
    ;; <SetMouseShapeAndYield>.
    SetMouseShapeAndYield = $2D4
    ;; <DrawOutline>.
    DrawOutline = $2D8
    ;; <DrawOutlines>.
    DrawOutlines = $2DC
    ;; <IsButtonHeld>.
    IsButtonHeld = $2E0
    ;; <FindAreaOfPoints>.
    FindAreaOfPoints = $2E4
    ;; <MakePlacesRelative>.
    MakePlacesRelative = $2E8
    ;; <SetColors>, again.
    SetColors2 = $2EC
    ;; <ReadMouseStateAndYield>.
    ReadMouseStateAndYield = $2F0
    ;; <KeepInRectangle>, again.
    KeepInRectangle2 = $2F4
    ;; <HoldOutlines>.
    HoldOutlines = $2F8
    ;; <FindWindowAtAndYield>.
    FindWindowAtAndYield = $2FC
    ;; <FindDesktopWindow>.
    FindDesktopWindow = $300
    ;; <FindIconAt>.
    FindIconAt = $304
    ;; <SetIconState>.
    SetIconState = $308
    ;; <FindItemOfObject>.
    FindItemOfObject = $30C
    ;; <IntersectRectangles>.
    IntersectRectangles = $310
    ;; <ChangeObjectAndYield>.
    ChangeObjectAndYield = $314
    ;; <UniteRectangles>.
    UniteRectangles = $318
    ;; <SetIconsInArea>.
    SetIconsInArea = $31C
    ;; <DragRubberBoxAndYield>.
    DragRubberBoxAndYield = $320
    ;; <CollectIconPlaces>.
    CollectIconPlaces = $324
    ;; <DragOutlines>.
    DragOutlines = $328
    ;; <MoveDesktopIcons>.
    MoveDesktopIcons = $32C
    ;; <WaitForButtonAndYield>.
    WaitForButtonAndYield = $330
    ;; <ReadHexDigit>.
    ReadHexDigit = $334
    ;; <MakeHexDigit>.
    MakeHexDigit = $338
    ;; <ReadHexNumber>.
    ReadHexNumber = $33C
    ;; <ReadNameAt>.
    ReadNameAt = $340
    ;; <FindResourceAndYield>.
    FindResourceAndYield = $344
    ;; <ConvertPicture>.
    ConvertPicture = $348
    ;; <CopyTextToEnd>.
    CopyTextToEnd = $34C
    ;; <CallFopen>.
    CallFopen = $350
    ;; <CallFcreate>.
    CallFcreate = $354
    ;; <ChooseResource>.
    ChooseResource = $358
    ;; <CopyCountedBytes>.
    CopyCountedBytes = $35C
    ;; <GetLarger>.
    GetLarger = $360
    ;; <CallMalloc>.
    CallMalloc = $364
    ;; <ConvertStoredPicture>.
    ConvertStoredPicture = $368
    ;; <GetSmaller>.
    GetSmaller = $36C
    ;; <GetDesktopTextAndYield>.
    GetDesktopTextAndYield = $370
    ;; <ReadDrives>.
    ReadDrives = $374
    ;; <OpenSettingsFile>.
    OpenSettingsFile = $378
    ;; <CallFread>.
    CallFread = $37C
    ;; <CallFclose>.
    CallFclose = $380
    ;; <FindCartridgePrograms>.
    FindCartridgePrograms = $384
    ;; <TakeItemRecord>.
    TakeItemRecord = $388
    ;; <ReadInstalledItem>.
    ReadInstalledItem = $38C
    ;; <LoadIconPictures>.
    LoadIconPictures = $390
    ;; <FillMemory>.
    FillMemory = $394
    ;; <WriteHexNumber>.
    WriteHexNumber = $398
    ;; <ReverseItems>.
    ReverseItems = $39C
    ;; <WriteName>.
    WriteName = $3A0
    ;; <PutDesktopTextAndYield>.
    PutDesktopTextAndYield = $3A4
    ;; <GoToStartFolder>.
    GoToStartFolder = $3A8
    ;; <CheckGemdosAnswer>.
    CheckGemdosAnswer = $3AC
    ;; <GoBackToFolder>.
    GoBackToFolder = $3B0
    ;; <CallFwrite>.
    CallFwrite = $3B4
    ;; <FindTopWindow>.
    FindTopWindow = $3B8
    ;; <RefreshSameFolder>.
    RefreshSameFolder = $3BC
    ;; <CallDgetdrv>.
    CallDgetdrv = $3C0
    ;; <CallDgetpath>.
    CallDgetpath = $3C4
    ;; <SetStartDrive>.
    SetStartDrive = $3C8
    ;; <CallDsetdrv>.
    CallDsetdrv = $3CC
    ;; <CallDsetpath>.
    CallDsetpath = $3D0
    ;; <SetWindowObject>.
    SetWindowObject = $3D4
    ;; <TakeItem>.
    TakeItem = $3D8
    ;; <KeepDriveBits>.
    KeepDriveBits = $3DC
    ;; <FitsPattern>.
    FitsPattern = $3E0
    ;; <CenterDialogAndYield>.
    CenterDialogAndYield = $3E4
    ;; <DrawObjectsAndYield>.
    DrawObjectsAndYield = $3E8
    ;; <RedrawDialog>.
    RedrawDialog = $3EC
    ;; <ShowDialog>.
    ShowDialog = $3F0
    ;; <RunDialogAndYield>.
    RunDialogAndYield = $3F4
    ;; <PrepareDialogAndYield>.
    PrepareDialogAndYield = $3F8
    ;; <FindObjectPlaceAndYield>.
    FindObjectPlaceAndYield = $3FC
    ;; <AppendText>.
    AppendText = $400
    ;; <SplitFileName>.
    SplitFileName = $404
    ;; <ShowGemdosErrorAndYield>.
    ShowGemdosErrorAndYield = $408
    ;; <CallFdelete>.
    CallFdelete = $40C
    ;; <GetFormName>.
    GetFormName = $410
    ;; <SetDialogText>.
    SetDialogText = $414
    ;; <ShowNameConflict>.
    ShowNameConflict = $418
    ;; <TakeSelection>.
    TakeSelection = $41C
    ;; <ShowBusy>.
    ShowBusy = $420
    ;; <GetDialogText>.
    GetDialogText = $424
    ;; <IsSameText>.
    IsSameText = $428
    ;; <JoinFileName>.
    JoinFileName = $42C
    ;; <PutPatternIntoPath>.
    PutPatternIntoPath = $430
    ;; <PutNameIntoPath>.
    PutNameIntoPath = $434
    ;; <ShowDesktopAlert>.
    ShowDesktopAlert = $438
    ;; <DeleteOneFile>.
    DeleteOneFile = $43C
    ;; <CallFdatime>.
    CallFdatime = $440
    ;; <CallFsetdta>.
    CallFsetdta = $444
    ;; <CallFsfirst>.
    CallFsfirst = $448
    ;; <CallDdelete>.
    CallDdelete = $44C
    ;; <FormatText>.
    FormatText = $450
    ;; <ShowDialogObject>.
    ShowDialogObject = $454
    ;; <LeaveFolder>.
    LeaveFolder = $458
    ;; <PutFolderIntoPath>.
    PutFolderIntoPath = $45C
    ;; <CallDcreate>.
    CallDcreate = $460
    ;; <CopyFile>.
    CopyFile = $464
    ;; <CallFsnext>.
    CallFsnext = $468
    ;; <CutNextPart>.
    CutNextPart = $46C
    ;; <MeasureFreeMemory>.
    MeasureFreeMemory = $470
    ;; <WorkOnFolder>.
    WorkOnFolder = $474
    ;; <CallMfree>, again.
    CallMfree2 = $478
    ;; <HideDialog>.
    HideDialog = $47C
    ;; <StartFileRecords>.
    StartFileRecords = $480
    ;; <StartFolderRecords>.
    StartFolderRecords = $484
    ;; <FindRecordBefore>.
    FindRecordBefore = $488
    ;; <FreeFiles>.
    FreeFiles = $48C
    ;; <TakeFolderRecord>.
    TakeFolderRecord = $490
    ;; <MakePath>.
    MakePath = $494
    ;; <FreeFolderRecord>.
    FreeFolderRecord = $498
    ;; <CompareTexts>.
    CompareTexts = $49C
    ;; <FindCharacter>.
    FindCharacter = $4A0
    ;; <CompareFiles>.
    CompareFiles = $4A4
    ;; <CompareFoldersFirst>.
    CompareFoldersFirst = $4A8
    ;; <FindFirstCartridge>.
    FindFirstCartridge = $4AC
    ;; <TakeFileRecord>.
    TakeFileRecord = $4B0
    ;; <FindNextCartridge>.
    FindNextCartridge = $4B4
    ;; <FreeFileRecord>.
    FreeFileRecord = $4B8
    ;; <SortFiles>.
    SortFiles = $4BC
    ;; <ShowAlertAndYield>.
    ShowAlertAndYield = $4C0
    ;; <SendMessageAndYield>.
    SendMessageAndYield = $4C4
    ;; <FindWindowByOrder>.
    FindWindowByOrder = $4C8
    ;; <ReadFolder>.
    ReadFolder = $4CC
    ;; <SelectWindow>.
    SelectWindow = $4D0
    ;; <MakeInfoLine>.
    MakeInfoLine = $4D4
    ;; <SetWindowFieldAndYield>.
    SetWindowFieldAndYield = $4D8
    ;; <GetWindowArea>.
    GetWindowArea = $4DC
    ;; <SendWindowMessage>.
    SendWindowMessage = $4E0
    ;; <CanCopyTo>.
    CanCopyTo = $4E4
    ;; <WorkOnFiles>.
    WorkOnFiles = $4E8
    ;; <GetObjectDetails>.
    GetObjectDetails = $4EC
    ;; <DoFileWork>.
    DoFileWork = $4F0
    ;; <CopyIntoPath>.
    CopyIntoPath = $4F4
    ;; <ClearSelection>.
    ClearSelection = $4F8
    ;; <FindInstalledItem>.
    FindInstalledItem = $4FC
    ;; <DropOnItem>.
    DropOnItem = $500
    ;; <MakeFolderRecord>.
    MakeFolderRecord = $504
    ;; <FreeFolder>.
    FreeFolder = $508
    ;; <DropDriveOnto>.
    DropDriveOnto = $50C
    ;; <FindNextSelected>.
    FindNextSelected = $510
    ;; <GetProgramName>.
    GetProgramName = $514
    ;; <KeepProgramToRun>.
    KeepProgramToRun = $518
    ;; <SetProgram>.
    SetProgram = $51C
    ;; <DropFilesOnWindow>.
    DropFilesOnWindow = $520
    ;; <DropFilesOnIcon>.
    DropFilesOnIcon = $524
    ;; <DropIconsIntoWindow>.
    DropIconsIntoWindow = $528
    ;; <DropIconsOnIcon>.
    DropIconsOnIcon = $52C
    ;; <FreeResourceAndYield>.
    FreeResourceAndYield = $530
    ;; <GrowBox>.
    GrowBox = $534
    ;; <ShrinkBox>.
    ShrinkBox = $538
    ;; <PutTwoDigits>.
    PutTwoDigits = $53C
    ;; <PutDate>.
    PutDate = $540
    ;; <PutTime>.
    PutTime = $544
    ;; <WriteFileLine>.
    WriteFileLine = $548
    ;; <DrawLettersAt>, again.
    DrawLettersAt2 = $54C
    ;; <GetDrawingArea>, again.
    GetDrawingArea2 = $550
    ;; <DrawFileText>.
    DrawFileText = $554
    ;; <HandleMessage>.
    HandleMessage = $558
    ;; <RunDialogBox>.
    RunDialogBox = $55C
    ;; <PutIntoDialog>.
    PutIntoDialog = $560
    ;; <PutFileDetails>.
    PutFileDetails = $564
    ;; <SetDialogState>.
    SetDialogState = $568
    ;; <CallFrename>.
    CallFrename = $56C
    ;; <CallFattrib>.
    CallFattrib = $570
    ;; <CountForDialog>.
    CountForDialog = $574
    ;; <RunDialogWithOneButton>.
    RunDialogWithOneButton = $578
    ;; <MeasureDisk>.
    MeasureDisk = $57C
    ;; <ReadDiskLabel>.
    ReadDiskLabel = $580
    ;; <FindSelected>, again.
    FindSelected2 = $584
    ;; <SetNextResolution>.
    SetNextResolution = $588
    ;; <FreeItemRecord>.
    FreeItemRecord = $58C
    ;; <AddObjectAndYield>.
    AddObjectAndYield = $590
    ;; <SetProgramWithBusyShape>.
    SetProgramWithBusyShape = $594
    ;; <GrowFromIcon>.
    GrowFromIcon = $598
    ;; <SetProgramToRunAndYield>.
    SetProgramToRunAndYield = $59C
    ;; <PlaceFiles>.
    PlaceFiles = $5A0
    ;; <AlignPlace>.
    AlignPlace = $5A4
    ;; <GetPlaceInTree>.
    GetPlaceInTree = $5A8
    ;; <GrowBoxAndYield>.
    GrowBoxAndYield = $5AC
    ;; <OpenWindowAndYield>.
    OpenWindowAndYield = $5B0
    ;; <CloseWindowAndYield>.
    CloseWindowAndYield = $5B4
    ;; <ShrinkBoxAndYield>.
    ShrinkBoxAndYield = $5B8
    ;; <IsSameRectangle>, again.
    IsSameRectangle2 = $5BC
    ;; <MakeTitle>.
    MakeTitle = $5C0
    ;; <PutWindowOnTop>.
    PutWindowOnTop = $5C4
    ;; <OpenPath>.
    OpenPath = $5C8
    ;; <AskForParameters>.
    AskForParameters = $5CC
    ;; <TakeWindow>.
    TakeWindow = $5D0
    ;; <CanUseDrive>.
    CanUseDrive = $5D4
    ;; <ShowFolder>.
    ShowFolder = $5D8
    ;; <FreeWindow>.
    FreeWindow = $5DC
    ;; <TakePathApart>.
    TakePathApart = $5E0
    ;; <OpenListedFile>.
    OpenListedFile = $5E4
    ;; <GoToFolderInWindow>.
    GoToFolderInWindow = $5E8
    ;; <OpenDrive>.
    OpenDrive = $5EC
    ;; <ShowFileInfo>.
    ShowFileInfo = $5F0
    ;; <ShowFolderInfo>.
    ShowFolderInfo = $5F4
    ;; <ShowDiskInfo>.
    ShowDiskInfo = $5F8
    ;; <GetIconName>.
    GetIconName = $5FC
    ;; <ShrinkWindow>.
    ShrinkWindow = $600
    ;; <CloseFolderWindow>.
    CloseFolderWindow = $604
    ;; <GoUpInWindow>.
    GoUpInWindow = $608
    ;; <ShowErrorAlert>.
    ShowErrorAlert = $60C
    ;; <FindFileOfObject>.
    FindFileOfObject = $610
    ;; <EnableMenuItemAndYield>.
    EnableMenuItemAndYield = $614
    ;; <EnableItems>.
    EnableItems = $618
    ;; <OpenSelected>.
    OpenSelected = $61C
    ;; <ShowInfo>.
    ShowInfo = $620
    ;; <MakeNewFolder>.
    MakeNewFolder = $624
    ;; <CloseFolder>.
    CloseFolder = $628
    ;; <FormatDisk>.
    FormatDisk = $62C
    ;; <CheckMenuItemAndYield>.
    CheckMenuItemAndYield = $630
    ;; <SetView>.
    SetView = $634
    ;; <InstallDrive>.
    InstallDrive = $638
    ;; <PlaceDesktopIcons>.
    PlaceDesktopIcons = $63C
    ;; <InstallProgram>.
    InstallProgram = $640
    ;; <PlaceAllFiles>.
    PlaceAllFiles = $644
    ;; <RefreshAllWindows>.
    RefreshAllWindows = $648
    ;; <ChoosePreferences>.
    ChoosePreferences = $64C
    ;; <KeepSettings>.
    KeepSettings = $650
    ;; <WriteDesktopFile>.
    WriteDesktopFile = $654
    ;; <PrintGemScreen>.
    PrintGemScreen = $658
    ;; <ClickIcon>.
    ClickIcon = $65C
    ;; <DragIcons>.
    DragIcons = $660
    ;; <DropIcons>.
    DropIcons = $664
    ;; <ChooseFromFile>.
    ChooseFromFile = $668
    ;; <UpdateMenu>.
    UpdateMenu = $66C
    ;; <ChooseFromDesk>.
    ChooseFromDesk = $670
    ;; <ChooseFromView>.
    ChooseFromView = $674
    ;; <SortWindows>.
    SortWindows = $678
    ;; <ChooseFromOptions>.
    ChooseFromOptions = $67C
    ;; <SetMenuTitleAndYield>.
    SetMenuTitleAndYield = $680
    ;; <HandleMenu>.
    HandleMenu = $684
    ;; <ChangeWindowSize>.
    ChangeWindowSize = $688
    ;; <StepWindow>.
    StepWindow = $68C
    ;; <MoveSlider>.
    MoveSlider = $690
    ;; <SetClickSpeedAndYield>.
    SetClickSpeedAndYield = $694
    ;; <StartDesktopGlobals>.
    StartDesktopGlobals = $698
    ;; <LockScreenAndYield>.
    LockScreenAndYield = $69C
    ;; <FindWindowSizeAndYield>.
    FindWindowSizeAndYield = $6A0
    ;; <UseDesktopResource>.
    UseDesktopResource = $6A4
    ;; <GetDesktopResource>.
    GetDesktopResource = $6A8
    ;; <ReadDesktopFile>.
    ReadDesktopFile = $6AC
    ;; <LeaveGem>.
    LeaveGem = $6B0
    ;; <StartObjects>.
    StartObjects = $6B4
    ;; <StartFolders>.
    StartFolders = $6B8
    ;; <ShowMenuBarAndYield>.
    ShowMenuBarAndYield = $6BC
    ;; <UseSettings>.
    UseSettings = $6C0
    ;; <HandleKey>.
    HandleKey = $6C4
    ;; <HandleClick>.
    HandleClick = $6C8
    ;; <StartItems>.
    StartItems = $6CC
    ;; <TakeWindowObject>.
    TakeWindowObject = $6D0
    ;; <CreateWindowAndYield>.
    CreateWindowAndYield = $6D4
    ;; <DeleteWindowAndYield>.
    DeleteWindowAndYield = $6D8
    ;; <ReorderObjectAndYield>.
    ReorderObjectAndYield = $6DC
    ;; <FindWindowObject>.
    FindWindowObject = $6E0
    ;; <PlanFiles>.
    PlanFiles = $6E4
    ;; <FindKindOfFile>.
    FindKindOfFile = $6E8
    ;; <CopyOnScreen>.
    CopyOnScreen = $6EC
    ;; <ScrollWindow>.
    ScrollWindow = $6F0
    ;; <StartDiskDialogs>.
    StartDiskDialogs = $6F4
    ;; <RedrawObject>.
    RedrawObject = $6F8
    ;; <PrepareBars>.
    PrepareBars = $6FC
    ;; <AskXbios>, again.
    AskXbios2 = $700
    ;; <ShowDiskError>.
    ShowDiskError = $704
    ;; <AskBios>.
    AskBios = $708
    ;; <MarkBadCluster>.
    MarkBadCluster = $70C
    ;; <ShowDiskTitle>.
    ShowDiskTitle = $710
    ;; <TransferTracks>.
    TransferTracks = $714
    ;; <ShowCriticalError>.
    ShowCriticalError = $718
    ;; <SwapTableBytes>.
    SwapTableBytes = $71C
    ;; <DrawTitleObject>.
    DrawTitleObject = $720
    ;; <MarkEvent>.
    MarkEvent = $724
    ;; <AwaitOne>.
    AwaitOne = $728
    ;; <FindProcess>.
    FindProcess = $72C
    ;; <SetFirstVdiAddress>.
    SetFirstVdiAddress = $730
    ;; <CallVdi>, again.
    CallVdi2 = $734
    ;; <GetSecondVdiAddress>.
    GetSecondVdiAddress = $738
    ;; <AddPendingCall>.
    AddPendingCall = $73C
    ;; <LockInterrupts>.
    LockInterrupts = $740
    ;; <UnlockInterrupts>.
    UnlockInterrupts = $744
    ;; <TakeEventBlock>.
    TakeEventBlock = $748
    ;; <UseQueue>.
    UseQueue = $74C
    ;; <StartTimeEvent>.
    StartTimeEvent = $750
    ;; <AwaitLock>.
    AwaitLock = $754
    ;; <StartKeyEvent>.
    StartKeyEvent = $758
    ;; <StartMouseEvent>.
    StartMouseEvent = $75C
    ;; <StartButtonEvent>.
    StartButtonEvent = $760
    ;; <DropEvent>.
    DropEvent = $764
    ;; <MakeProcessMemory>.
    MakeProcessMemory = $768
    ;; <LoadProgramFile>.
    LoadProgramFile = $76C
    ;; <StartProcess>.
    StartProcess = $770
    ;; <LoadCartridgeAccessories>.
    LoadCartridgeAccessories = $774
    ;; <LoadAccessory>.
    LoadAccessory = $778
    ;; <PrepareProcess>.
    PrepareProcess = $77C
    ;; <SendMessage>.
    SendMessage = $780
    ;; <BuildBorders>.
    BuildBorders = $784
    ;; <GetWindowPlace>.
    GetWindowPlace = $788
    ;; <SplitRectangle>.
    SplitRectangle = $78C
    ;; <DragCorner>.
    DragCorner = $790
    ;; <SendWhenReleased>.
    SendWhenReleased = $794
    ;; <HandleWindowClick>.
    HandleWindowClick = $798
    ;; <TrackMenu>.
    TrackMenu = $79C
    ;; <SetMouseArea>.
    SetMouseArea = $7A0
    ;; <SetInputOwners>.
    SetInputOwners = $7A4
    ;; <GiveTopWindowMouse>.
    GiveTopWindowMouse = $7A8
    ;; <HandleBorderClick>.
    HandleBorderClick = $7AC
    ;; <HandleMenuBar>.
    HandleMenuBar = $7B0
    ;; <KeepMouseShape>.
    KeepMouseShape = $7B4
    ;; <CallVdiWithWord>, again.
    CallVdiWithWord2 = $7B8
    ;; <RestoreMouseShape>.
    RestoreMouseShape = $7BC
    ;; <AppendProcess>.
    AppendProcess = $7C0
    ;; <ReadKeyboard>.
    ReadKeyboard = $7C4
    ;; <SaveContext>.
    SaveContext = $7C8
    ;; <QueueProcess>.
    QueueProcess = $7CC
    ;; <RunPendingCalls>.
    RunPendingCalls = $7D0
    ;; <WaitForReadyProcess>.
    WaitForReadyProcess = $7D4
    ;; <RestoreContext>.
    RestoreContext = $7D8
    ;; <StartEvent>.
    StartEvent = $7DC
    ;; <AwaitEvents>.
    AwaitEvents = $7E0
    ;; <TakeEvent>.
    TakeEvent = $7E4
    ;; <TellMouse>.
    TellMouse = $7E8
    ;; <TakeTypedKey>.
    TakeTypedKey = $7EC
    ;; <MatchButtons>.
    MatchButtons = $7F0
    ;; <TestPlace>.
    TestPlace = $7F4
    ;; <CancelEvents>.
    CancelEvents = $7F8
    ;; <AnswerEvent>.
    AnswerEvent = $7FC
    ;; <TryLock>.
    TryLock = $800
    ;; <FinishEvent>.
    FinishEvent = $804
    ;; <AddEvent>.
    AddEvent = $808
    ;; <ParseAlertPart>.
    ParseAlertPart = $80C
    ;; <SetObjectPlace>.
    SetObjectPlace = $810
    ;; <ParseAlert>.
    ParseAlert = $814
    ;; <LayOutAlert>.
    LayOutAlert = $818
    ;; <SaveUnderDialog>.
    SaveUnderDialog = $81C
    ;; <TakePointer>.
    TakePointer = $820
    ;; <RestoreUnderDialog>.
    RestoreUnderDialog = $824
    ;; <GetMouseArea>.
    GetMouseArea = $828
    ;; <GetInputOwners>.
    GetInputOwners = $82C
    ;; <GiveMouse>.
    GiveMouse = $830
    ;; <FindFlaggedObject>.
    FindFlaggedObject = $834
    ;; <GetObjectState>.
    GetObjectState = $838
    ;; <TakeMouse>.
    TakeMouse = $83C
    ;; <DropKeys>.
    DropKeys = $840
    ;; <FindField>.
    FindField = $844
    ;; <SoundBell>.
    SoundBell = $848
    ;; <DrawDesktop>.
    DrawDesktop = $84C
    ;; <RedrawWindows>.
    RedrawWindows = $850
    ;; <FindSystemText>.
    FindSystemText = $854
    ;; <InsertCharacter>.
    InsertCharacter = $858
    ;; <FindPathEnd>.
    FindPathEnd = $85C
    ;; <CallCconout>.
    CallCconout = $860
    ;; <StepFirstLine>.
    StepFirstLine = $864
    ;; <InvertLine>.
    InvertLine = $868
    ;; <ShowLines>.
    ShowLines = $86C
    ;; <GetObjectArea>, again.
    GetObjectArea2 = $870
    ;; <ReadSelectorFolder>.
    ReadSelectorFolder = $874
    ;; <GetMousePlace>, again.
    GetMousePlace3 = $878
    ;; <FindPattern>.
    FindPattern = $87C
    ;; <ShowSelectorFolder>.
    ShowSelectorFolder = $880
    ;; <GetDialogText>, again.
    GetDialogText2 = $884
    ;; <ScrollLines>.
    ScrollLines = $888
    ;; <SetGemAddresses>.
    SetGemAddresses = $88C
    ;; <DisableInterrupts>.
    DisableInterrupts = $890
    ;; <TakeGemTrap>.
    TakeGemTrap = $894
    ;; <EnableInterrupts>.
    EnableInterrupts = $898
    ;; <StartScreenManager>.
    StartScreenManager = $89C
    ;; <ReadStartSettings>.
    ReadStartSettings = $8A0
    ;; <LoadAccessories>.
    LoadAccessories = $8A4
    ;; <OpenGemScreen>.
    OpenGemScreen = $8A8
    ;; <TakeErrorRoutine>.
    TakeErrorRoutine = $8AC
    ;; <SwitchToGraphics>.
    SwitchToGraphics = $8B0
    ;; <SetVdiRoutine>.
    SetVdiRoutine = $8B4
    ;; <FitResource>.
    FitResource = $8B8
    ;; <StartWindows>.
    StartWindows = $8BC
    ;; <StartSelector>.
    StartSelector = $8C0
    ;; <RunShell>.
    RunShell = $8C4
    ;; <FreeMenuSave>.
    FreeMenuSave = $8C8
    ;; <GiveBackErrorRoutine>.
    GiveBackErrorRoutine = $8CC
    ;; <FreeAccessories>.
    FreeAccessories = $8D0
    ;; <CloseGemScreen>.
    CloseGemScreen = $8D4
    ;; <SwitchScreen>.
    SwitchScreen = $8D8
    ;; <GiveBackGemTrap>.
    GiveBackGemTrap = $8DC
    ;; <TellMousePlace>.
    TellMousePlace = $8E0
    ;; <TellButtons>.
    TellButtons = $8E4
    ;; <GiveKey>.
    GiveKey = $8E8
    ;; <KeepTypedKey>.
    KeepTypedKey = $8EC
    ;; <ChooseOwnerOfPlace>.
    ChooseOwnerOfPlace = $8F0
    ;; <CountClickTime>.
    CountClickTime = $8F4
    ;; <DrawPointerAt>.
    DrawPointerAt = $8F8
    ;; <MatchPlace>.
    MatchPlace = $8FC
    ;; <CopyUnderMenu>.
    CopyUnderMenu = $900
    ;; <SetMousePlace>.
    SetMousePlace = $904
    ;; <GetMouseButtons>.
    GetMouseButtons = $908
    ;; <ChangeSelected>.
    ChangeSelected = $90C
    ;; <OpenMenu>.
    OpenMenu = $910
    ;; <DrawStraightLine>, again.
    DrawStraightLine2 = $914
    ;; <SetProcessName>.
    SetProcessName = $918
    ;; <GetCharacterArea>.
    GetCharacterArea = $91C
    ;; <IsInRanges>.
    IsInRanges = $920
    ;; <FindPlace>.
    FindPlace = $924
    ;; <GetTextDetails>.
    GetTextDetails = $928
    ;; <FillTemplate>, again.
    FillTemplate2 = $92C
    ;; <GetTypedPart>.
    GetTypedPart = $930
    ;; <DrawFieldPart>.
    DrawFieldPart = $934
    ;; <DeleteCharacter>.
    DeleteCharacter = $938
    ;; <IsAllowed>.
    IsAllowed = $93C
    ;; <FindInTemplate>.
    FindInTemplate = $940
    ;; <IsProcess>.
    IsProcess = $944
    ;; <MarkContext>.
    MarkContext = $948
    ;; <CopyTextUpTo>.
    CopyTextUpTo = $94C
    ;; <TakeProcessRecord>.
    TakeProcessRecord = $950
    ;; <PushStart>.
    PushStart = $954
    ;; <MoveQueueBytes>.
    MoveQueueBytes = $958
    ;; <AttachResource>.
    AttachResource = $95C
    ;; <ScaleCoordinate>.
    ScaleCoordinate = $960
    ;; <GetResourceAddress>.
    GetResourceAddress = $964
    ;; <GetTableEntry>.
    GetTableEntry = $968
    ;; <FixPlace>.
    FixPlace = $96C
    ;; <FixOne>.
    FixOne = $970
    ;; <CountCharacters>.
    CountCharacters = $974
    ;; <ChooseOwner>.
    ChooseOwner = $978
    ;; <CallFseek>.
    CallFseek = $97C
    ;; <FixTrees>.
    FixTrees = $980
    ;; <FixTexts>.
    FixTexts = $984
    ;; <FixKind>.
    FixKind = $988
    ;; <FixObjects>.
    FixObjects = $98C
    ;; <ReadResource>.
    ReadResource = $990
    ;; <TakeTrapAndErrors>.
    TakeTrapAndErrors = $994
    ;; <SetScreenKind>.
    SetScreenKind = $998
    ;; <MakeMenuSave>.
    MakeMenuSave = $99C
    ;; <ForceMouse>.
    ForceMouse = $9A0
    ;; <HideMouse>, again.
    HideMouse3 = $9A4
    ;; <FindFileName>.
    FindFileName = $9A8
    ;; <FindPathEntry>.
    FindPathEntry = $9AC
    ;; <SwitchToText>.
    SwitchToText = $9B0
    ;; <RunCartridgeProgram>.
    RunCartridgeProgram = $9B4
    ;; <TakeDesktopMemory>.
    TakeDesktopMemory = $9B8
    ;; <RunDesktop>.
    RunDesktop = $9BC
    ;; <FreeDesktopMemory>.
    FreeDesktopMemory = $9C0
    ;; <RunBuiltInProgram>.
    RunBuiltInProgram = $9C4
    ;; <RunProgramNow>.
    RunProgramNow = $9C8
    ;; <ShowFile>.
    ShowFile = $9CC
    ;; <PrintFile>.
    PrintFile = $9D0
    ;; <FormatWholeDisk>.
    FormatWholeDisk = $9D4
    ;; <CopyWholeDisk>.
    CopyWholeDisk = $9D8
    ;; <FindWindowPlace>.
    FindWindowPlace = $9DC
    ;; <AppendObject>.
    AppendObject = $9E0
    ;; <PlaceBorder>.
    PlaceBorder = $9E4
    ;; <DrawInWindow>.
    DrawInWindow = $9E8
    ;; <DrawWindow>.
    DrawWindow = $9EC
    ;; <PlaceInBar>.
    PlaceInBar = $9F0
    ;; <PlaceSlider>.
    PlaceSlider = $9F4
    ;; <ClearTree>.
    ClearTree = $9F8
    ;; <BuildBar>.
    BuildBar = $9FC
    ;; <UnitePieces>.
    UnitePieces = $A00
    ;; <CutAtLeft>.
    CutAtLeft = $A04
    ;; <SendRedraw>.
    SendRedraw = $A08
    ;; <SetWindowPlace>.
    SetWindowPlace = $A0C
    ;; <VisitObjects>, again.
    VisitObjects2 = $A10
    ;; <MoveOnScreen>.
    MoveOnScreen = $A14
    ;; <FreeAllPieces>.
    FreeAllPieces = $A18
    ;; <TakePiece>.
    TakePiece = $A1C
    ;; <StartWindowRecord>.
    StartWindowRecord = $A20
    ;; <ChangeWindow>.
    ChangeWindow = $A24
    ;; <ShowWindow>.
    ShowWindow = $A28
    ;; <GetNextPiece>.
    GetNextPiece = $A2C
    ;; <GetMenuMemory>.
    GetMenuMemory = $A30
    ;; <SetWindowText>.
    SetWindowText = $A34
    ;; <GiveUpLock>.
    GiveUpLock = $A38
    ;; <MakePiece>.
    MakePiece = $A3C
    ;; <SplitPiece>.
    SplitPiece = $A40
    ;; <NextCartridgeProgram>.
    NextCartridgeProgram = $A44
.endenum
