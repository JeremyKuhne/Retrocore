// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto II: the microcoded processor running the SDK's ROMs, and its memory.
/// </summary>
/// <remarks>
///  <para>
///   This is the machine's core, which the devices join as they are built: the processor's host, answering its memory
///   references from <see cref="AltoMemory"/>. The display (<see cref="AltoDisplay"/>) wakes the memory refresh,
///   display and cursor tasks, and the keyboard (<see cref="AltoKeyboard"/>) and the mouse and keyset
///   (<see cref="AltoMouse"/>) answer their I/O addresses and <c>&lt;-MOUSE</c>. The disk controller
///   (<see cref="AltoDiskController"/>) wakes the disk sector and word tasks and answers their functions, for two
///   Diablo Model 31 drives or a Model 44. The Ethernet board (<see cref="AltoEthernet"/>) is fitted when the machine
///   is given a host address; without it the Ethernet task's functions read all ones onto the bus and change nothing.
///   The Trident controller (<see cref="TridentController"/>) and its drives are fitted when the machine is given any,
///   and the Orbit (<see cref="AltoOrbit"/>) with its Dover printer when it is asked for.
///  </para>
///  <para>
///   The control store is the 2K ROM configuration unless the machine is made with another: ROM0, ROM1 with the Mesa
///   emulator, and 1K of RAM. The ROMs and the constant ROM are assembled from the SDK's source.
///  </para>
/// </remarks>
public sealed partial class AltoMachine : IAltoEngineHost
{
    private static readonly Lazy<(uint[] Rom0, ushort[] Constants, int EmulatorStart)> s_sdkMicrocode =
        new(AssembleSdkMicrocode);

    private static readonly Lazy<uint[]> s_sdkRom1 = new(AssembleSdkRom1);

    private bool _expectSecondWord;
    private bool _bootRequested;

    /// <summary>
    ///  Creates the machine and boots it.
    /// </summary>
    /// <param name="extendedMemory">Whether the extended memory option is fitted, as on the Alto II XM.</param>
    /// <param name="diskModel">
    ///  The model of the disk drives, or <see langword="null"/> for the packs' model (<see cref="AltoDiskController"/>).
    /// </param>
    /// <param name="controlStore">The control store's configuration; only the 2K ROM has ROM1.</param>
    /// <param name="hostAddress">
    ///  The Ethernet board's host address, 1 to 254, or <see langword="null"/> for a machine without the board.
    /// </param>
    /// <param name="tridentDrives">
    ///  The Trident drives, up to 8, or 0 for a machine without the Trident controller.
    /// </param>
    /// <param name="doverPrinter">Whether the machine has the Orbit, with a Dover printer on it.</param>
    public AltoMachine(
        bool extendedMemory = true,
        DiabloModel? diskModel = null,
        AltoControlStoreConfiguration controlStore = AltoControlStoreConfiguration.TwoKRom,
        int? hostAddress = null,
        int tridentDrives = 0,
        bool doverPrinter = false)
    {
        Disk = new AltoDiskController(diskModel);
        Ethernet = hostAddress is { } address ? new AltoEthernet(address) : null;
        Trident = tridentDrives == 0 ? null : new TridentController(tridentDrives);
        if (doverPrinter)
        {
            Dover = new DoverPrinter();
            Orbit = new AltoOrbit { Adapter = new RosAdapter(Dover) };
        }

        Memory = new AltoMemory(extendedMemory);
        (uint[] rom0, ushort[] constants, _) = s_sdkMicrocode.Value;
        uint[] rom1 = controlStore == AltoControlStoreConfiguration.TwoKRom ? s_sdkRom1.Value : [];
        Engine = new AltoEngine<AltoMachine>(controlStore, rom0, rom1, constants, this);
        if (Trident is not null)
        {
            // The board says when either task runs (KTSKACT, sheet 7), which makes them the two more that a control RAM
            // board can take as RAM-related (section 8.1).
            Engine.RamRelatedTasks |= (1 << AltoTasks.TridentOutput) | (1 << AltoTasks.TridentInput);
        }

        if (Orbit is not null)
        {
            // Its microcode keeps its state in S registers. The manual lets the backpanel wire two tasks more than the
            // emulator, so an Alto with a Trident as well, as Xerox's print servers were, has one over.
            Engine.RamRelatedTasks |= 1 << AltoTasks.Orbit;
        }

        for (int word = 0; word < AltoKeyboard.Words; word++)
        {
            int keyboardWord = word;
            Memory.MapIo((ushort)(AltoKeyboard.Address + word), () => Keyboard.Read(keyboardWord), write: null);
            Memory.MapIo((ushort)(AltoMouse.UtilityInAddress + word), () => Mouse.UtilityIn, write: null);
        }

        Memory.MapIo(AltoMouse.UtilityOutAddress, read: null, value => Mouse.UtilityOut = value);
        Memory.MapIo(AltoMouse.UtilityOutAddress + 1, read: null, value => Mouse.UtilityOut = value);
        Memory.Boot();
    }

