// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The members of a debug target that are the same on every machine, read through the machine's capabilities, and
///  its stepping, through a stepper for its kind of CPU.
/// </summary>
/// <remarks>
///  <para>
///   A target derives from it and implements <see cref="IDebugTarget"/>: the public members here implement theirs, and
///   the target overrides the virtual ones where its machine differs.
///  </para>
/// </remarks>
/// <typeparam name="TStepper">
///  The stepper, a struct whose type arguments are structs too, so this code is compiled for each target, and the
///  stepper's <c>Step</c> and <c>Run</c> can be inlined into this class's <c>StepCycle</c> and <c>RunCycles</c>;
///  generic over the machine, a class, it would be shared by every target. The machine is held through its
///  capabilities, which are not used each cycle.
/// </typeparam>
internal abstract class MachineDebugTarget<TStepper> : DebugTargetBase where TStepper : struct, IStepper
{
    private readonly IMachine _machine;
    private readonly IMachineClock _clock;
    private readonly IMachineLifecycle _lifecycle;
    private readonly IKeyboard _keyboard;
    private readonly IMemoryInspection _memory;
    private readonly IAudioSource? _audio;
    private TStepper _stepper;
    private DebugAudioSink? _sound;
    private bool _resetPending;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <remarks>
    ///  <para>
    ///   The target's constructor then creates its <see cref="Stepper"/>, which follows calls through the target's
    ///   memory.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">The machine lacks one of the capabilities a target needs.</exception>
    protected MachineDebugTarget(IMachine machine)
    {
        ArgumentNullException.ThrowIfNull(machine);
        _machine = machine;
        _clock = machine as IMachineClock ?? throw Missing(nameof(IMachineClock));
        _lifecycle = machine as IMachineLifecycle ?? throw Missing(nameof(IMachineLifecycle));
        _keyboard = machine as IKeyboard ?? throw Missing(nameof(IKeyboard));
        _memory = machine as IMemoryInspection ?? throw Missing(nameof(IMemoryInspection));
        _audio = machine as IAudioSource;
    }

    /// <summary>
    ///  Gets the stepper, to run it in a machine's own way, as a tape boot does.
    /// </summary>
    protected ref TStepper Stepper => ref _stepper;

    /// <inheritdoc cref="IDebugTarget.Clock"/>
    public override IMachineClock Clock => _clock;

    /// <inheritdoc cref="IDebugTarget.MemoryInspection"/>
    public override IMemoryInspection MemoryInspection => _memory;

    /// <inheritdoc cref="IDebugTarget.ClockHertz"/>
    public override int ClockHertz => _clock.ReferenceHertz;

    /// <inheritdoc cref="IDebugTarget.CycleCount"/>
    public override ulong CycleCount => _stepper.CycleCount;

    /// <inheritdoc cref="IDisplay.FramesPerSecond"/>
    public override double FramesPerSecond =>
        _machine.Video is { CyclesPerFrame: > 0 } video ? (double)ClockHertz / video.CyclesPerFrame : 0;

    /// <inheritdoc cref="IDebugProcessor.IsInstructionBoundary"/>
    public override bool IsInstructionBoundary => _stepper.IsInstructionBoundary;

    /// <inheritdoc cref="IDebugProcessor.IsIdle"/>
    public override bool IsIdle => _stepper.IsIdle;

    /// <inheritdoc cref="IDebugProcessor.IsWaiting"/>
    public override bool IsWaiting => _stepper.IsWaiting;

    /// <inheritdoc cref="IDebugProcessor.InInstruction"/>
    public override bool InInstruction => _stepper.InInstruction;

    /// <inheritdoc cref="IDebugProcessor.CallStack"/>
    public override IDebugCallStack CallStack => _stepper.CallStack;

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public override int MaximumKey => _keyboard.MaximumCode;

    /// <inheritdoc cref="IInputService.PendingKeys"/>
    public override int? PendingKeys => _keyboard.Pending;

    /// <summary>
    ///  Gets the sound the panel plays: <c>off</c>, or <c>speaker</c>, the machine's sound.
    /// </summary>
    protected string SoundMode { get; private set; } = "off";

    /// <summary>
    ///  Gets the kind of reset <see cref="Reset()"/> does: the machine's reset key, or a power-on where it has none.
    /// </summary>
    protected virtual ResetKind ResetKind => ResetKind.Warm;

    /// <inheritdoc cref="IDebugMemory.Peek"/>
    public override byte Peek(uint address) => _machine.Peek(address);

    /// <inheritdoc cref="IDebugMemory.ReadArea"/>
    public override Enum ReadArea(uint address) => _memory.ReadArea(address);

    /// <inheritdoc cref="IDebugProcessor.CanPoke"/>
    public override bool CanPoke(uint address) => _memory.CanPoke(address);

    /// <inheritdoc cref="IDebugProcessor.Poke"/>
    public override void Poke(uint address, byte value) => _memory.Poke(address, value);

    /// <inheritdoc cref="IDebugProcessor.StepCycle"/>
    public override bool StepCycle() => _stepper.Step();

    /// <inheritdoc cref="IDebugTarget.RunCycles"/>
    public override void RunCycles(int cycles) => _stepper.Run(cycles);

    /// <inheritdoc cref="IInputService.Key"/>
    public override bool Key(int code) => _keyboard.Type(code);

    /// <inheritdoc cref="IDebugTarget.Reset"/>
    public override void Reset() => Reset(ResetKind);

    /// <summary>
    ///  Resets the machine, then stops where the reset's handler starts, as <see cref="TakeResetStop"/> finds it.
    /// </summary>
    /// <param name="kind">The kind of reset, one the machine supports.</param>
    protected void Reset(ResetKind kind)
    {
        _lifecycle.Reset(kind);
        _resetPending = true;
    }

    /// <inheritdoc cref="IDebugTarget.TakeResetStop"/>
    public override bool TakeResetStop()
    {
        if (!_resetPending || !IsInstructionBoundary || !_lifecycle.AtResetEntry) { return false; }
        _resetPending = false;
        return true;
    }

    /// <inheritdoc/>
    internal override (int Rate, int Channels)? AudioFormat => _sound?.Format;

    /// <inheritdoc cref="IAudioOutput.Take()"/>
    public override JsonObject? TakeAudio() => TakeAudio(out PcmBlock block) ? block.ToJson() : null;

    /// <inheritdoc cref="IAudioOutput.Take(out PcmBlock)"/>
    public override bool TakeAudio(out PcmBlock block)
    {
        if (_sound is null || _audio is null)
        {
            block = default;
            return false;
        }

        return _sound.Take(_audio, out block);
    }

    /// <summary>
    ///  Sets the sound the panel plays: <c>off</c> attaches no sink, and <c>speaker</c> one with the machine's
    ///  channels.
    /// </summary>
    /// <param name="mode"><c>off</c> or <c>speaker</c>.</param>
    /// <exception cref="ArgumentException">The mode is neither, or the machine has no sound.</exception>
    internal void SetSound(string mode)
    {
        IAudioSource audio = _audio ?? throw new ArgumentException("This machine has no sound.");
        _sound = mode switch
        {
            "off" => null,
            "speaker" => new DebugAudioSink(audio.Channels, audio.SampleRate),
            _ => throw new ArgumentException("sound must be off or speaker.")
        };

        audio.Attach(_sound);
        SoundMode = mode;
    }

    private static ArgumentException Missing(string capability) =>
        new($"The machine has no {capability}, which a debug target needs.", "machine");
}
