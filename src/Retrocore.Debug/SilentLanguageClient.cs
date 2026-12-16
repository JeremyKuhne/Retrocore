// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Language;

namespace Retrocore.Debug;

/// <summary>
///  A language client that publishes nothing, for a command that reads a workspace's diagnostics itself, as
///  <c>--check-disassembly</c> does.
/// </summary>
internal sealed class SilentLanguageClient : ILanguageClient
{
    /// <inheritdoc/>
    public void PublishDiagnostics(DocumentUri uri, IEnumerable<Diagnostic> diagnostics)
    {
    }
}
