// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  A Sol-20 or Sol-10's model, memory, DIP switches, and options (<em>Sol Systems Manual</em>, 730000, 4th printing,
///  Feb 1978, §I, §7.5.5 p. VII-13, §8.5.4 p. VIII-32).
/// </summary>
public sealed class SolConfiguration
{
    /// <summary>
    ///  The number of S-100 expansion slots on a Sol-20 backplane (p. I-3).
    /// </summary>
    public const int MaximumSol20Slots = 5;

    /// <summary>
    ///  The maximum S-100 RAM below the onboard <c>$C000</c>–<c>$CFFF</c> page on a Sol-20, in kilobytes.
    /// </summary>
    public const int MaximumSol20RamKilobytes = 48;

    /// <summary>
    ///  Gets or sets the Sol model.
    /// </summary>
    public SolModel Model { get; set; } = SolModel.Sol20;

    /// <summary>
    ///  Gets or sets the S-100 RAM from address <c>$0000</c>, in kilobytes, or <see langword="null"/> for the model's
    ///  default (48 KB on a Sol-20, 0 KB on a Sol-10).
    /// </summary>
    public int? RamKilobytes { get; set; }

    /// <summary>
    ///  Gets the effective S-100 RAM size in kilobytes after applying model defaults.
    /// </summary>
    public int EffectiveRamKilobytes => RamKilobytes ?? (Model == SolModel.Sol20 ? MaximumSol20RamKilobytes : 0);

    /// <summary>
    ///  Gets the number of S-100 expansion slots fitted for this model (5 on a Sol-20, 0 on a Sol-10).
    /// </summary>
    public int SlotCount => Model == SolModel.Sol20 ? MaximumSol20Slots : 0;

    /// <summary>
    ///  Gets or sets the sense switches (<c>S2</c>) read by <c>IN $FF</c>. An open switch reads <c>1</c>; a closed
    ///  switch reads <c>0</c> (Table 8-1, p. VIII-20).
    /// </summary>
    public byte SenseSwitches { get; set; } = 0xFF;

    /// <summary>
    ///  Gets or sets whether control characters (<c>$00</c>–<c>$1F</c>) are blanked on screen (<c>S1-3</c>, p. VII-13).
    /// </summary>
    public bool BlankControlCharacters { get; set; }

    /// <summary>
    ///  Gets or sets whether video polarity is reversed (dark characters on a light background; p. VIII-32).
    /// </summary>
    public bool ReverseVideo { get; set; }

    /// <summary>
    ///  Gets or sets the cursor mode selected by <c>S1-5</c> (BLINK) and <c>S1-6</c> (SOLID) (p. VIII-32).
    /// </summary>
    public SolCursorMode Cursor { get; set; } = SolCursorMode.Solid;

    /// <summary>
    ///  Gets or sets the built-in character generator ROM used when <see cref="SolRoms.CharacterGenerator"/> is empty
    ///  (Table 1-1, p. I-5).
    /// </summary>
    public SolCharacterSet CharacterSet { get; set; } = SolCharacterSet.Mcm6574;

    /// <summary>
    ///  Gets or sets whether the keyboard starts with its <c>UPPER CASE</c> latch engaged.
    /// </summary>
    public bool UpperCase { get; set; }

    /// <summary>
    ///  Gets or sets the serial port baud rate selected by <c>S3</c> (<c>0</c> when no clock switch is ON, or
    ///  <c>75</c>, <c>110</c>, <c>150</c>, <c>300</c>, <c>600</c>, <c>1200</c>, <c>2400</c>, <c>4800</c>, or
    ///  <c>9600</c>; §7.5.7–7.5.11 pp. VII-14..15, Table 7-2, §7.9.2 pp. VII-30..31).
    /// </summary>
    public int SerialBaudRate { get; set; } = 9600;

    /// <summary>
    ///  Gets or sets the serial word length in data bits (<c>S4-2</c>/<c>S4-3</c>, <c>5</c> to <c>8</c>; Table 7-3,
    ///  p. VII-15).
    /// </summary>
    public int SerialDataBits { get; set; } = 8;

    /// <summary>
    ///  Gets or sets the serial parity mode (<c>S4-5</c> <c>PI</c> and <c>S4-1</c> <c>EPE</c>; §7.5.8 &amp; §7.5.10,
    ///  pp. VII-14..15).
    /// </summary>
    public SolSerialParity SerialParity { get; set; } = SolSerialParity.None;

    /// <summary>
    ///  Gets or sets the serial stop bit count (<c>S4-4</c> <c>SBS</c>: <c>1</c> or <c>2</c>, where 5-bit characters
    ///  with <c>2</c> transmit 1.5 stop bits; §7.5.8, §7.5.10, p. VII-15).
    /// </summary>
    public int SerialStopBits { get; set; } = 2;

    /// <summary>
    ///  Gets or sets whether <c>S4-6</c> selects half-duplex loopback from transmitter output to receiver input
    ///  while still driving external <c>J1</c> TX (§7.5.11, p. VII-16; §7.9.2, pp. VII-30..31).
    /// </summary>
    public bool SerialHalfDuplex { get; set; }

    /// <summary>
    ///  Checks that all settings are valid for the selected model.
    /// </summary>
    /// <exception cref="ArgumentException">A setting is undefined or out of range for the model.</exception>
    public void Validate()
    {
        if (!Enum.IsDefined(Model))
        {
            throw new ArgumentException("The Sol model must be Sol20 or Sol10.");
        }

        if (!Enum.IsDefined(Cursor))
        {
            throw new ArgumentException("The cursor mode must be Solid, Blinking, or None.");
        }

        if (!Enum.IsDefined(CharacterSet))
        {
            throw new ArgumentException("The character set must be Mcm6574 or Mcm6575.");
        }

        if (!IsValidSerialBaudRate(SerialBaudRate))
        {
            throw new ArgumentException(
                "The serial baud rate must be 0, 75, 110, 150, 300, 600, 1200, 2400, 4800, or 9600.");
        }

        if (SerialDataBits is < 5 or > 8)
        {
            throw new ArgumentException("The serial data bit count must be 5, 6, 7, or 8.");
        }

        if (!Enum.IsDefined(SerialParity))
        {
            throw new ArgumentException("The serial parity mode must be None, Even, or Odd.");
        }

        if (SerialStopBits is not (1 or 2))
        {
            throw new ArgumentException("The serial stop bit count must be 1 or 2.");
        }

        if (Model == SolModel.Sol10)
        {
            if (RamKilobytes is not (null or 0))
            {
                throw new ArgumentException("The Sol-10 has no S-100 slots and takes no S-100 RAM.");
            }
        }
        else if (EffectiveRamKilobytes is < 0 or > MaximumSol20RamKilobytes)
        {
            throw new ArgumentException($"The Sol-20 takes 0 to {MaximumSol20RamKilobytes} KB of S-100 RAM.");
        }
    }

    private static bool IsValidSerialBaudRate(int baudRate) => baudRate is
        0 or 75 or 110 or 150 or 300 or 600 or 1200 or 2400 or 4800 or 9600;
}
