// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  A cartridge's hardware, numbered as <c>.car</c> files' headers number them.
/// </summary>
public enum AtariCartridgeType
{
    /// <summary>
    ///  8 KB at <c>$A000-$BFFF</c> in the left slot.
    /// </summary>
    Standard8 = 1,

    /// <summary>
    ///  16 KB at <c>$8000-$BFFF</c> in the left slot.
    /// </summary>
    Standard16 = 2,

    /// <summary>
    ///  OSS 034M, 16 KB in two chips: as <see cref="Oss043"/>, with its second and third 4 KB the other way around.
    /// </summary>
    Oss034 = 3,

    /// <summary>
    ///  Williams 64 KB: eight 8 KB banks at <c>$A000</c>, chosen by an access to <c>$D500-$D507</c>; an access to
    ///  <c>$D508-$D50F</c> turns the cartridge off. A4 to A7 aren't decoded, so every 16 addresses do the same.
    /// </summary>
    Williams64 = 8,

    /// <summary>
    ///  Express 64 KB: as Williams, at <c>$D570-$D57F</c>, the bank number inverted.
    /// </summary>
    Express64 = 9,

    /// <summary>
    ///  Diamond 64 KB: as Express, at <c>$D5D0-$D5DF</c>.
    /// </summary>
    Diamond64 = 10,

    /// <summary>
    ///  SpartaDOS X 64 KB: as Express, at <c>$D5E0-$D5EF</c>.
    /// </summary>
    SpartaDos64 = 11,

    /// <summary>
    ///  XEGS 32 KB: a bank written to <c>$D5xx</c> at <c>$8000-$9FFF</c>, the last bank fixed at <c>$A000</c>.
    /// </summary>
    Xegs32 = 12,

    /// <summary>
    ///  XEGS 64 KB.
    /// </summary>
    Xegs64 = 13,

    /// <summary>
    ///  XEGS 128 KB.
    /// </summary>
    Xegs128 = 14,

    /// <summary>
    ///  OSS 091M, one 16 KB chip: three 4 KB banks at <c>$A000</c> chosen by an access to <c>$D5xx</c>, the first 4 KB
    ///  fixed at <c>$B000</c>.
    /// </summary>
    Oss091 = 15,

    /// <summary>
    ///  Atrax 128 KB: a write to <c>$D5xx</c> chooses one of sixteen banks at <c>$A000</c> by its low four bits, and
    ///  turns the cartridge off with its high bit.
    /// </summary>
    Atrax128 = 17,

    /// <summary>
    ///  Bounty Bob Strikes Back!, 40 KB: at <c>$8000</c> and at <c>$9000</c>, one of four 4 KB banks each, chosen by an
    ///  access to <c>$8FF6-$8FF9</c> and <c>$9FF6-$9FF9</c>; the last 8 KB is fixed at <c>$A000</c>.
    /// </summary>
    BountyBob = 18,

    /// <summary>
    ///  8 KB at <c>$8000-$9FFF</c> in the 800's right slot.
    /// </summary>
    Right8 = 21,

    /// <summary>
    ///  Williams 32 KB: four banks.
    /// </summary>
    Williams32 = 22,

    /// <summary>
    ///  XEGS 256 KB.
    /// </summary>
    Xegs256 = 23,

    /// <summary>
    ///  XEGS 512 KB.
    /// </summary>
    Xegs512 = 24,

    /// <summary>
    ///  XEGS 1 MB.
    /// </summary>
    Xegs1024 = 25,

    /// <summary>
    ///  Phoenix 8 KB at <c>$A000</c>: an access to <c>$D5xx</c> turns the cartridge off until the machine is powered on
    ///  again.
    /// </summary>
    Phoenix8 = 39,

    /// <summary>
    ///  Blizzard 16 KB at <c>$8000</c>: turned off as <see cref="Phoenix8"/> is.
    /// </summary>
    Blizzard16 = 40,

    /// <summary>
    ///  Atarimax 128 KB: sixteen banks at <c>$A000</c> chosen by an access to <c>$D500-$D50F</c>; <c>$D510-$D51F</c>
    ///  turns the cartridge off.
    /// </summary>
    Atarimax128 = 41,

    /// <summary>
    ///  Atarimax 1 MB: 128 banks, <c>$D500-$D57F</c>; <c>$D580-$D5FF</c> turns it off.
    /// </summary>
    Atarimax1024 = 42,

    /// <summary>
    ///  SpartaDOS X 128 KB: as <see cref="SpartaDos64"/>, but <c>$D5E0-$D5EF</c> chooses among the upper eight banks,
    ///  and <c>$D5F0-$D5FF</c> among the lower eight, or turns it off, as there.
    /// </summary>
    SpartaDos128 = 43,

    /// <summary>
    ///  OSS 8 KB: two 4 KB banks at <c>$A000</c>, the first fixed at <c>$B000</c>.
    /// </summary>
    Oss8 = 44,

    /// <summary>
    ///  OSS 043M, 16 KB in two chips: the last 4 KB fixed at <c>$B000</c>, and at <c>$A000</c> one of the others, or two
    ///  at once, whose bytes AND together, chosen by an access to <c>$D5xx</c>.
    /// </summary>
    Oss043 = 45,

    /// <summary>
    ///  Turbosoft 64 KB: eight banks at <c>$A000</c>, chosen by an access to <c>$D500-$D50F</c>; <c>$D510-$D51F</c> turns
    ///  the cartridge off.
    /// </summary>
    Turbosoft64 = 50,

    /// <summary>
    ///  Turbosoft 128 KB: sixteen banks.
    /// </summary>
    Turbosoft128 = 51,

    /// <summary>
    ///  Ultracart 32 KB: each access to <c>$D5xx</c> switches in the next of four banks at <c>$A000</c>, and the one after
    ///  the last turns the cartridge off.
    /// </summary>
    Ultracart32 = 52,

    /// <summary>
    ///  SIC! 128 KB: a write to <c>$D500-$D51F</c> chooses a 16 KB bank by its low bits, maps it at <c>$8000-$9FFF</c>
    ///  with bit 5, and unmaps it from <c>$A000-$BFFF</c> with bit 6. Its flash memory isn't written.
    /// </summary>
    Sic128 = 54,

    /// <summary>
    ///  SIC! 256 KB.
    /// </summary>
    Sic256 = 55,

    /// <summary>
    ///  SIC! 512 KB.
    /// </summary>
    Sic512 = 56
}