    /// <summary>
    ///  Gets the ROM0 address of the emulator's <c>EmuStart</c>, where the emulator task starts each emulated
    ///  instruction: it fetches the word at PC, or at PC+1 when SKIP is set.
    /// </summary>
    public static int EmulatorStart => s_sdkMicrocode.Value.EmulatorStart;

    /// <summary>
    ///  Gets the processor.
    /// </summary>
    public AltoEngine<AltoMachine> Engine { get; }

    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public AltoMemory Memory { get; }

    /// <summary>
    ///  Gets the display controller.
    /// </summary>
    public AltoDisplay Display { get; } = new();

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public AltoKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the mouse, with its buttons and the keyset.
    /// </summary>
    public AltoMouse Mouse { get; } = new();

    /// <summary>
    ///  Gets the disk controller, with its Diablo drives.
    /// </summary>
    public AltoDiskController Disk { get; }

    /// <summary>
    ///  Gets the Ethernet board, or <see langword="null"/> without one.
    /// </summary>
    public AltoEthernet? Ethernet { get; }

    /// <summary>
    ///  Gets the Trident disk controller, or <see langword="null"/> without one.
    /// </summary>
    public TridentController? Trident { get; }

    /// <summary>
    ///  Gets the Orbit, the image generator for the printer, or <see langword="null"/> without one.
    /// </summary>
    public AltoOrbit? Orbit { get; }

    /// <summary>
    ///  Gets the Dover printer on the Orbit, or <see langword="null"/> without one.
    /// </summary>
    public DoverPrinter? Dover { get; }

    /// <inheritdoc/>
    public ushort WakeupRequests =>
        (ushort)(Display.Wakeups | Disk.Wakeups | BoardWakeups);

    private int BoardWakeups =>
        (Ethernet?.Wakeups ?? 0) | (Trident?.Wakeups ?? 0) | (Orbit?.Wakeups ?? 0);

    /// <inheritdoc/>
    public int MouseBits => Mouse.Read();

    /// <summary>
    ///  Gets or sets the keys held down each time the boot button is pressed, which pick what the machine boots from:
    ///  the disk's first sector without any, the sector that the keys give, or with BS the Ethernet.
    /// </summary>
    public IReadOnlyCollection<AltoKey> BootKeys { get; set; } = [];

    /// <summary>
    ///  Boots the machine, as the boot button does with <see cref="BootKeys"/> held.
    /// </summary>
    public void Boot()
    {
        Keyboard.HoldForBoot(BootKeys);
        Restart();
    }

    // Boots the memory and resets the processor, as the button and the emulator's SIO do.
    private void Restart()
    {
        Memory.Boot();
        _expectSecondWord = false;
        _bootRequested = false;
        Disk.Reset();
        Ethernet?.Reset();
        Trident?.Reset();
        Orbit?.Boot();
        Engine.Reset();
    }

