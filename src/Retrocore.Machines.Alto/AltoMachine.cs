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
///   Diablo Model 31 drives or a Model 44. The Ethernet task's device is not fitted yet, so its functions read all ones onto the bus and
///   change nothing.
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

    /// <summary>
    ///  Creates the machine and boots it.
    /// </summary>
    /// <param name="extendedMemory">Whether the extended memory option is fitted, as on the Alto II XM.</param>
    /// <param name="diskModel">
    ///  The model of the disk drives, or <see langword="null"/> for the packs' model (<see cref="AltoDiskController"/>).
    /// </param>
    /// <param name="controlStore">The control store's configuration; only the 2K ROM has ROM1.</param>
    public AltoMachine(
        bool extendedMemory = true,
        DiabloModel? diskModel = null,
        AltoControlStoreConfiguration controlStore = AltoControlStoreConfiguration.TwoKRom)
    {
        Disk = new AltoDiskController(diskModel);
        Memory = new AltoMemory(extendedMemory);
        (uint[] rom0, ushort[] constants, _) = s_sdkMicrocode.Value;
        uint[] rom1 = controlStore == AltoControlStoreConfiguration.TwoKRom ? s_sdkRom1.Value : [];
        Engine = new AltoEngine<AltoMachine>(controlStore, rom0, rom1, constants, this);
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

    /// <inheritdoc/>
    public ushort WakeupRequests => (ushort)(Display.Wakeups | Disk.Wakeups);

    /// <inheritdoc/>
    public int MouseBits => Mouse.Read();

    /// <summary>
    ///  Boots the machine, as the boot button does: boots the memory (<see cref="AltoMemory.Boot"/>) and resets the
    ///  processor.
    /// </summary>
    public void Boot()
    {
        Memory.Boot();
        _expectSecondWord = false;
        Disk.Reset();
        Engine.Reset();
    }

    /// <summary>
    ///  Runs one microinstruction cycle.
    /// </summary>
    public void Step()
    {
        Display.BeginCycle(Engine.InstructionTask);
        Engine.Step();
        Display.EndCycle();
        Disk.Step();
        Keyboard.Tick();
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

        return Memory.Read(task, address, extended);
    }

    /// <inheritdoc/>
    public void WriteMemory(int task, ushort address, bool extended, ushort value) =>
        Memory.Write(task, address, extended, value);

    /// <inheritdoc/>
    public ushort ReadTaskBus(in AltoTaskFunctions functions) =>
        IsDiskTask(functions.Task) ? Disk.ReadBus(functions) : (ushort)0xFFFF;

    /// <inheritdoc/>
    public int TaskNextModifier(in AltoTaskFunctions functions, ushort bus) =>
        IsDiskTask(functions.Task) ? Disk.NextModifier(functions) : Display.NextModifier(functions, bus);

    /// <inheritdoc/>
    public void ExecuteTaskFunctions(in AltoTaskFunctions functions, ushort bus)
    {
        if (IsDiskTask(functions.Task))
        {
            Disk.Execute(functions, bus);
        }
        else
        {
            Display.Execute(functions, bus);
        }
    }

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
