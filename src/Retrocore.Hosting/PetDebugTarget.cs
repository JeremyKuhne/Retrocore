// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Commodore PET 2001 as the debugger sees it: a 6502, BASIC, the screen editor and the kernal, its 40x25 screen,
///  keyboard, sound and Datasettes.
/// </summary>
internal sealed partial class PetDebugTarget
    : MachineDebugTarget<Mos6502Stepper<PetDebugTarget.Core>>
{
    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly PetMachine _machine;
    private ushort _editorWait;
    private ushort _inputDevice;
    private ushort _keyCount;
    private ushort _keyBuffer;
    private GuestInputPath? _editorInput;
    private readonly byte[] _pixels;
    private string _screen;

    /// <summary>
    ///  Creates the target for a launched PET.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal PetDebugTarget(PetMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(this, machine), machine.Bus.Peek);
        _pixels = new byte[machine.Video.Width * machine.Video.Height * 4];
        _screen = machine.Model == PetModel.Pet2001 ? DebugScreens.White : DebugScreens.Green;
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            }
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal PetMachine Machine => _machine;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while a Datasette's motor runs with a key down.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the ROMs were built from the SDK's sources rather than loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; set; }

    /// <summary>
    ///  Gets or sets whether BASIC's revised chip is the original instead: BASIC 1's 901447-01 rather than 901447-09,
    ///  or BASIC 4's 901465-19 rather than 901465-23.
    /// </summary>
    internal bool OriginalBasic { get; set; }

    /// <summary>
    ///  Gets the BASIC source used for the ROM build and debugger mapping.
    /// </summary>
    internal BasicSourceKind BasicSource { get; init; } = BasicSourceKind.Native;

    /// <inheritdoc/>
    public override string ThreadName => _machine.Model switch
    {
        PetModel.Pet2001 => "PET 2001 6502",
        PetModel.Pet2001Basic2 => "PET 2001 (BASIC 2) 6502",
        PetModel.Pet4032 => "PET 4032 6502",
        _ => "PET 4032 (business) 6502"
    };

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override ICharacterSet? CharacterSet => _machine.Video;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6502Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.StackPointer;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.ProgramCounter;
        set
        {
            ProcessorRegisters registers = _machine.Processor.Registers;
            registers.ProgramCounter = (ushort)value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   S is a byte: the stack is page one.
    ///  </para>
    /// </remarks>
    public override int StackMask => 0xFF;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while a Datasette plays or records, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated => FastCassette
        && (_machine.Bus.Cassette1.Activity != DeviceActivity.Idle || _machine.Bus.Cassette2.Activity != DeviceActivity.Idle);

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   <c>$0800</c> is RAM on every PET, the 4K one included, above where a small BASIC program ends.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x0800;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => PetMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Pet";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0, 256);

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack pointer points into page one.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : base.PointsTo(register, value);

    /// <summary>
    ///  Runs a bounded slice of a Fast project tape LOAD, retaining the state a failed boot can expose.
    /// </summary>
    /// <param name="cycles">The cycles to run before the next boot check.</param>
    internal void RunTapeBootCycles(int cycles)
    {
        Processor<PetBus> cpu = _machine.Processor;
        while (cycles > 0)
        {
            cycles--;
            if (!StepCycle()) { continue; }

            // After a real NMOS opcode fetch, the tracker has its caller registers already. It needs no
            // further observations until the instruction completes; hardware IRQs start between instructions.
            // A slice that starts mid-instruction or interrupt uses StepCycle until the next opcode fetch.
            while (cycles > 0)
            {
                cycles--;
                _machine.StepCycle();
                bool completed = cpu.IsInstructionBoundary;
                if (completed)
                {
                    Stepper.Calls.Observe(cpu.LastCycle, before: default, cpu.Registers, wasBoundary: false, isBoundary: true);
                }

                IMos6502Core.ThrowIfStopped(cpu.Status, cpu.IsJammed);

                if (completed) { break; }
            }
        }
    }

    /// <summary>
    ///  Runs untracked cycles while checking a possible cassette Skip boundary.
    /// </summary>
    /// <param name="cycles">The cycles to run.</param>
    /// <param name="speed">The media policy.</param>
    /// <returns>The device whose transfer was skipped, or null.</returns>
    internal IDevice? RunMediaCycles(int cycles, MediaSpeedPolicy speed)
    {
        IDevice? skipped = null;
        for (int count = 0; count < cycles; count++)
        {
            if (speed.TrySkip(out IDevice? device)) { skipped = device; }
            _machine.StepCycle();
        }

        FinishUntrackedRun();
        return skipped;
    }

    private void FinishUntrackedRun()
    {
        Stepper.Calls.Reset();
        _returnedFromInterrupt = false;
        IMos6502Core.ThrowIfStopped(_machine.Processor.Status, _machine.Processor.IsJammed);
    }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        Peek(address) == JsrOpcode ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   On BASIC 2 and 4 a BRK enters the machine-language monitor, which saves the registers and shows them.
    ///  </para>
    /// </remarks>
    public override string? Trap(uint address) => Peek(address) == BrkOpcode ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC's CHRGET, which BASIC copies into page zero and runs there, counts as BASIC's: Step Into on SYS stops in
    ///   the machine code SYS calls, not in the CHRGET that fetches its address.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) =>
        _machine.Bus.Area((ushort)address) is PetMemoryArea.Basic or PetMemoryArea.Editor or PetMemoryArea.Kernal or PetMemoryArea.OptionRom
            || InChrget((ushort)address);

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address is < 0 or > ushort.MaxValue || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("Program must fit in the address space.");
        }

        _machine.Bus.Load((ushort)address, bytes);
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   Each of BASIC, the screen editor and the kernal debugs against its SDK source when the machine's ROM is that
    ///   source's build: BASIC against the selected native root or MACRO-10 overlay, including BASIC's end in the
    ///   editor's chip, and the editor and kernal against <c>Basic1/Editor1.asm</c> and <c>Kernal1.asm</c>, or
    ///   BASIC 2's or 4's. The user's own source of a part comes before the SDK's, and a part with neither debugs against
    ///   the listing made from its symbol file (<see cref="CommodoreSymbols.Pet"/>).
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string sdk = SdkDirectory(directory);
        PetModel model = _machine.Model;
        int version = PetSdkModules.Version(model);
        AssemblyResult? basicSource = Source(
            Path.Join("Basic", PetSdkModules.BasicFile(model, BasicSource)),
            root => PetSdkModules.AssembleBasic(root, model, OriginalBasic, BasicSource));

        AssemblyResult? editorSource = Source(
            Path.Join($"Basic{version}", $"Editor{version}.asm"),
            root => PetSdkModules.AssembleEditor(root, model));

        // BASIC 1 and 2 run on into the editor's chip, so each has to build its own part of it.
        if (basicSource is not null && !BuildsTheRom(basicSource, "Basic")) { basicSource = null; }
        if (editorSource is not null && !BuildsTheRom(editorSource, "Editor")) { editorSource = null; }
        AssemblyResult? sdkBasic = basicSource ?? Listing(sdk, "Basic");
        if (sdkBasic is not null) { SetBasicSymbols(sdkBasic.SymbolsWithHistoricalNames); }

        // The MACRO-10 overlay is chosen in place of the native source, the user's too.
        AssemblyResult? basic = BasicSource == BasicSourceKind.Native
            ? Users("Basic", $"Basic{version}.asm", PetMemoryArea.Basic, root => PetSdkModules.AssembleBasic(root, model, OriginalBasic))
            : null;

        basic ??= sdkBasic;

        AssemblyResult? sdkEditor = editorSource ?? Listing(sdk, "Editor");
        AssemblyResult? editor = Users($"Basic{version}", $"Editor{version}.asm", PetMemoryArea.Editor, root => PetSdkModules.AssembleEditor(root, model))
            ?? sdkEditor;

        if (basic is not null)
        {
            debug.Add(new SourceMapModule(basic, PetMemoryArea.Basic, collapseSingleStatementMacros: true));
        }

        if (editor is not null) { debug.Add(new SourceMapModule(editor, PetMemoryArea.Editor)); }

        AssemblyResult? kernal = Source(
            Path.Join($"Basic{version}", $"Kernal{version}.asm"),
            root => PetSdkModules.AssembleKernal(root, model));

        if (kernal is not null && !Matches(kernal.Sections[0].Bytes.Span, PetSdkModules.KernalOrigin))
        {
            kernal = null;
        }

        kernal ??= Listing(sdk, "Kernal");
        bool isKnown = kernal is not null;
        kernal = Users($"Basic{version}", $"Kernal{version}.asm", PetMemoryArea.Kernal, root => PetSdkModules.AssembleKernal(root, model))
            ?? kernal;

        if (kernal is not null) { debug.Add(new SourceMapModule(kernal, PetMemoryArea.Kernal)); }
        if (!isKnown || sdkEditor is null) { return; }
        _editorWait = InputFirmware.Symbol(sdkEditor, "LOOP3");
        _inputDevice = InputFirmware.Symbol(sdkEditor, "DFLTN");
        _keyCount = InputFirmware.Symbol(sdkEditor, "NDX");
        _keyBuffer = InputFirmware.Symbol(sdkEditor, "KEYD");
        if (_editorWait != 0 && _inputDevice != 0 && _keyCount != 0 && _keyBuffer != 0)
        {
            _editorInput = new($"petBasic{model.BasicVersion()}Editor", "petKeyboardBuffer", SendEditorKey);
        }

        AssemblyResult? Source(string file, Func<string, AssemblyResult> assemble) =>
            SdkFiles.Exists(Path.Join(sdk, file)) ? assemble(sdk) : null;

        AssemblyResult? Users(string folder, string file, PetMemoryArea area, Func<string, AssemblyResult> assemble) => CommodoreSymbols.Users(
            debug,
            CommodoreSymbols.Pet,
            sdk,
            Path.Join(sdk, folder, file),
            found => assemble(Path.Join(found, "..")),
            area,
            RomImage(area.ToString()),
            PetRoms.Base);
    }

    // $9000-$FFFF with zeros for the I/O, the empty sockets below BASIC and, in the editor's chip, what is not the part's:
    // BASIC has the chip's start in BASIC 1 and 2, and a patch near its end in BASIC 1.
    private byte[] RomImage(string part)
    {
        const int IoEnd = 0xF000;
        byte[] image = new byte[0x10000 - PetRoms.Base];
        for (int address = PetSdkModules.BasicOrigin(_machine.Model); address < 0x10000; address++)
        {
            bool isIo = address >= PetSdkModules.EditorOrigin + PetSdkModules.EditorSize && address < IoEnd;
            if (!isIo) { image[address - PetRoms.Base] = _machine.Bus.Peek((ushort)address); }
        }

        int editor = PetSdkModules.EditorStart(_machine.Model);
        if (part == "Editor") { Clear(PetSdkModules.EditorOrigin, editor); }
        bool isBasic1 = PetSdkModules.Version(_machine.Model) == 1;
        if (part == "Basic")
        {
            Clear(editor, isBasic1 ? PetSdkModules.Basic1Patch : PetSdkModules.EditorOrigin + PetSdkModules.EditorSize);
        }

        if (isBasic1 && part == "Editor") { Clear(PetSdkModules.Basic1Patch, PetSdkModules.Basic1PatchEnd); }

        return image;

        void Clear(int start, int end) => image.AsSpan(start - PetRoms.Base, end - start).Clear();
    }

    // Whether every statement of a part's assembly in the ROMs has the ROM's bytes.
    private bool BuildsTheRom(AssemblyResult result, string part)
    {
        ReadOnlySpan<byte> image = RomImage(part);
        int first = PetSdkModules.BasicOrigin(_machine.Model);
        bool isAny = false;
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size == 0 || entry.Address < first) { continue; }
            ReadOnlySpan<byte> built = result.Sections[entry.Section].Bytes.Span.Slice(entry.Offset, entry.Size);
            if (!built.SequenceEqual(image.Slice(entry.Address - PetRoms.Base, entry.Size)))
            {
                return false;
            }

            isAny = true;
        }

        return isAny;
    }

    /// <summary>
    ///  Gets the listing of a part of the machine's ROMs, from its symbol file.
    /// </summary>
    /// <param name="sdk">The PET's sources' directory.</param>
    /// <param name="part">The part, <c>Basic</c>, <c>Editor</c> or <c>Kernal</c>.</param>
    /// <returns>The listing, or null when the ROM has no symbol file.</returns>
    internal AssemblyResult? Listing(string sdk, string part) => RomListing.Find(
        CommodoreSymbols.Pet,
        sdk,
        $"{part}{PetSdkModules.Version(_machine.Model)}",
        RomImage(part),
        PetRoms.Base,
        CommodoreSymbols.Mos6502);

    /// <inheritdoc cref="IInputService.SupportsGuestInput"/>
    public override bool SupportsGuestInput => true;

    /// <inheritdoc cref="IInputService.WaitingForInput"/>
    public override GuestInputPath? WaitingForInput() =>
        ProgramCounter == _editorWait
            && _editorInput is not null
            && !_machine.Keyboard.IsTyping
            && !_machine.Keyboard.AnyPressed
            && Peek(_inputDevice) == 0
            && Peek(_keyCount) == 0
                ? _editorInput
                : null;

    private InputReceipt SendEditorKey(int code)
    {
        int petscii = code is >= 'a' and <= 'z' ? code - 32 : code;
        if (petscii is not (>= 0x20 and <= 0x5F or '\r') && (petscii != '\t' || !_machine.Keyboard.Business))
        {
            return InputReceipt.Rejected;
        }

        // The verified editor's buffer holds ten. Only publish a single byte to an empty buffer.
        Poke(_keyBuffer, (byte)petscii);
        Poke(_keyCount, 1);
        return InputReceipt.Accepted;
    }

    /// <inheritdoc cref="IInputService.SetFastIo"/>
    public override bool SetFastIo(bool enabled)
    {
        _machine.Keyboard.FastTyping = enabled;
        return true;
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Pet,
        ["model"] = ModelId(_machine.Model),
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState() => new()
    {
        ["columns"] = 40,
        ["rows"] = TextRows().ToJsonArray(),
        ["video"] = VideoState(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not ("visibleText" or "textMemory")) { return null; }
        bool enabled = _machine.Video.Enabled;
        return new(DebugMachines.Pet, ModelId(_machine.Model), enabled ? "text" : "blank", 40, 25, 0,
            enabled || surface == "textMemory" ? TextRows() : [],
            _machine.Video.Lowercase ? "petLowercaseScreenCodes" : "petGraphicsScreenCodes");
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens =>
        _machine.Model == PetModel.Pet2001 ? DebugScreens.WhiteMonochrome : DebugScreens.Monochrome;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Video.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Video.Width, _machine.Video.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        PetMachine machine = _machine;
        int ram = machine.Bus.Ram.Length / 1024;
        return
        [
            new("model", "Model", ModelName(machine.Model), "The launch's model: pet2001, pet2001-basic2, pet4032 or pet4032-business."),
            new("cpu", "Processor", "6502 at 1 MHz", "The board's processor, with the kernal's reset vector at $FFFC."),
            new("rom", "ROM", RomText(), "MAME's dumps, from romDirectory, RETROCORE_PET_ROMS or the cache's pet-roms folder, or the SDK's build of the same chips; the launch's roms option chooses."),
            new("memory", "Memory", $"{ram} KB at $0000, 1 KB of video RAM at $8000", "The launch's ramKilobytes option: 4, 8, 16 or 32; 16 is the 4016."),
            new(
                "video",
                "Video",
                machine.Video.Snow ? "40x25 text, with snow" : "40x25 text",
                "The launch's snow option: a CPU access to video RAM while a line is drawn shows as snow, as on the 2001's board."),
            new("sound", "Sound", SoundMode == "off" ? "off" : "CB2 speaker", "The launch's sound option: the VIA's CB2, as a speaker on the user port plays it."),
            new("cassette1", "Cassette #1", "C2N Datasette", "The built-in Datasette on cassette port 1.", [machine.Bus.Cassette1.Id]),
            new("cassette2", "Cassette #2", "C2N Datasette", "A Datasette on cassette port 2.", [machine.Bus.Cassette2.Id]),
            .. DiskRows()
        ];
    }

    /// <summary>
    ///  Gets the launch configuration's <c>model</c> for a model.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns><c>pet2001</c>, <c>pet2001-basic2</c>, <c>pet4032</c> or <c>pet4032-business</c>.</returns>
    internal static string ModelId(PetModel model) => model switch
    {
        PetModel.Pet2001 => "pet2001",
        PetModel.Pet2001Basic2 => "pet2001-basic2",
        PetModel.Pet4032 => "pet4032",
        _ => "pet4032-business"
    };

    /// <summary>
    ///  Gets a model's name, as the Machine view and the thread show it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The name.</returns>
    internal static string ModelName(PetModel model) => model switch
    {
        PetModel.Pet2001 => "PET 2001",
        PetModel.Pet2001Basic2 => "PET 2001 with BASIC 2",
        PetModel.Pet4032 => "PET 4032",
        _ => "PET 4032 with the business keyboard"
    };

    /// <summary>
    ///  Gets the directory of the PET's ROM sources: a directory that holds them, or its <c>Commodore</c>
    ///  folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the copy beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SdkDirectory(string? directory)
    {
        string root = directory ?? SdkModules.RomDirectory;
        return SdkFiles.Exists(Path.Join(root, "PetEquates.asm")) ? root : Path.Join(root, "Commodore");
    }

    // Whether the machine's ROM at an address holds a build's bytes.
    private bool Matches(ReadOnlySpan<byte> image, int origin)
    {
        for (int i = 0; i < image.Length; i++)
        {
            if (_machine.Bus.Peek((ushort)(origin + i)) != image[i]) { return false; }
        }

        return true;
    }

    private string RomText()
    {
        string basic = _machine.Model.BasicVersion() switch
        {
            1 => OriginalBasic ? "BASIC 1, original" : "BASIC 1, revised",
            2 => "BASIC 2",
            _ => OriginalBasic ? "BASIC 4, original" : "BASIC 4, revised"
        };

        return basic + (SdkRoms ? ", from the SDK's sources" : "");
    }

    // The screen as text, each code as the character set shows it, graphics as spaces.
    private string[] TextRows()
    {
        ICharacterSet characters = _machine.Video;
        string[] rows = new string[25];
        Span<char> line = stackalloc char[40];
        for (int row = 0; row < rows.Length; row++)
        {
            for (int column = 0; column < 40; column++)
            {
                char character = characters.Character(_machine.Bus.VideoRam[(row * 40) + column]);
                line[column] = character == '\0' ? ' ' : character;
            }

            rows[row] = new string(line);
        }

        return rows;
    }

    /// <inheritdoc cref="IDisplay.Video"/>
    public override JsonObject VideoState() => new JsonObject
    {
        ["width"] = _machine.Video.Width,
        ["height"] = _machine.Video.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        _machine.Video.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
        JsonObject frame = VideoState();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
