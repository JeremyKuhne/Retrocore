// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using System.Security.Cryptography;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  Completes the data transfer of a PET's LOAD from a 4040, once the drive has found the file and sent its address.
/// </summary>
/// <param name="target">The machine.</param>
/// <remarks>
///  <para>
///   BASIC and the drive's DOS open the file, print their messages and report their errors as ever. When LOAD's loop
///   calls <c>ACPTR</c> for one of the program's bytes (<c>LD15_4</c> in <c>Kernal2.asm</c> and <c>Kernal4.asm</c>) and
///   the DOS waits for the PET to be ready for it, none of that byte has moved yet. This then stores the bytes the DOS
///   has left to send, reading the rest of the file from the disk by the DOS's rules, and goes on where the loop ends.
///   The kernal then tells the drive to stop talking and closes the file, as at the end of any LOAD. To the DOS the file
///   is closed early, as when STOP ends a LOAD.
///  </para>
///  <para>
///   It can start at any byte, so a moment that doesn't suit, such as an interrupt just then or a block still being
///   read ahead, costs only the time until one does.
///  </para>
/// </remarks>
internal sealed class PetDiskSkip(PetDebugTarget target) : IDiskSkip
{
    // The kernal's variables, which BASIC 2's and BASIC 4's have at the same places, by the names their sources give.
    private const ushort IoStatus = 0x96;
    private const ushort StopKeyRow = 0x9B;
    private const ushort VerifyFlag = 0x9D;
    private const ushort FileNameLength = 0xD1;
    private const ushort SecondaryAddress = 0xD3;
    private const ushort Device = 0xD4;
    private const ushort FileName = 0xDA;
    private const ushort StoreAddress = 0xFB;
    private const ushort StackPage = 0x0100;

    private const byte StopPressed = 0xEF;
    private const byte LoadSecondary = 0x60;
    private const byte EndOfFile = 0x40;

    // BASIC's own variables are below.
    private const int LowestAddress = 0x0400;

    private readonly PetMachine _machine = target.Machine;
    private PetKernalLayout? _kernal;
    private bool _isIdentified;
    private bool _refused;
    private ulong _retryAt;
    private Cbm4040? _skipped;
    private ulong _skippedUntil;

    /// <inheritdoc/>
    public bool MaySkip
    {
        get
        {
            foreach (Cbm4040 unit in _machine.Disks)
            {
                if (unit.IsTalking) { return true; }
            }

            _refused = false;
            return false;
        }
    }

    // Where the kernal has LOAD, or null without one that is known. 901465-03 and 901465-22 are the chips at $F000.
    private PetKernalLayout? Load
    {
        get
        {
            if (_isIdentified) { return _kernal; }
            byte[] chip = new byte[0x1000];
            for (int i = 0; i < chip.Length; i++) { chip[i] = Peek((ushort)(0xF000 + i)); }
            _kernal = Convert.ToHexString(SHA256.HashData(chip)) switch
            {
                "056D5E84A6E4F2B5B40A4109F49515C2496A4BF99139A9F59ABE486DED5CD03D" =>
                    new(Start: 0xF322, ByteReturn: 0xF360, Done: 0xF387, End: 0xF395, Receive: 0xF18C),
                "7CF8678B748BDA1FFEDEE69EA54888FEB3F5EC66DCA8143375CBDF8C3DE4D573" =>
                    new(Start: 0xF356, ByteReturn: 0xF39A, Done: 0xF3C6, End: 0xF3D4, Receive: 0xF1C0),
                _ => null
            };

            _isIdentified = true;
            return _kernal;
        }
    }

