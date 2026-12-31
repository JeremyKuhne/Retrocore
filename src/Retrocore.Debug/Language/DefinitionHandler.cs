// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug.Language;

/// <summary>
///  Goes to where a label, constant or macro is defined, in any file of the assembly.
/// </summary>
internal sealed class DefinitionHandler
{
    private readonly LanguageWorkspace _workspace;
    private readonly BasicDocuments _basic;
    private readonly PascalDocuments? _pascal;

    /// <summary>
    ///  Creates the handler.
    /// </summary>
    /// <param name="workspace">The workspace.</param>
    /// <param name="basic">The open BASIC documents.</param>
    /// <param name="pascal">The open Pascal documents, or null for none.</param>
    public DefinitionHandler(LanguageWorkspace workspace, BasicDocuments basic, PascalDocuments? pascal = null)
    {
        _workspace = workspace;
        _basic = basic;
        _pascal = pascal;
    }

    /// <summary>
    ///  Answers <c>textDocument/definition</c>.
    /// </summary>
    /// <param name="request">The request's params.</param>
    /// <returns>The definitions; none when the cursor is not on a defined name.</returns>
    public Task<IEnumerable<LspLocation>> Handle(LspParams request)
    {
        if (_basic.Get(request.TextDocument.Uri) is { } basic)
        {
            return Task.FromResult(BasicFeatures.Definition(basic, request.Position));
        }

        if (_pascal?.Get(request.TextDocument.Uri) is { } pascal)
        {
            return Task.FromResult(PascalFeatures.Definition(pascal.Program, pascal.Path, request.Position));
        }

        string path = LanguageHost.PathOf(request.TextDocument.Uri);
        if (AlsoCitations.SourceAt(_workspace, path, request.Position) is { Source.Path: { } bibliography } cited)
        {
            LspLocation row = new()
            {
                Uri = DocumentUri.FromFileSystemPath(bibliography),
                Range = new LspRange(cited.Source.Line, 0, cited.Source.Line, 0)
            };

            return Task.FromResult<IEnumerable<LspLocation>>([row]);
        }

        if (LinkedDefinition(path, request.Position) is { } linked)
        {
            return Task.FromResult<IEnumerable<LspLocation>>([linked]);
        }

        IReadOnlyList<SymbolSite> sites = LanguageHost.SitesAt(_workspace, path, request.Position);
        return Task.FromResult(sites.Select(site => new LspLocation
        {
            Uri = DocumentUri.FromFileSystemPath(site.Path),
            Range = new LspRange(site.Line, site.Column, site.Line, site.Column + (site.SourceLength ?? site.Name.Length))
        }));
    }

    // The documented definition a comment's link names, which its module and scope tell from others of the same name.
    private LspLocation? LinkedDefinition(string path, Position position)
    {
        string[] lines = _workspace.LinesOf(path);
        if (position.Line >= lines.Length || _workspace.AnalysisOf(path) is not { } analysis) { return null; }
        int comment = SourceText.CommentStart(lines[position.Line]);
        if (comment < 0 || position.Character < comment) { return null; }
        var link = HoverHandler.LinkTarget(_workspace, analysis, lines, path, position.Line, position.Character, comment);
        if (link?.Target.Topic is not { } topic) { return null; }

        string[] target = _workspace.LinesOf(topic.Path);
        string name = topic.Name[(topic.Name.LastIndexOf(':') + 1)..];
        int column = topic.Line < target.Length ? Math.Max(0, target[topic.Line].IndexOf(name, StringComparison.Ordinal)) : 0;
        return new()
        {
            Uri = DocumentUri.FromFileSystemPath(topic.Path),
            Range = new LspRange(topic.Line, column, topic.Line, column + name.Length)
        };
    }
}
