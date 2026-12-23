; retrocore: style=strict
;; TOS 1.04: THE CALLS THROUGH THE INSTRUCTIONS $F000 TO $FFFF
;;
;; The AES and the Desktop call most of their routines by a single word, which the 68000 takes for an instruction of a
;; coprocessor that it doesn't have. It then goes to the routine at <LineFVector>, a copy of <GemCallTrap> that the AES
;; makes when it starts, and that jumps through a table, <GemCalls>. An odd word is the end of a routine: it takes back
;; the registers, gives up the room for the variables, and returns. A call takes two bytes in place of six, and an end
;; two in place of eight. Tos.asm describes the system as a whole.
;;

;; The routines that are called through <GemCalls>, by the places of their entries in it, as distances from its start.
;; The table has two or more entries for some routines, and the calls use this one or that: where both have a name, that
;; of the later one ends with 2.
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
    ;; <RunVdiCall>.
    RunVdiCall = $038
    ;; <VdiCopyTransparent>.
    VdiCopyTransparent = $040
    ;; <VdiCopyOpaque>.
    VdiCopyOpaque = $044
    ;; <VdiConvertForm>.
    VdiConvertForm = $04C
    ;; <CallVdi>.
    CallVdi = $050
    ;; <VdiTextHeight>.
    VdiTextHeight = $054
    ;; <VdiLineWidth>.
    VdiLineWidth = $05C
    ;; <VdiFill>.
    VdiFill = $064
    ;; <TextToWords>.
    TextToWords = $068
    ;; <CloseAccessories>.
    CloseAccessories = $078
    ;; <PassMessage>.
    PassMessage = $07C
    ;; <LetOthersRun>.
    LetOthersRun = $080
    ;; <GiveWay>.
    GiveWay = $084
    ;; <WaitForEvents>.
    WaitForEvents = $088
    ;; <WaitForButton>.
    WaitForButton = $08C
    ;; <SetClickSpeed>.
    SetClickSpeed = $090
    ;; <ShowBusy>.
    ShowBusy = $094
    ;; <RunDialog>.
    RunDialog = $098
    ;; <PrepareDialog>.
    PrepareDialog = $09C
    ;; <ShowAlert>.
    ShowAlert = $0A0
    ;; <ShowGemdosError>.
    ShowGemdosError = $0A4
    ;; <CenterDialog>.
    CenterDialog = $0A8
    ;; <HideMouse>, again.
    HideMouse2 = $0AC
    ;; <FindResource>.
    FindResource = $0B0
    ;; <SetMouseShape>.
    SetMouseShape = $0B4
    ;; <ChangeObjectState>.
    ChangeObjectState = $0B8
    ;; <ShowMenuBar>.
    ShowMenuBar = $0BC
    ;; <SetDrawingArea>.
    SetDrawingArea = $0C0
    ;; <ChangeObject>.
    ChangeObject = $0C4
    ;; <FreeResource>.
    FreeResource = $0C8
    ;; <GetWindowField>.
    GetWindowField = $0CC
    ;; <SetWindowField>.
    SetWindowField = $0D0
    ;; <FindWindowSize>.
    FindWindowSize = $0D4
    ;; <AskGemdos>.
    AskGemdos = $0D8
    ;; <ShowDesktopAlert>.
    ShowDesktopAlert = $0DC
    ;; <FindResourceAndYield>.
    FindResourceAndYield = $0E0
    ;; <ShowGemdosErrorAndYield>.
    ShowGemdosErrorAndYield = $0E8
    ;; <AskXbios>.
    AskXbios = $0EC
    ;; <AskBios>.
    AskBios = $0F0
    ;; <CopyText>.
    CopyText = $118
    ;; <DrawObjects>.
    DrawObjects = $128
    ;; <FindObjectPlace>.
    FindObjectPlace = $130
    ;; <LockScreen>.
    LockScreen = $180
    ;; <SetProgramToRun>.
    SetProgramToRun = $198
    ;; <GetDesktopText>.
    GetDesktopText = $19C
    ;; <PutDesktopText>.
    PutDesktopText = $1A0
    ;; <CopyWordsDown>.
    CopyWordsDown = $1AC
    ;; <ScaleRounded>.
    ScaleRounded = $234
    ;; <SetForm>.
    SetForm = $238
    ;; <MeasureText>.
    MeasureText = $24C
    ;; <CopyRectangle>.
    CopyRectangle = $250
    ;; <CopyBytesDown>.
    CopyBytesDown = $268
    ;; <MakeRectangle>.
    MakeRectangle = $298
    ;; <FindObjectAndYield>.
    FindObjectAndYield = $2B4
    ;; <IsOnIcon>.
    IsOnIcon = $2B8
    ;; <PlaceInGrid>.
    PlaceInGrid = $2BC
    ;; <RedrawPlace>.
    RedrawPlace = $2C0
    ;; <SetMouseShapeAndYield>.
    SetMouseShapeAndYield = $2C4
    ;; <DrawOutline>.
    DrawOutline = $2C8
    ;; <DrawOutlines>.
    DrawOutlines = $2CC
    ;; <WaitForEventsAndYield>.
    WaitForEventsAndYield = $2D0
    ;; <FindAreaOfPoints>.
    FindAreaOfPoints = $2D4
    ;; <SetColors>, again.
    SetColors2 = $2D8
    ;; <ReadMouseStateAndYield>.
    ReadMouseStateAndYield = $2DC
    ;; <KeepInRectangle>, again.
    KeepInRectangle2 = $2E0
    ;; <HoldOutlines>.
    HoldOutlines = $2E4
    ;; <FindWindowAtAndYield>.
    FindWindowAtAndYield = $2E8
    ;; <FindDesktopWindow>.
    FindDesktopWindow = $2EC
    ;; <FindIconAt>.
    FindIconAt = $2F0
    ;; <SetIconState>.
    SetIconState = $2F4
    ;; <FindItemOfObject>.
    FindItemOfObject = $2F8
    ;; <IntersectRectangles>.
    IntersectRectangles = $2FC
    ;; <ChangeObjectAndYield>.
    ChangeObjectAndYield = $300
    ;; <UniteRectangles>.
    UniteRectangles = $304
    ;; <SetIconsInArea>.
    SetIconsInArea = $308
    ;; <DragRubberBoxAndYield>.
    DragRubberBoxAndYield = $30C
    ;; <DragOutlines>.
    DragOutlines = $310
    ;; <MoveDesktopIcons>.
    MoveDesktopIcons = $314
    ;; <WaitForButtonAndYield>.
    WaitForButtonAndYield = $318
    ;; <ReadHexDigit>.
    ReadHexDigit = $31C
    ;; <MakeHexDigit>.
    MakeHexDigit = $320
    ;; <ReadName>.
    ReadName = $324
    ;; <ReadHexNumber>.
    ReadHexNumber = $328
    ;; <ReadNameAt>.
    ReadNameAt = $32C
    ;; <GetSmaller>.
    GetSmaller = $330
    ;; <GetDesktopTextAndYield>.
    GetDesktopTextAndYield = $334
    ;; <ReadDrives>.
    ReadDrives = $338
    ;; <CallFopen>.
    CallFopen = $33C
    ;; <CallFread>.
    CallFread = $340
    ;; <CallFclose>.
    CallFclose = $344
    ;; <ChooseResource>.
    ChooseResource = $348
    ;; <FindCartridgePrograms>.
    FindCartridgePrograms = $34C
    ;; <TakeItemRecord>.
    TakeItemRecord = $350
    ;; <ReadInstalledItem>.
    ReadInstalledItem = $354
    ;; <FillMemory>.
    FillMemory = $358
    ;; <WriteName>.
    WriteName = $35C
    ;; <WriteHexNumber>.
    WriteHexNumber = $360
    ;; <ReverseItems>.
    ReverseItems = $364
    ;; <PutDesktopTextAndYield>.
    PutDesktopTextAndYield = $368
    ;; <CopyTextToEnd>.
    CopyTextToEnd = $36C
    ;; <CallFcreate>.
    CallFcreate = $370
    ;; <CheckGemdosAnswer>.
    CheckGemdosAnswer = $374
    ;; <CallFwrite>.
    CallFwrite = $378
    ;; <CallFdelete>.
    CallFdelete = $37C
    ;; <RefreshPath>.
    RefreshPath = $380
    ;; <CallDsetdrv>.
    CallDsetdrv = $384
    ;; <StartItems>.
    StartItems = $388
    ;; <TakeItem>.
    TakeItem = $38C
    ;; <CopyCountedBytes>.
    CopyCountedBytes = $390
    ;; <KeepDriveBits>.
    KeepDriveBits = $394
    ;; <FitsPattern>.
    FitsPattern = $398
    ;; <IsSameText>.
    IsSameText = $39C
    ;; <CenterDialogAndYield>.
    CenterDialogAndYield = $3A0
    ;; <PrepareDialogAndYield>.
    PrepareDialogAndYield = $3A4
    ;; <DrawObjectsAndYield>.
    DrawObjectsAndYield = $3A8
    ;; <FindObjectPlaceAndYield>.
    FindObjectPlaceAndYield = $3AC
    ;; <FindLastSlash>.
    FindLastSlash = $3B0
    ;; <SplitFileName>.
    SplitFileName = $3B4
    ;; <MeasureFreeMemory>.
    MeasureFreeMemory = $3B8
    ;; <ShowPlainAlert>.
    ShowPlainAlert = $3BC
    ;; <CallMalloc>.
    CallMalloc = $3C0
    ;; <PutIntoDialog>.
    PutIntoDialog = $3C4
    ;; <SetDialogText>.
    SetDialogText = $3C8
    ;; <ShowDialog>.
    ShowDialog = $3CC
    ;; <RunDialogAndYield>.
    RunDialogAndYield = $3D0
    ;; <TakeSelection>.
    TakeSelection = $3D4
    ;; <StartFileWork>.
    StartFileWork = $3D8
    ;; <PutFolderIntoPath>.
    PutFolderIntoPath = $3DC
    ;; <WorkOnFolder>.
    WorkOnFolder = $3E0
    ;; <LeaveFolder>.
    LeaveFolder = $3E4
    ;; <WorkOnFile>.
    WorkOnFile = $3E8
    ;; <HideDialog>.
    HideDialog = $3EC
    ;; <CallMfree>, again.
    CallMfree2 = $3F0
    ;; <CallFsetdta>.
    CallFsetdta = $3F4
    ;; <PutNameIntoPath>.
    PutNameIntoPath = $3F8
    ;; <CallFsfirst>.
    CallFsfirst = $3FC
    ;; <AskForNewName>.
    AskForNewName = $400
    ;; <AppendText>.
    AppendText = $404
    ;; <IsOutside>.
    IsOutside = $408
    ;; <ShowProgress>.
    ShowProgress = $40C
    ;; <CallDcreate>.
    CallDcreate = $410
    ;; <CallFsnext>.
    CallFsnext = $414
    ;; <CallDdelete>.
    CallDdelete = $418
    ;; <CallFrename>.
    CallFrename = $41C
    ;; <CallFdatime>.
    CallFdatime = $420
    ;; <PutPatternIntoPath>.
    PutPatternIntoPath = $424
    ;; <GetFormName>.
    GetFormName = $428
    ;; <GetDialogText>.
    GetDialogText = $42C
    ;; <JoinFileName>.
    JoinFileName = $430
    ;; <SplitPath>.
    SplitPath = $434
    ;; <ShowProgressObject>.
    ShowProgressObject = $438
    ;; <ClearSelection>.
    ClearSelection = $444
    ;; <GetLarger>.
    GetLarger = $45C
    ;; <MeasureDisk>.
    MeasureDisk = $464
    ;; <StartListing>.
    StartListing = $468
    ;; <CallDgetdrv>.
    CallDgetdrv = $46C
    ;; <TakeFolderRecord>.
    TakeFolderRecord = $470
    ;; <MakePath>.
    MakePath = $474
    ;; <FreeFiles>.
    FreeFiles = $478
    ;; <CompareTexts>.
    CompareTexts = $47C
    ;; <FindCharacter>.
    FindCharacter = $480
    ;; <CompareFiles>.
    CompareFiles = $484
    ;; <FindFirstCartridge>.
    FindFirstCartridge = $488
    ;; <TakeFileRecord>.
    TakeFileRecord = $48C
    ;; <FindNextCartridge>.
    FindNextCartridge = $490
    ;; <SortFiles>.
    SortFiles = $494
    ;; <FormatText>.
    FormatText = $498
    ;; <ShowAlertAndYield>.
    ShowAlertAndYield = $49C
    ;; <SendMessageAndYield>.
    SendMessageAndYield = $4A0
    ;; <FindWindowByOrder>.
    FindWindowByOrder = $4A4
    ;; <RefreshWindow>.
    RefreshWindow = $4A8
    ;; <ReadFolder>.
    ReadFolder = $4AC
    ;; <SelectWindow>.
    SelectWindow = $4B0
    ;; <MakeInfoLine>.
    MakeInfoLine = $4B4
    ;; <SetWindowFieldAndYield>.
    SetWindowFieldAndYield = $4B8
    ;; <GetWindowArea>.
    GetWindowArea = $4BC
    ;; <SendWindowMessage>.
    SendWindowMessage = $4C0
    ;; <RunDialogBox>.
    RunDialogBox = $4C4
    ;; <RefreshSameFolder>.
    RefreshSameFolder = $4C8
    ;; <WorkOnFiles>.
    WorkOnFiles = $4CC
    ;; <CanCopyTo>.
    CanCopyTo = $4D0
    ;; <GetObjectDetails>.
    GetObjectDetails = $4D4
    ;; <DoFileWork>.
    DoFileWork = $4D8
    ;; <FindInstalledItem>.
    FindInstalledItem = $4DC
    ;; <DropOnItem>.
    DropOnItem = $4E0
    ;; <CanUseDrive>.
    CanUseDrive = $4E4
    ;; <MakeFolderRecord>.
    MakeFolderRecord = $4E8
    ;; <CopyIntoPath>.
    CopyIntoPath = $4EC
    ;; <FreeFolderRecord>.
    FreeFolderRecord = $4F0
    ;; <DropDriveOnto>.
    DropDriveOnto = $4F4
    ;; <FindNextSelected>.
    FindNextSelected = $4F8
    ;; <RunDiskDialog>.
    RunDiskDialog = $4FC
    ;; <DropFilesOnIcon>.
    DropFilesOnIcon = $500
    ;; <DropIconsIntoWindow>.
    DropIconsIntoWindow = $504
    ;; <DropIconsOnIcon>.
    DropIconsOnIcon = $508
    ;; <PutTwoDigits>.
    PutTwoDigits = $50C
    ;; <PutDate>.
    PutDate = $510
    ;; <PutTime>.
    PutTime = $514
    ;; <GetDrawingArea>, again.
    GetDrawingArea2 = $518
    ;; <WriteFileLine>.
    WriteFileLine = $51C
    ;; <DrawLettersAt>, again.
    DrawLettersAt2 = $520
    ;; <HandleMessage>.
    HandleMessage = $524
    ;; <SetDialogState>.
    SetDialogState = $528
    ;; <CountForDialog>.
    CountForDialog = $52C
    ;; <PutFileDetails>.
    PutFileDetails = $530
    ;; <CallFattrib>.
    CallFattrib = $534
    ;; <ReadDiskLabel>.
    ReadDiskLabel = $538
    ;; <RunDialogWithOneButton>.
    RunDialogWithOneButton = $53C
    ;; <FindSelected>, again.
    FindSelected2 = $540
    ;; <SetNextResolution>.
    SetNextResolution = $544
    ;; <ToCapital>.
    ToCapital = $548
    ;; <FreeItemRecord>.
    FreeItemRecord = $54C
    ;; <CopyTextUpTo>.
    CopyTextUpTo = $550
    ;; <AddObjectAndYield>.
    AddObjectAndYield = $554
    ;; <GoToFolder>.
    GoToFolder = $558
    ;; <SetProgramToRunAndYield>.
    SetProgramToRunAndYield = $55C
    ;; <GrowFromIcon>.
    GrowFromIcon = $560
    ;; <PlaceFiles>.
    PlaceFiles = $564
    ;; <AlignPlace>.
    AlignPlace = $568
    ;; <GetPlaceInTree>.
    GetPlaceInTree = $56C
    ;; <GrowBoxAndYield>.
    GrowBoxAndYield = $570
    ;; <OpenWindowAndYield>.
    OpenWindowAndYield = $574
    ;; <CloseWindowAndYield>.
    CloseWindowAndYield = $578
    ;; <ShrinkBoxAndYield>.
    ShrinkBoxAndYield = $57C
    ;; <IsSameRectangle>, again.
    IsSameRectangle2 = $580
    ;; <FindTopWindow>.
    FindTopWindow = $584
    ;; <MakeTitle>.
    MakeTitle = $588
    ;; <PutWindowOnTop>.
    PutWindowOnTop = $58C
    ;; <SwitchScreen>.
    SwitchScreen = $590
    ;; <TypeFile>.
    TypeFile = $594
    ;; <SetProgram>.
    SetProgram = $598
    ;; <TakeWindow>.
    TakeWindow = $59C
    ;; <OpenPath>.
    OpenPath = $5A0
    ;; <ShowFolder>.
    ShowFolder = $5A4
    ;; <FreeWindow>.
    FreeWindow = $5A8
    ;; <TakePathApart>.
    TakePathApart = $5AC
    ;; <OpenListedFile>.
    OpenListedFile = $5B0
    ;; <GoToFolderInWindow>.
    GoToFolderInWindow = $5B4
    ;; <OpenDrive>.
    OpenDrive = $5B8
    ;; <ShowFileInfo>.
    ShowFileInfo = $5BC
    ;; <ShowDiskInfo>.
    ShowDiskInfo = $5C0
    ;; <GetIconName>.
    GetIconName = $5C4
    ;; <GetWindowFieldAndYield>.
    GetWindowFieldAndYield = $5C8
    ;; <ShrinkWindow>.
    ShrinkWindow = $5CC
    ;; <CloseFolderWindow>.
    CloseFolderWindow = $5D0
    ;; <GoUpInWindow>.
    GoUpInWindow = $5D4
    ;; <AskBios>, again.
    AskBios2 = $5D8
    ;; <FindFileName>.
    FindFileName = $5DC
    ;; <EnableMenuItemAndYield>.
    EnableMenuItemAndYield = $5E0
    ;; <EnableItems>.
    EnableItems = $5E4
    ;; <OpenSelected>.
    OpenSelected = $5E8
    ;; <ShowInfo>.
    ShowInfo = $5EC
    ;; <MakeNewFolder>.
    MakeNewFolder = $5F0
    ;; <CloseFolder>.
    CloseFolder = $5F4
    ;; <FormatDisk>.
    FormatDisk = $5F8
    ;; <CheckMenuItemAndYield>.
    CheckMenuItemAndYield = $5FC
    ;; <SetView>.
    SetView = $600
    ;; <InstallDrive>.
    InstallDrive = $604
    ;; <PlaceDesktopIcons>.
    PlaceDesktopIcons = $608
    ;; <InstallProgram>.
    InstallProgram = $60C
    ;; <HandleKey>.
    HandleKey = $610
    ;; <ChoosePreferences>.
    ChoosePreferences = $614
    ;; <KeepSettings>.
    KeepSettings = $618
    ;; <WriteDesktopFile>.
    WriteDesktopFile = $61C
    ;; <PrintGemScreen>.
    PrintGemScreen = $620
    ;; <ClickIcon>.
    ClickIcon = $624
    ;; <DragIcons>.
    DragIcons = $628
    ;; <DropIcons>.
    DropIcons = $62C
    ;; <ChooseFromFile>.
    ChooseFromFile = $630
    ;; <UpdateMenu>.
    UpdateMenu = $634
    ;; <RenewDisk>.
    RenewDisk = $638
    ;; <StartRainbow>.
    StartRainbow = $63C
    ;; <StopRainbow>.
    StopRainbow = $640
    ;; <ChooseFromView>.
    ChooseFromView = $644
    ;; <RefreshAllWindows>.
    RefreshAllWindows = $648
    ;; <ChooseFromOptions>.
    ChooseFromOptions = $64C
    ;; <SetMenuTitleAndYield>.
    SetMenuTitleAndYield = $650
    ;; <HandleMenu>.
    HandleMenu = $654
    ;; <ChangeWindowSize>.
    ChangeWindowSize = $658
    ;; <StepWindow>.
    StepWindow = $65C
    ;; <MoveSlider>.
    MoveSlider = $660
    ;; <SetClickSpeedAndYield>.
    SetClickSpeedAndYield = $664
    ;; <StartDesktopGlobals>.
    StartDesktopGlobals = $668
    ;; <LockScreenAndYield>.
    LockScreenAndYield = $66C
    ;; <FindWindowSizeAndYield>.
    FindWindowSizeAndYield = $670
    ;; <ReadDesktopFile>.
    ReadDesktopFile = $674
    ;; <LeaveGem>.
    LeaveGem = $678
    ;; <StartObjects>.
    StartObjects = $67C
    ;; <StartFolders>.
    StartFolders = $680
    ;; <ShowMenuBarAndYield>.
    ShowMenuBarAndYield = $684
    ;; <UseSettings>.
    UseSettings = $688
    ;; <HandleClick>.
    HandleClick = $68C
    ;; <SetStartDrive>.
    SetStartDrive = $690
    ;; <TakeWindowObject>.
    TakeWindowObject = $694
    ;; <CreateWindowAndYield>.
    CreateWindowAndYield = $698
    ;; <DeleteWindowAndYield>.
    DeleteWindowAndYield = $69C
    ;; <ReorderObjectAndYield>.
    ReorderObjectAndYield = $6A0
    ;; <PlanFiles>.
    PlanFiles = $6A4
    ;; <FindKindOfFile>.
    FindKindOfFile = $6A8
    ;; <CopyOnScreen>.
    CopyOnScreen = $6AC
    ;; <ScrollWindow>.
    ScrollWindow = $6B0
    ;; <LockInterrupts>.
    LockInterrupts = $6D0
    ;; <UnlockInterrupts>.
    UnlockInterrupts = $6D4
    ;; <CallDsetpath>.
    CallDsetpath = $704
    ;; <PrepareProcess>.
    PrepareProcess = $70C
    ;; <DisableInterrupts>.
    DisableInterrupts = $7E8
    ;; <TakeGemTrap>.
    TakeGemTrap = $7EC
    ;; <EnableInterrupts>.
    EnableInterrupts = $7F0
    ;; <StartScreenManager>.
    StartScreenManager = $7F4
    ;; <CopyResources>.
    CopyResources = $7F8
    ;; <LoadAccessories>.
    LoadAccessories = $7FC
    ;; <ReadStartSettings>.
    ReadStartSettings = $800
    ;; <OpenGemScreen>.
    OpenGemScreen = $804
    ;; <ConvertPicture>.
    ConvertPicture = $808
    ;; <TakeErrorRoutine>.
    TakeErrorRoutine = $80C
    ;; <SwitchToGraphics>.
    SwitchToGraphics = $810
    ;; <SetVdiRoutine>.
    SetVdiRoutine = $814
    ;; <StartWindows>.
    StartWindows = $818
    ;; <RunShell>.
    RunShell = $81C
    ;; <FreeResources>.
    FreeResources = $820
    ;; <FreeMenuSave>.
    FreeMenuSave = $824
    ;; <GiveBackErrorRoutine>.
    GiveBackErrorRoutine = $828
    ;; <FreeAccessories>.
    FreeAccessories = $82C
    ;; <CloseGemScreen>.
    CloseGemScreen = $830
    ;; <GiveBackGemTrap>.
    GiveBackGemTrap = $834
.endenum

;; Calls a routine through <GemCalls>, with its arguments on the stack.
;; Parameters:
;; - name = the routine, a member of <GemCall>
.macro CallGem name
    .dbyt $F000 | GemCall::name
.endmacro

;; Ends a routine that started with `link a6`: skips the long that was kept free for the calls' last arguments, takes
;; back the registers, and returns. With 0 it only gives up the frame and returns.
;; Parameters:
;; - registers = the registers to take back, from <SAVED_D3> to <SAVED_A5>, or 0
.macro ReturnGem registers
    .dbyt $F001 | (registers)
.endmacro
