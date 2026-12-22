// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips.Scsi;

namespace Retrocore.Tests;

/// <summary>
///  A program that drives an <see cref="Ncr5380"/>'s registers as an initiator: programmed input and output by the
///  NCR design manual's section 10.1, and selection by its appendix's driver.
/// </summary>
internal sealed class ScsiHost
{
    /// <summary>
    ///  Data to the target; the phases are MSG, C/D and I/O, as the target command register has them.
    /// </summary>
    public const byte DataOut = 0;

    /// <summary>
    ///  Data from the target.
    /// </summary>
    public const byte DataIn = 1;

    /// <summary>
    ///  A command's bytes.
    /// </summary>
    public const byte Command = 2;

    /// <summary>
    ///  The command's status.
    /// </summary>
    public const byte Status = 3;

    /// <summary>
    ///  A message to the target.
    /// </summary>
    public const byte MessageOut = 6;

    /// <summary>
    ///  A message from the target.
    /// </summary>
    public const byte MessageIn = 7;

    /// <summary>
    ///  Creates the chip on a bus of its own.
    /// </summary>
    public ScsiHost()
    {
        Chip = new(Bus);
    }

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public ScsiBus Bus { get; } = new();

    /// <summary>
    ///  Gets the chip.
    /// </summary>
    public Ncr5380 Chip { get; }

    /// <summary>
    ///  Gets the phase the target asks for, or null where it doesn't ask.
    /// </summary>
    public int? Phase
    {
        get
        {
            byte status = Chip.Read(4);
            return (status & 0x20) == 0 ? null : (status >> 2) & 7;
        }
    }

    /// <summary>
    ///  Gets whether BSY and SEL are false.
    /// </summary>
    public bool IsFree => (Chip.Read(4) & 0x42) == 0;

    /// <summary>
    ///  Arbitrates and selects a target.
    /// </summary>
    /// <param name="id">The target's ID.</param>
    /// <param name="attention">Whether to assert ATN for a message.</param>
    /// <returns>Whether it answered.</returns>
    public bool Select(int id, bool attention = false)
    {
        Chip.Write(3, 0);
        Chip.Write(0, 0x80);
        Chip.Write(2, 0x01);
        Assert.AreEqual(0x40, Chip.Read(1) & 0x60);
        Chip.Write(1, 0x0C);
        Chip.Write(0, (byte)(0x80 | (1 << id)));
        byte selection = (byte)(attention ? 0x07 : 0x05);
        Chip.Write(1, (byte)(selection | 0x08));
        Chip.Write(2, 0);
        Chip.Write(1, selection);
        bool answers = (Chip.Read(4) & 0x40) != 0;
        Chip.Write(1, (byte)(answers && attention ? 0x02 : 0));
        return answers;
    }

    /// <summary>
    ///  Sends bytes in a phase by hand, dropping ATN before the last where it is a message.
    /// </summary>
    /// <param name="phase">The phase.</param>
    /// <param name="bytes">The bytes.</param>
    public void Send(byte phase, params ReadOnlySpan<byte> bytes)
    {
        Chip.Write(3, phase);
        for (int i = 0; i < bytes.Length; i++)
        {
            Assert.AreEqual(phase, Phase, $"byte {i}");
            byte attention = (byte)(phase == MessageOut && i < bytes.Length - 1 ? 0x02 : 0);
            Chip.Write(0, bytes[i]);
            Chip.Write(1, (byte)(attention | 0x01));
            Chip.Write(1, (byte)(attention | 0x11));
            Assert.AreEqual(0, Chip.Read(4) & 0x20);
            Chip.Write(1, attention);
        }
    }

    /// <summary>
    ///  Receives bytes in a phase by hand, for as long as the target sends them.
    /// </summary>
    /// <param name="phase">The phase.</param>
    /// <param name="limit">The most bytes to take.</param>
    /// <param name="attention">Whether to assert ATN with the last of them.</param>
    /// <returns>The bytes.</returns>
    public byte[] Receive(byte phase, int limit = int.MaxValue, bool attention = false)
    {
        List<byte> bytes = [];
        Chip.Write(3, phase);
        while (bytes.Count < limit && Phase == phase)
        {
            bytes.Add(Chip.Read(0));
            byte command = (byte)(attention && bytes.Count == limit ? 0x02 : 0);
            Chip.Write(1, (byte)(command | 0x10));
            Assert.AreEqual(0, Chip.Read(4) & 0x20);
            Chip.Write(1, command);
        }

        return [.. bytes];
    }

    /// <summary>
    ///  Takes the status and the message after it.
    /// </summary>
    /// <returns>The two bytes.</returns>
    public (byte Status, byte Message) Finish() => (Receive(Status).Single(), Receive(MessageIn).Single());

    /// <summary>
    ///  Runs a command that gives data or none.
    /// </summary>
    /// <param name="id">The target's ID.</param>
    /// <param name="command">The command's bytes.</param>
    /// <returns>The data and the status.</returns>
    public (byte[] Data, byte Status) Run(int id, params ReadOnlySpan<byte> command)
    {
        Assert.IsTrue(Select(id));
        Send(Command, command);
        byte[] data = Receive(DataIn);
        (byte status, byte message) = Finish();
        Assert.AreEqual(0, message);
        Assert.IsTrue(IsFree);
        return (data, status);
    }

    /// <summary>
    ///  Runs a command that takes data.
    /// </summary>
    /// <param name="id">The target's ID.</param>
    /// <param name="command">The command's bytes.</param>
    /// <param name="data">The data.</param>
    /// <returns>The status.</returns>
    public byte RunWith(int id, ReadOnlySpan<byte> command, ReadOnlySpan<byte> data)
    {
        Assert.IsTrue(Select(id));
        Send(Command, command);
        Send(DataOut, data);
        (byte status, byte message) = Finish();
        Assert.AreEqual(0, message);
        Assert.IsTrue(IsFree);
        return status;
    }
}
