// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Apple's Super Serial Card: a 6551 ACIA, two blocks of switches and 2K of firmware for a printer, a modem or a
///  terminal, in any slot.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>Super Serial Card Installation and Operating Manual</i> (Apple, 1981), chapter 4 and appendix A,
///   and the card's schematic, 050-0045-A. The ports are at <c>$C080</c> plus 16 times the slot. With address line 3
///   low, a port with line 1 low reads the first block of switches and one with line 0 low the second, so <c>+1</c> is
///   the first, <c>+2</c> the second, <c>+0</c> both at once and <c>+3</c> neither; <c>+8</c> to <c>+B</c> are the 6551.
///   A switch that is on reads 0, and bit 0 of the second block is the line's Clear To Send, 0 when it is true.
///  </para>
///  <para>
///   The firmware's last page is the card's page, and the seven before it are at <c>$C800</c>-<c>$CEFF</c>. The card
///   lets go of that space at any access to <c>$CFxx</c>, not only <c>$CFFF</c>.
///  </para>
///  <para>
///   What it sends goes to <see cref="Device"/>, whose file the host names with Record, or to an
///   <see cref="ImageWriter"/> on the card's cable. The printer's handshake then drives both Data Set Ready and Data
///   Carrier Detect, as it does through the card's jumper block in its TERMINAL position, and the firmware waits for
///   it. The firmware sends text as the Apple has it, with bit 7 set, which the ImageWriter ignores and a text file is
///   saved without. With no printer, those lines and Clear To Send are true, as the card's own resistors hold them.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2SuperSerialCard : IApple2SlotCard
{
    /// <summary>
    ///  The size of the card's ROM.
    /// </summary>
    public const int RomSize = 0x800;

    /// <summary>
    ///  Apple's part number for the ROM, as a dump of it is named.
    /// </summary>
    public const string RomFileName = "341-0065-A.bin";

    // Where the card's page is in the ROM.
    private const int PageOffset = 0x700;

    // The baud rates by their number, which is also the 6551's.
    private static readonly int[] s_baudRates =
        [0, 50, 75, 110, 135, 150, 300, 600, 1200, 1800, 2400, 3600, 4800, 7200, 9600, 19200];

    [NotState("ROM")]
    private readonly byte[] _rom;
    private readonly SerialSender? _sender;

    /// <summary>
    ///  Creates a card.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="rom">The card's 2K ROM.</param>
    /// <param name="switches">Its switches that are on.</param>
    /// <param name="imageWriter">The ImageWriter on its cable, or null for none.</param>
    /// <exception cref="ArgumentException">The ROM is not 2K.</exception>
    internal Apple2SuperSerialCard(int slot, ReadOnlySpan<byte> rom, SuperSerialSwitches switches, ImageWriterModel? imageWriter)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException(
                $"The Super Serial Card's ROM ({RomFileName}) is 2 KB, not {rom.Length} bytes.",
                nameof(rom));
        }

        _rom = rom.ToArray();
        Slot = slot;
        Switches = switches;
        string controller = $"Super Serial Card in slot {slot}";
        if (imageWriter is { } model)
        {
            ImageWriter printer = new(
                Apple2Machine.ReferenceHertz,
                model,
                $"slot{slot}printer",
                $"{ImageWriter.Name(model)} (slot {slot})",
                controller);

            printer.ReadyChanged = () => Acia.DataCarrierDetect = Acia.DataSetReady = !printer.IsReady;
            Acia.Transmitted = printer.Receive;
            ImageWriter = printer;
            Device = printer.Device;
            return;
        }

        Device = OutputDevice.SerialPort(
            $"slot{slot}serial",
            $"Serial port (slot {slot})",
            "Apple II Super Serial Card",
            controller);

        _sender = new(Acia);
        Device.Input = _sender;
        Device.TextHasHighBit = true;
        Acia.Transmitted = Device.Send;
    }

    /// <summary>
    ///  Gets the baud rates the switches can choose.
    /// </summary>
    public static ReadOnlySpan<int> BaudRates => s_baudRates.AsSpan(1);

    /// <summary>
    ///  Gets the card's slot.
    /// </summary>
    public int Slot { get; }

    /// <summary>
    ///  Gets or sets the switches that are on. The firmware reads them, but for
    ///  <see cref="SuperSerialSwitches.Interrupts"/>, when a program first uses the card after a reset.
    /// </summary>
    public SuperSerialSwitches Switches { get; set; }

    /// <summary>
    ///  Gets the 6551.
    /// </summary>
    public Acia6551 Acia { get; } = new(ClockRate.FromHertz(Apple2Machine.ReferenceHertz));

    /// <summary>
    ///  Gets the ImageWriter on the card's cable, or null when what the card sends goes straight to the host's file.
    /// </summary>
    [NotStateYet]
    public ImageWriter? ImageWriter { get; }

    /// <summary>
    ///  Gets what the card sends to: the ImageWriter, or a serial port, which also takes characters from the host.
    /// </summary>
    [NotState("What was sent stays sent")]
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets the switches for a printer or for communications, with the manual's usual settings for the rest: two stop
    ///  bits at 110 baud and slower, and one above.
    /// </summary>
    /// <param name="communications">
    ///  Whether the card is for communications: eight data bits and no parity. Otherwise it is for a printer: 80
    ///  columns, off the screen, and a line feed after each carriage return.
    /// </param>
    /// <param name="baud">The baud rate, one of <see cref="BaudRates"/>.</param>
    /// <returns>The switches that are on.</returns>
    /// <remarks>
    ///  <para>
    ///   Interrupts are on for communications, for the terminal programs that need them: the firmware asks for none.
    ///   They are off for a printer, whose handshake would cause them.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentOutOfRangeException">The switches cannot choose the rate.</exception>
    public static SuperSerialSwitches SwitchesFor(bool communications, int baud = 9600)
    {
        int number = Array.IndexOf(s_baudRates, baud, startIndex: 1);
        if (number < 0)
        {
            throw new ArgumentOutOfRangeException(
                nameof(baud),
                baud,
                $"The Super Serial Card's rates are {string.Join(", ", s_baudRates[1..])}.");
        }

        SuperSerialSwitches switches = SuperSerialSwitches.Native
            | (baud > 110 ? SuperSerialSwitches.OneStopBit : 0)
            | (communications
                ? SuperSerialSwitches.Communications
                    | SuperSerialSwitches.EightBitsOrDelay
                    | SuperSerialSwitches.ParityOrWidthHigh
                    | SuperSerialSwitches.ParityOrWidthLow
                    | SuperSerialSwitches.Interrupts
                : SuperSerialSwitches.ParityOrWidthLow | SuperSerialSwitches.LineFeeds);

        // A switch that is on is a 0 in the rate's number.
        if ((number & 8) == 0) { switches |= SuperSerialSwitches.Baud8; }
        if ((number & 4) == 0) { switches |= SuperSerialSwitches.Baud4; }
        if ((number & 2) == 0) { switches |= SuperSerialSwitches.Baud2; }
        if ((number & 1) == 0) { switches |= SuperSerialSwitches.Baud1; }
        return switches;
    }

    /// <summary>
    ///  Gets the baud rate the switches choose, or 0 for the one, with all four on, that the manual reserves.
    /// </summary>
    public int SwitchBaudRate => s_baudRates[Block1 >> 4];

    // Bits 7-4 are SW1-1 to SW1-4, bit 1 SW1-5 and bit 0 SW1-6; nothing drives bits 3-2, which read 1.
    private int Block1 => 0x0C
        | Off(SuperSerialSwitches.Baud8, 0x80)
        | Off(SuperSerialSwitches.Baud4, 0x40)
        | Off(SuperSerialSwitches.Baud2, 0x20)
        | Off(SuperSerialSwitches.Baud1, 0x10)
        | Off(SuperSerialSwitches.Communications, 0x02)
        | Off(SuperSerialSwitches.Native, 0x01);

    // Bit 7 is SW2-1, bit 5 SW2-2, bits 3-2 SW2-3 and SW2-4, bit 1 SW2-5 and bit 0 Clear To Send, low when it is true;
    // nothing drives bits 6 and 4, which read 1.
    private int Block2 => 0x50
        | Off(SuperSerialSwitches.OneStopBit, 0x80)
        | Off(SuperSerialSwitches.EightBitsOrDelay, 0x20)
        | Off(SuperSerialSwitches.ParityOrWidthHigh, 0x08)
        | Off(SuperSerialSwitches.ParityOrWidthLow, 0x04)
        | Off(SuperSerialSwitches.LineFeeds, 0x02)
        | (Acia.ClearToSend ? 0x01 : 0);

    private int Off(SuperSerialSwitches position, int bit) => (Switches & position) != 0 ? 0 : bit;

    // The switches' buffers are on together at +0, +4 and nowhere else; a bus both drive reads the 0s of each.
    private byte PeekSwitches(int port) =>
        (byte)(((port & 2) == 0 ? Block1 : 0xFF) & ((port & 1) == 0 ? Block2 : 0xFF));

    /// <inheritdoc/>
    bool IApple2SlotCard.InterruptRequested =>
        Acia.Interrupt && (Switches & SuperSerialSwitches.Interrupts) != 0;

    /// <inheritdoc/>
    bool IApple2SlotCard.UsesExpansionSpace => true;

    /// <inheritdoc/>
    bool IApple2SlotCard.HasExpansionSpace { get; set; }

    /// <inheritdoc/>
    bool IApple2SlotCard.ReleasesExpansionSpaceAt(ushort address) => address >= 0xCF00;

    /// <inheritdoc/>
    byte IApple2SlotCard.ReadPort(int port, byte floatingBus) =>
        port is >= 8 and < 12 ? Acia.Read(port) : ((IApple2SlotCard)this).PeekPort(port, floatingBus);

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPort(int port, byte floatingBus) => port switch
    {
        < 8 => PeekSwitches(port),
        < 12 => Acia.Peek(port),
        _ => floatingBus
    };

    /// <inheritdoc/>
    void IApple2SlotCard.WritePort(int port, byte value)
    {
        if (port is >= 8 and < 12) { Acia.Write(port, value); }
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPage(byte offset) => _rom[PageOffset + offset];

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekExpansion(ushort address) => address < 0xCF00 ? _rom[address - 0xC800] : (byte)0xFF;

    /// <inheritdoc/>
    void IApple2SlotCard.Tick()
    {
        _sender?.Advance(1);
        Acia.Advance(1);
        ImageWriter?.Advance(1);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   RESET clears the 6551, and a character it was sending or had received unread is lost. What is on the other end
    ///   of the line goes on.
    ///  </para>
    /// </remarks>
    void IApple2SlotCard.Reset()
    {
        Acia.Reset();
        ((IApple2SlotCard)this).HasExpansionSpace = false;
    }
}
