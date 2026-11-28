// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Documentation;

/// <summary>
///  A place a <see cref="DocumentationDiagnostic"/> involves besides its own, such as the <c>;;</c> section that the
///  code contradicts.
/// </summary>
/// <param name="Message">What the place is, as "Keeps: of PRBYTE".</param>
/// <param name="Path">The source path.</param>
/// <param name="Line">The zero-based line.</param>
public sealed record DocumentationRelated(string Message, string Path, int Line);
