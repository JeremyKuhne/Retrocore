// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  A debugger-visible view of an architectural register.
/// </summary>
/// <param name="Name">The visible name.</param>
/// <param name="Register">The underlying register.</param>
/// <param name="Offset">The least significant bit of the view.</param>
/// <param name="Bits">The width of the view.</param>
/// <param name="Line">The line declaring the view.</param>
internal sealed record IsaRegisterAlias(string Name, string Register, int Offset, int Bits, int Line);