    /// <inheritdoc/>
    public bool TryComplete([NotNullWhen(returnValue: true)] out IDevice? device)
    {
        device = null;
        Processor<PetBus> processor = _machine.Processor;
        if (!processor.IsInstructionBoundary
            || Load is not { } load
            || processor.Registers.ProgramCounter != load.Receive)
        {
            return false;
        }

        ulong now = target.MachineTicks;
        if (_refused && now < _retryAt) { return false; }
        ProcessorRegisters registers = processor.Registers;
        int stack = registers.StackPointer;
        if (processor.Status != ProcessorExecutionStatus.Running
            || processor.Signals != ProcessorSignals.None
            || processor.HasLatchedInterrupt
            || _machine.Bus.InterruptRequested
            || stack > 0xFD
            || Word((ushort)(StackPage + stack + 1)) != load.ByteReturn
            || Peek(IoStatus) != 0
            || Peek(StopKeyRow) == StopPressed
            || Peek(VerifyFlag) != 0
            || Peek(SecondaryAddress) != LoadSecondary
            || Talker() is not { Sending: { } drive } unit)
        {
            return false;
        }

        // The first bytes of a program that starts there may take over a vector, also where the rest could skip.
        int start = Word(StoreAddress);
        if (start < LowestAddress)
        {
            _refused = true;
            _retryAt = ulong.MaxValue;
            return false;
        }

        if (!unit.IsWaitingToSend) { return false; }
        byte[]? bytes = unit.RestOfFile();
        if (bytes is null || start + bytes.Length > _machine.Bus.Ram.Length)
        {
            // Each try reads tracks, and the next byte is seldom luckier. A program that doesn't fit never does.
            _refused = true;
            _retryAt = bytes is null ? now + (ulong)(target.MachineHertz / 10) : ulong.MaxValue;
            return false;
        }

        bytes.CopyTo(_machine.Bus.Ram[start..]);
        int end = start + bytes.Length;
        _machine.Bus.Ram[StoreAddress] = (byte)end;
        _machine.Bus.Ram[StoreAddress + 1] = (byte)(end >> 8);
        _machine.Bus.Ram[IoStatus] = EndOfFile;

        // As the loop's last instructions leave them: the call returned, with the byte in A and X, Y from VERCK, and the
        // flags of "bit CQSTAT" and, for carry, of the shifts that tested the read timeout.
        registers.StackPointer = (byte)(stack + 2);
        registers.Accumulator = registers.X = bytes[^1];
        registers.Y = 0;
        registers.Status &= ~(StatusRegister.Negative | StatusRegister.Zero | StatusRegister.Carry);
        registers.Status |= StatusRegister.Overflow;
        if ((bytes[^1] & EndOfFile) == 0) { registers.Status |= StatusRegister.Zero; }
        registers.ProgramCounter = load.Done;
        processor.Registers = registers;

        // The drive's motor runs on after the file is closed.
        _skipped = unit;
        _skippedUntil = now + (ulong)(target.MachineHertz / 2);
        device = drive;
        return true;
    }

    /// <inheritdoc/>
    public bool IsPending(IDevice device)
    {
        if (_skipped is { } skipped && (ReferenceEquals(skipped.Drive0, device) || ReferenceEquals(skipped.Drive1, device)))
        {
            if (target.MachineTicks < _skippedUntil || !skipped.HasJob) { return true; }
            _skipped = null;
        }

        if (Talker() is not { HasDos2: true } unit
            || !(ReferenceEquals(unit.Drive0, device) || ReferenceEquals(unit.Drive1, device)))
        {
            return false;
        }

        if (!unit.IsTalking) { _refused = false; }
        return !_refused
            && Load is { } load
            && Peek(VerifyFlag) == 0
            && Peek(FileNameLength) != 0
            && Peek(Word(FileName)) != (byte)'$'
            && IsLoading(load);
    }

    // The drive LOAD reads.
    private Cbm4040? Talker()
    {
        byte address = Peek(Device);
        foreach (Cbm4040 unit in _machine.Disks)
        {
            if (unit.Address == address) { return unit; }
        }

        return null;
    }

    // Whether the processor is in the part of LOAD that reads the bus, or in something it called.
    private bool IsLoading(PetKernalLayout load)
    {
        // An RTS has taken the address off the stack before it goes there.
        Processor<PetBus> processor = _machine.Processor;
        ProcessorRegisters registers = processor.Registers;
        if (InLoad(registers.ProgramCounter)) { return true; }
        for (int at = registers.StackPointer + (processor.IsInstructionBoundary ? 1 : -1); at < 0xFF; at++)
        {
            if (InLoad(Word((ushort)(StackPage + at)))) { return true; }
        }

        return false;

        bool InLoad(int address) => address >= load.Start && address < load.End;
    }

    private byte Peek(ushort address) => _machine.Bus.Peek(address);

    private ushort Word(ushort address) => (ushort)(Peek(address) | (Peek((ushort)(address + 1)) << 8));
}