    /// <summary>
    ///  Runs one microinstruction cycle.
    /// </summary>
    public void Step()
    {
        int task = Engine.InstructionTask;
        Display.BeginCycle(task);
        if (Ethernet is { } ethernet)
        {
            ethernet.BeginCycle(task);
            Engine.Step();
            Display.EndCycle();
            ethernet.EndCycle(Display.RefreshPulse);
        }
        else
        {
            Engine.Step();
            Display.EndCycle();
        }

        Disk.Step();
        Trident?.Step();
        Orbit?.Step();
        Keyboard.Tick();
        if (_bootRequested)
        {
            Restart();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The processor reads both words of a reference to true memory as MAR is loaded, its address first and then
    ///   that address XOR 1, so the first of each pair starts the reference MEAR reports.
    ///  </para>
    /// </remarks>
    public ushort ReadMemory(int task, ushort address, bool extended)
    {
        if (address < AltoMemory.IoPage)
        {
            if (!_expectSecondWord)
            {
                Memory.StartReference(address);
            }

            _expectSecondWord = !_expectSecondWord;
        }
        else if (address is >= AltoKeyboard.Address and < AltoKeyboard.Address + AltoKeyboard.Words)
        {
            Keyboard.NoteRead(address - AltoKeyboard.Address);
        }

        return Memory.Read(task, address, extended);
    }

    /// <inheritdoc/>
    public void WriteMemory(int task, ushort address, bool extended, ushort value) =>
        Memory.Write(task, address, extended, value);

    /// <inheritdoc/>
    public ushort ReadTaskBus(in AltoTaskFunctions functions)
    {
        if (IsDiskTask(functions.Task))
        {
            return Disk.ReadBus(functions);
        }

        if (IsTridentTask(functions.Task))
        {
            return Trident?.ReadBus(functions) ?? 0xFFFF;
        }

        if (functions.Task == AltoTasks.Orbit)
        {
            return Orbit?.ReadBus(functions) ?? 0xFFFF;
        }

        return Ethernet is { } ethernet && IsEthernetTask(functions.Task) ? ethernet.ReadBus(functions) : (ushort)0xFFFF;
    }

    /// <inheritdoc/>
    public int TaskNextModifier(in AltoTaskFunctions functions, ushort bus) => functions.Task switch
    {
        AltoTasks.DiskSector or AltoTasks.DiskWord => Disk.NextModifier(functions),
        AltoTasks.Ethernet => Ethernet?.NextModifier(functions) ?? 0,
        AltoTasks.TridentOutput or AltoTasks.TridentInput => 0,
        AltoTasks.Orbit => Orbit?.NextModifier(functions) ?? 0,
        _ => Display.NextModifier(functions, bus)
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>STARTF</c> with BUS[0] on boots the machine, but only through the Ethernet board (section 3.3's
    ///   <c>SIO</c>): SRESET on its sheet 6.
    ///  </para>
    /// </remarks>
    public void ExecuteTaskFunctions(in AltoTaskFunctions functions, ushort bus)
    {
        if (IsDiskTask(functions.Task))
        {
            Disk.Execute(functions, bus);
        }
        else if (IsTridentTask(functions.Task))
        {
            Trident?.Execute(functions, bus);
        }
        else if (functions.Task == AltoTasks.Orbit)
        {
            Orbit?.Execute(functions, bus);
        }
        else if (IsEthernetTask(functions.Task))
        {
            if (functions.Task == AltoTasks.Emulator && functions.Function1 == AltoFunction1.StartFunction)
            {
                Trident?.StartIo(bus);
                Orbit?.StartIo(bus);
            }

            if (Ethernet is { } ethernet)
            {
                ethernet.Execute(functions, bus);
                _bootRequested |= functions.Task == AltoTasks.Emulator
                    && functions.Function1 == AltoFunction1.StartFunction
                    && (bus & 0x8000) != 0;
            }
        }
        else
        {
            Display.Execute(functions, bus);
        }
    }

    // The Ethernet board answers its own task, and the emulator's STARTF and RSNF.
    private static bool IsEthernetTask(int task) => task is AltoTasks.Ethernet or AltoTasks.Emulator;

    private static bool IsTridentTask(int task) => task is AltoTasks.TridentOutput or AltoTasks.TridentInput;

    private static bool IsDiskTask(int task) => task is AltoTasks.DiskSector or AltoTasks.DiskWord;

    private static (uint[] Rom0, ushort[] Constants, int EmulatorStart) AssembleSdkMicrocode()
    {
        AltoMicroassembly assembly = AltoSdkMicrocode.AssembleRom0();
        if (!assembly.Succeeded)
        {
            throw new InvalidOperationException(
                $"The SDK's ROM0 source doesn't assemble: {assembly.Diagnostics[0]}");
        }

        return (
            AltoSdkMicrocode.RomImage(assembly),
            AltoSdkMicrocode.ConstantImage(assembly),
            assembly.Labels["EmuStart"]);
    }

    private static uint[] AssembleSdkRom1()
    {
        AltoMicroassembly assembly = AltoSdkMicrocode.AssembleRom1();
        return assembly.Succeeded
            ? AltoSdkMicrocode.RomImage(assembly)
            : throw new InvalidOperationException(
                $"The SDK's ROM1 source doesn't assemble: {assembly.Diagnostics[0]}");
    }
}
