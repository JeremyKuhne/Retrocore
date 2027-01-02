// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using System.Security.Cryptography;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  Completes the data transfer of a Commodore 64's or VIC-20's LOAD from a 1541 or 1540, once the drive has found the
///  file and sent its address.
/// </summary>
/// <typeparam name="TBus">The machine's bus.</typeparam>
/// <param name="target">The machine.</param>
/// <param name="processor">Its processor.</param>
/// <param name="layout">Where its kernal has LOAD.</param>
/// <remarks>
///  <para>
///   The kernal and the drive's DOS open the file, print their messages and report their errors as ever. When LOAD
///   asks for one of the program's bytes and the DOS has it ready (<c>Serial::ReceiveByte</c> in the kernal's source,
///   <c>Kernal.Serial.asm</c>), none of that byte has moved yet. This then stores the bytes the DOS has left to send,
///   reading the rest of the file from the disk by the DOS's rules, and goes on where LOAD's loop ends, with the
///   registers and the status the last byte leaves. The kernal then tells the drive to stop talking and closes the
///   file, as at the end of any LOAD. To the DOS the file is closed early, as when STOP ends a LOAD, and it puts its
///   own variables right.
///  </para>
///  <para>
///   It can start at any byte, so a moment that doesn't suit, such as an interrupt just then, costs one byte's time.
///  </para>
/// </remarks>
internal abstract class SerialDiskSkip<TBus>(
    IDebugTarget target,
    Processor<TBus> processor,
    SerialKernalLayout layout) : IDiskSkip
    where TBus : IBus<ushort, byte>
{
    // The kernal's variables, which both machines have at the same places, by the names its source gives them.
    private const ushort IoStatus = 0x90;
    private const ushort StopKeyRow = 0x91;
    private const ushort VerifyFlag = 0x93;
    private const ushort ReceivedByte = 0xA4;
    private const ushort EndAddress = 0xAE;
    private const ushort FileNameLength = 0xB7;
    private const ushort SecondaryAddress = 0xB9;
    private const ushort Device = 0xBA;
    private const ushort FileName = 0xBB;
    private const ushort StackPage = 0x0100;

    private const byte LoadSecondary = 0x60;
    private const byte EndOfFile = 0x40;

    // From the loop to the last byte of its call for a byte, which is the return address on the stack.
    private const int ByteReturn = 0x10;

    // From the loop to the call after it that tells the drive to stop talking, and to the end of LOAD's serial part.
    private const int LoopLength = 0x35;
    private const int SerialPartLength = 0x3D;

    // A program that loads over the stack or the vectors at $0300 can take over before its last byte.
    private const int LowestAddress = 0x0400;

    // A write to $FF00 can start a RAM expansion's transfer, and the processor's vectors are there.
    private const int HighestEnd = 0xFF00;

    private readonly ushort _loop = layout.Loop;
    private readonly ushort _ready = layout.Ready;
    private bool? _hasKernal;
    private bool _refused;
    private ulong _retryAt;
    private Cbm1541? _skipped;
    private ulong _skippedUntil;

    /// <summary>
    ///  Gets the machine's drives that are 1541s or 1540s.
    /// </summary>
    protected abstract IEnumerable<Cbm1541> Drives { get; }

    /// <summary>
    ///  Gets whether the processor reads the kernal at LOAD now, rather than RAM or a cartridge.
    /// </summary>
    protected abstract bool IsKernalMapped { get; }

    /// <summary>
    ///  Reads a byte of the kernal's chip, whatever is mapped over it.
    /// </summary>
    /// <param name="address">The address, from <c>$E000</c>.</param>
    /// <returns>The byte.</returns>
    protected abstract byte PeekKernal(ushort address);

    /// <summary>
    ///  Reads a byte as the processor would, without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    protected abstract byte Peek(ushort address);

    /// <summary>
    ///  Writes a byte as the processor does.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    protected abstract void Write(ushort address, byte value);

    /// <summary>
    ///  Gets whether a write to an address goes to memory and does nothing else.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is memory.</returns>
    protected abstract bool IsMemory(ushort address);

    /// <inheritdoc/>
    public bool MaySkip
    {
        get
        {
            foreach (Cbm1541 drive in Drives)
            {
                if (drive.IsTalking) { return true; }
            }

            _refused = false;
            return false;
        }
    }

    private bool HasKernal
    {
        get
        {
            if (_hasKernal is { } known) { return known; }
            byte[] kernal = new byte[0x2000];
            for (int i = 0; i < kernal.Length; i++) { kernal[i] = PeekKernal((ushort)(0xE000 + i)); }
            _hasKernal = layout.Hashes.Contains(Convert.ToHexString(SHA256.HashData(kernal)));
            return _hasKernal.Value;
        }
    }

    /// <inheritdoc/>
    public bool TryComplete([NotNullWhen(returnValue: true)] out IDevice? device)
    {
        device = null;
        if (!processor.IsInstructionBoundary || processor.Registers.ProgramCounter != _ready) { return false; }
        ulong now = target.MachineTicks;
        if (_refused && now < _retryAt) { return false; }
        ProcessorRegisters registers = processor.Registers;
        int stack = registers.StackPointer;
        if (processor.Status != ProcessorExecutionStatus.Running
            || processor.Signals != ProcessorSignals.None
            || processor.HasLatchedInterrupt
            || stack > 0xFD
            || Word((ushort)(StackPage + stack + 1)) != _loop + ByteReturn
            || !IsKernalMapped
            || !HasKernal
            || Peek(IoStatus) != 0
            || Peek(StopKeyRow) == layout.StopPressed
            || Peek(VerifyFlag) != 0
            || Peek(SecondaryAddress) != LoadSecondary
            || Talker() is not { IsWaitingToSend: true } drive)
        {
            return false;
        }

        int start = Word(EndAddress);
        byte[]? bytes = drive.RestOfFile();
        if (bytes is null || !IsSafe(start, bytes.Length))
        {
            // Each try reads tracks, and the next byte is seldom luckier. An address that can't skip refuses the rest of
            // the file, also once the address has moved on to memory: the bytes before may have taken over a vector.
            _refused = true;
            _retryAt = bytes is null ? now + (ulong)(target.MachineHertz / 10) : ulong.MaxValue;
            return false;
        }

        for (int i = 0; i < bytes.Length; i++) { Write((ushort)(start + i), bytes[i]); }
        int end = start + bytes.Length;
        Write(EndAddress, (byte)end);
        Write(EndAddress + 1, (byte)(end >> 8));
        Write(IoStatus, EndOfFile);
        Write(ReceivedByte, bytes[^1]);

        // As the loop's last instructions leave them: the call returned, with interrupts on, the byte in A and X, Y
        // from VerifyFlag, and the flags of "bit IoStatus" and, for carry, of the shifts that tested the read timeout.
        registers.StackPointer = (byte)(stack + 2);
        registers.Accumulator = registers.X = bytes[^1];
        registers.Y = 0;
        registers.Status &= ~(StatusRegister.Negative | StatusRegister.Zero | StatusRegister.Carry);
        registers.Status &= ~StatusRegister.IRQBDisable;
        registers.Status |= StatusRegister.Overflow;
        if ((bytes[^1] & EndOfFile) == 0) { registers.Status |= StatusRegister.Zero; }
        registers.ProgramCounter = (ushort)(_loop + LoopLength);
        processor.Registers = registers;

        // Time, with much to spare, for the drive to finish a block it was reading ahead, a turn of the disk or two,
        // and to close the file.
        _skipped = drive;
        _skippedUntil = now + (ulong)(target.MachineHertz / 2);
        device = drive.Drive;
        return true;
    }

    /// <inheritdoc/>
    public bool IsPending(IDevice device)
    {
        if (_skipped is { } skipped && ReferenceEquals(skipped.Drive, device))
        {
            if (target.MachineTicks < _skippedUntil || skipped.IsMotorStopping) { return true; }
            _skipped = null;
        }

        if (Talker() is not { } drive || !ReferenceEquals(drive.Drive, device)) { return false; }
        if (!drive.IsTalking) { _refused = false; }
        return !_refused
            && drive.HasCommodoreDos
            && IsKernalMapped
            && HasKernal
            && Peek(VerifyFlag) == 0
            && Peek(FileNameLength) != 0
            && Peek(Word(FileName)) != (byte)'$'
            && IsLoading();
    }

    // The drive LOAD reads, if it is a 1541 or 1540.
    private Cbm1541? Talker()
    {
        byte address = Peek(Device);
        foreach (Cbm1541 drive in Drives)
        {
            if (drive.Address == address) { return drive; }
        }

        return null;
    }

    // Whether the processor is in the serial part of LOAD, or in something it called.
    private bool IsLoading()
    {
        // An RTS has taken the address off the stack before it goes there.
        ProcessorRegisters registers = processor.Registers;
        if (InLoad(registers.ProgramCounter)) { return true; }
        for (int at = registers.StackPointer + (processor.IsInstructionBoundary ? 1 : -1); at < 0xFF; at++)
        {
            if (InLoad(Word((ushort)(StackPage + at)))) { return true; }
        }

        return false;

        bool InLoad(int address) => address >= layout.Load && address < _loop + SerialPartLength;
    }

    private bool IsSafe(int start, int length)
    {
        if (start < LowestAddress || start + length > HighestEnd) { return false; }
        for (int address = start; address < start + length; address++)
        {
            if (!IsMemory((ushort)address)) { return false; }
        }

        return true;
    }

    private ushort Word(ushort address) => (ushort)(Peek(address) | (Peek((ushort)(address + 1)) << 8));
}
