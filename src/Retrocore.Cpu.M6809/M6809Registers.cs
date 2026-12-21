// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6809;

/// <summary>
///  The MC6809's and HD6309's programmer-visible registers. The internal latch later instructions see, whether NMI is
///  armed, is <see cref="M6809Latches"/>.
/// </summary>
public struct M6809Registers
{
    /// <summary>
    ///  Gets or sets accumulator A.
    /// </summary>
    public byte A { readonly get; set; }

    /// <summary>
    ///  Gets or sets accumulator B.
    /// </summary>
    public byte B { readonly get; set; }

    /// <summary>
    ///  Gets or sets index register X.
    /// </summary>
    public ushort X { readonly get; set; }

    /// <summary>
    ///  Gets or sets index register Y.
    /// </summary>
    public ushort Y { readonly get; set; }

    /// <summary>
    ///  Gets or sets user stack pointer U.
    /// </summary>
    public ushort U { readonly get; set; }

    /// <summary>
    ///  Gets or sets system stack pointer S.
    /// </summary>
    public ushort S { readonly get; set; }

    /// <summary>
    ///  Gets or sets program counter PC.
    /// </summary>
    public ushort PC { readonly get; set; }

    /// <summary>
    ///  Gets or sets direct-page register DP.
    /// </summary>
    public byte DP { readonly get; set; }

    /// <summary>
    ///  Gets or sets condition-code register CC.
    /// </summary>
    public byte CC { readonly get; set; }

    /// <summary>
    ///  Gets or sets condition-code register CC as typed flags.
    /// </summary>
    public M6809ConditionCode Flags
    {
        readonly get => (M6809ConditionCode)CC;
        set => CC = (byte)value;
    }

    /// <summary>
    ///  Gets or sets the combined D accumulator (A is high, B is low).
    /// </summary>
    public ushort D
    {
        readonly get => (ushort)((A << 8) | B);
        set
        {
            A = (byte)(value >> 8);
            B = (byte)value;
        }
    }

    /// <summary>
    ///  Gets or sets the HD6309's accumulator E. The 6809 has no such register and leaves it zero.
    /// </summary>
    public byte E { readonly get; set; }

    /// <summary>
    ///  Gets or sets the HD6309's accumulator F. The 6809 has no such register and leaves it zero.
    /// </summary>
    public byte F { readonly get; set; }

    /// <summary>
    ///  Gets or sets the HD6309's register V, which only the inter-register instructions reach and reset keeps.
    /// </summary>
    public ushort V { readonly get; set; }

    /// <summary>
    ///  Gets or sets the HD6309's mode and error register MD.
    /// </summary>
    public byte MD { readonly get; set; }

    /// <summary>
    ///  Gets or sets the HD6309's mode and error register MD as typed flags.
    /// </summary>
    public HD6309Mode Mode
    {
        readonly get => (HD6309Mode)MD;
        set => MD = (byte)value;
    }

    /// <summary>
    ///  Gets or sets the HD6309's combined W accumulator (E is high, F is low).
    /// </summary>
    public ushort W
    {
        readonly get => (ushort)((E << 8) | F);
        set
        {
            E = (byte)(value >> 8);
            F = (byte)value;
        }
    }

    /// <summary>
    ///  Gets or sets the HD6309's combined Q accumulator (D is high, W is low).
    /// </summary>
    public uint Q
    {
        readonly get => ((uint)D << 16) | W;
        set
        {
            D = (ushort)(value >> 16);
            W = (ushort)value;
        }
    }

    /// <summary>
    ///  Whether the HD6309 runs in native mode; always false on the 6809, whose MD stays zero.
    /// </summary>
    internal readonly bool IsNative => (MD & (byte)HD6309Mode.Native) != 0;
}
