// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Zx81;

/// <summary>
///  A Sinclair ZX80 or ZX81, or a Timex Sinclair 1000 or 1500: a Z80A at 3.25 MHz with 1K to 16K of RAM, a ROM with
///  Sinclair BASIC, and no video chip.
/// </summary>
/// <remarks>
///  <para>
///   The Z80 makes the picture. It runs the text to be shown as a program, in the copy of the RAM from <c>$C000</c>,
///   where the board takes each byte for itself and hands the Z80 a <c>NOP</c>; while the Z80 refreshes, the board
///   reads the character's dots from the ROM (<see cref="Zx81Bus"/>). A <c>HALT</c> ends each line of text. Its
///   interrupt comes from A6, which is joined to INT, so it comes when R has counted to where bit 6 clears.
///  </para>
///  <para>
///   In <c>SLOW</c> the ZX81's ULA makes an NMI for each line above and below the text, which the ROM counts there
///   while the program runs. As each NMI lasts, a transistor holds WAIT, unless the Z80 is halted: a Z80 that was
///   waiting for it in <c>HALT</c> goes on from its end, at the same T-state each time, whichever of the <c>HALT</c>'s
///   four it came in (W. Rigter, <i>The ZX81 Video Display System</i>, on the <c>HALT</c> at <c>$0079</c>). Each NMI
///   takes up to 16 T-states from the program besides.
///  </para>
/// </remarks>
public sealed class Zx81Machine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its <see cref="Zx81Key"/>.
    /// </summary>
    public const int FirstMatrixKey = 0x100;

    /// <summary>
    ///  The Z80's clock, half of the 6.5 MHz that the dots go out at.
    /// </summary>
    public const int ClockHertz = 3_250_000;

    private const int Kilobyte = 0x400;

    private static readonly string[] s_memoryAreas = Enum.GetNames<Zx81MemoryArea>();

    private IDevice[] _devices;

    /// <summary>
    ///  Creates the machine with its RAM cleared.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">Its ROM.</param>
    /// <param name="ramKilobytes">
    ///  Its RAM: 1, 2 or 16 KB, the last with a RAM pack on any but a TS1500, or null for what the model has inside.
    /// </param>
    /// <exception cref="ArgumentException"><paramref name="roms"/> is another model's size.</exception>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="model"/> isn't a model, or <paramref name="ramKilobytes"/> isn't a size it can have.
    /// </exception>
    public Zx81Machine(Zx81Model model, Zx81Roms roms, int? ramKilobytes = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Model = Enum.IsDefined(model) ? model : throw new ArgumentOutOfRangeException(nameof(model));
        int inside = InternalRam(model);
        int size = ramKilobytes ?? inside;
        if (size != inside && size != 16)
        {
            throw new ArgumentOutOfRangeException(nameof(ramKilobytes), $"It has {inside} KB, or 16 with a RAM pack.");
        }

        // An 8K ROM fits a ZX80, too: Sinclair sold the ZX81's to its owners.
        if (model != Zx81Model.Zx80 && roms.Rom.Length != Zx81Roms.Zx81Size)
        {
            throw new ArgumentException("A ZX81's ROM is 8K.", nameof(roms));
        }

        Bus = new(model, roms, size * Kilobyte);
        Processor = new(Bus);
        _devices = [Bus.CassetteDrive];

        ReadOnlySpan<byte> loop = [0xCB, 0x46, 0x28, 0xFC]; // BIT 0,(HL) and JR Z back to it
        KeyLoop = roms.Rom.Span.IndexOf(loop);
    }

    /// <summary>
    ///  Gets the RAM that a model has inside.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The kilobytes.</returns>
    public static int InternalRam(Zx81Model model) => model switch
    {
        Zx81Model.Ts1000 => 2,
        Zx81Model.Ts1500 => 16,
        _ => 1
    };

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public Zx81Model Model { get; }

    /// <summary>
    ///  Gets the memory and I/O.
    /// </summary>
    public Zx81Bus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<Zx81Bus> Processor { get; }

    /// <summary>
    ///  Gets where a ZX81's ROM waits for a key, or -1 for a ZX80's ROM, which has no such loop.
    /// </summary>
    public int KeyLoop { get; }

    /// <summary>
    ///  Gets the T-states that have passed.
    /// </summary>
    public ulong Clock => Processor.CycleCount;

    /// <summary>
    ///  Gets the machine's devices: the cassette recorder, and the printer if there is one.
    /// </summary>
    public IReadOnlyList<IDevice> Devices => _devices;

    /// <summary>
    ///  Connects a ZX Printer to the expansion port.
    /// </summary>
    /// <param name="printer">The printer, for this machine's <see cref="ClockHertz"/>.</param>
    /// <exception cref="InvalidOperationException">There is one.</exception>
    public void AddPrinter(ZxPrinter printer)
    {
        ArgumentNullException.ThrowIfNull(printer);
        if (Bus.Printer is not null)
        {
            throw new InvalidOperationException("There is a printer on the expansion port.");
        }

        Bus.Printer = printer;
        _devices = [.. _devices, printer.Device];
    }

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    public void StepCycle()
    {
        UpdateSignals();
        ushort address = Processor.NextAddress;
        bool fetches = Processor.AccessSamplingWait == Z80MemoryAccess.OpcodeFetch;
        if (fetches) { Bus.StartFetch(address, Processor.IsWaiting); }
        Processor.StepCycle();
        if (Processor.IsHeld)
        {
            // The fetch goes on.
        }
        else if (fetches)
        {
            Bus.Display.Fetch();
        }
        else if (Processor.IsRefreshing)
        {
            if (Bus.Character >= 0) { Bus.ShowCharacter((ushort)Processor.LastCycle.Address); }
        }
        else if (Processor.AcknowledgedInterrupt)
        {
            Bus.Display.Fetch();
            Bus.Display.AcknowledgeInterrupt();
        }

        Bus.Display.Tick();
        if (Bus.Cassette.Mode != TapeMode.Stopped) { Bus.Cassette.Tick(!Bus.Display.IsFramePulse); }
        Bus.Printer?.Tick();
        if (Bus.Typing.IsActive)
        {
            Bus.Typing.Tick(fetches && address == KeyLoop, Processor.AcknowledgedInterrupt);
        }
    }

    private void UpdateSignals()
    {
        Z80Signals signals = Z80Signals.None;
        if (Bus.Display.InterruptRequest)
        {
            signals = Processor.IsWaiting
                ? Z80Signals.NonMaskableInterrupt
                : Z80Signals.NonMaskableInterrupt | Z80Signals.Wait;
        }

        // INT is A6, which the Z80 looks at in an instruction's last T-state.
        if (Processor.IsInstructionBoundary
            && Processor.Registers.Iff1
            && (Processor.LastCycle.Address & 0x40) == 0)
        {
            signals |= Z80Signals.InterruptRequest;
        }

        if (signals != Processor.Signals) { Processor.Signals = signals; }
    }

    /// <summary>
    ///  Gets the last T-state.
    /// </summary>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Resets the Z80, as power-on does. The RAM keeps what it holds until the ROM clears it. The machines have no
    ///  reset button, but their expansion port has the line.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Typing.Reset();
    }

    /// <summary>
    ///  Runs T-states.
    /// </summary>
    /// <param name="cycles">The T-states.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Runs to the end of the instruction or interrupt response, or until the halted Z80 waits for an interrupt.
    /// </summary>
    /// <param name="maximumCycles">The most T-states to run.</param>
    /// <returns>What happened, with the T-states that passed.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 256)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Clock;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            if (Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = Processor.IsWaiting
                        ? StepStop.Waiting
                        : ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = Clock - start
                };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Clock - start };
    }

    int IKeyboard.MaximumCode => Bus.Typing.LastKey;

    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    int? IKeyboard.Pending => Bus.Typing.Pending;

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Hold(key, down: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, down: false);

    private bool Hold(int key, bool down)
    {
        Zx81Key matrix = (Zx81Key)(key - FirstMatrixKey);
        if (key < FirstMatrixKey || !Enum.IsDefined(matrix)) { return false; }
        Bus.Keyboard.SetKey(matrix, down);
        return true;
    }

    string IMachine.Id => "zx81";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Display;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((Zx81MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Clock;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ClockHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, 0);

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.AreaAt((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Zx81MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Kind(Bus.AreaAt((ushort)address)) == MemoryKind.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} is not RAM.", nameof(address));
        }

        Bus.Write((ushort)address, value);
    }

    private static MemoryKind Kind(Zx81MemoryArea area) => area switch
    {
        Zx81MemoryArea.Ram => MemoryKind.Ram,
        Zx81MemoryArea.Rom => MemoryKind.Rom,
        _ => MemoryKind.None
    };
}
