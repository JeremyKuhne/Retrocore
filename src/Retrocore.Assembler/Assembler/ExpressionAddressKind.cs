// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  The origin of a value's address arithmetic, independent of how many bits its numeric value occupies.
/// </summary>
/// <param name="BankSize">Zero for a scalar, -1 for a linear address, or the defining CPU's program bank size.</param>
/// <param name="Ca65Size">The ca65 segment's address size in bytes, or zero without a declaration.</param>
internal readonly record struct ExpressionAddressKind(int BankSize, byte Ca65Size = 0)
{
    /// <summary>
    ///  A number or an unqualified offset.
    /// </summary>
    internal static readonly ExpressionAddressKind Scalar = default;

    /// <summary>
    ///  A full bus address, such as a linear location or a bank-qualified literal.
    /// </summary>
    internal static readonly ExpressionAddressKind Qualified = new(-1);
}
