{
  pkgs,
  palette,
}:
(pkgs.formats.json {}).generate "omp-stylix-theme.json" {
  name = "stylix";
  colors = {
    accent = palette.base0D;
    border = palette.base03;
    borderAccent = palette.base0D;
    borderMuted = palette.base04;
    success = palette.base0B;
    error = palette.base08;
    warning = palette.base0A;
    muted = palette.base04;
    dim = palette.base03;
    text = palette.base05;
    thinkingText = palette.base04;

    selectedBg = palette.base02;
    userMessageBg = palette.base01;
    userMessageText = palette.base05;
    customMessageBg = palette.base01;
    customMessageText = palette.base05;
    customMessageLabel = palette.base0D;
    toolPendingBg = palette.base01;
    toolSuccessBg = palette.base01;
    toolErrorBg = palette.base01;
    toolTitle = palette.base05;
    toolOutput = palette.base04;

    mdHeading = palette.base0D;
    mdLink = palette.base0D;
    mdLinkUrl = palette.base04;
    mdCode = palette.base0C;
    mdCodeBlock = palette.base05;
    mdCodeBlockBorder = palette.base03;
    mdQuote = palette.base04;
    mdQuoteBorder = palette.base03;
    mdHr = palette.base03;
    mdListBullet = palette.base0D;

    toolDiffAdded = palette.base0B;
    toolDiffRemoved = palette.base08;
    toolDiffContext = palette.base04;
    syntaxComment = palette.base03;
    syntaxKeyword = palette.base0E;
    syntaxFunction = palette.base0D;
    syntaxVariable = palette.base05;
    syntaxString = palette.base0B;
    syntaxNumber = palette.base09;
    syntaxType = palette.base0A;
    syntaxOperator = palette.base0C;
    syntaxPunctuation = palette.base05;

    thinkingOff = palette.base03;
    thinkingMinimal = palette.base0C;
    thinkingLow = palette.base0D;
    thinkingMedium = palette.base0E;
    thinkingHigh = palette.base09;
    thinkingXhigh = palette.base08;

    bashMode = palette.base0B;
    pythonMode = palette.base0A;
    btwMode = palette.base0E;

    statusLineBg = palette.base01;
    statusLineSep = palette.base03;
    statusLineModel = palette.base0D;
    statusLinePath = palette.base05;
    statusLineGitClean = palette.base0B;
    statusLineGitDirty = palette.base09;
    statusLineContext = palette.base04;
    statusLineSpend = palette.base0A;
    statusLineStaged = palette.base0C;
    statusLineDirty = palette.base09;
    statusLineUntracked = palette.base0E;
    statusLineOutput = palette.base05;
    statusLineCost = palette.base0A;
    statusLineSubagents = palette.base0D;
  };
}
