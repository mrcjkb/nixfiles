{
  pkgs,
  lib,
}: let
  inherit (lib) concatStringsSep;

  mrcjk-dev = pkgs.fetchFromGitHub {
    owner = "mrcjkb";
    repo = "mrcjkb.github.io";
    hash = "sha256-u8oSYcB5n3d1umnpfpKEB+tBomlgK4Wf76ChjT+/qBg=";
    rev = "ad5ca6dcb63a2ebd11f3a99d5ff917ac4e49f5fc";
  };
  qualified-import-post = "${mrcjk-dev}/posts/2026-10-06-design-for-qualified-import.markdown";

  parse-dont-validate-post = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/lexi-lambda/lexi-lambda.github.io/source/blog/posts/2019-11-05-parse-don-t-validate.md";
    hash = "sha256-iIEgfkVpet6lhVnLN81uej1BBpjYPqtnXieksc/DbP4=";
  };

  agent-skills = pkgs.fetchFromGitHub {
    owner = "joshuadavidthomas";
    repo = "agent-skills";
    hash = "sha256-SbkWvA6UXH9QyJdqKtYl6PG9CPCuW+6nBVK+SvR0CKI=";
    rev = "d5d37601adb0b23bf49167d292a74ddf8d4a2575";
  };

  common = concatStringsSep "\n\n" [
    ''
      RULE: NEVER write code comments.
      Code should be self-explanatory, but not overly verbose.
      Doc comments (e.g. haddock, rustdoc) are okay for public API, but should be kept concise, using the [diataxis REFERENCE format](https://diataxis.fr/reference/).
    ''
    "RULE: NEVER push to a remote repository on my behalf."
    "RULE: NEVER `git commit` or `jj describe` without me asking you."
    "RULE: Search for dependencies ONLY in the nix store if the project is built with nix."
    ''
      RULE: Prefer pure tests over effectful/IO tests.
      Prefer property tests over unit tests or example tests.
      Tests should validate behaviour & properties, not specification.
      A test that reimplements business logic is BAD.
      A test that only validates specification is USELESS.
      If you do need to test in IO, check if a lockstep test (e.g. using quickcheck-lockstep) is suitable.
    ''
    ''RULE: When designing types, apply the "Parse, don't validate" principle: ${parse-dont-validate-post}''
    "RULE: Apply the Single Responsibility Principle:
      A function should do one thing, and a unit (function, class, module) should
      have exactly one reason to change. Two or more concerns in one unit is a
      violation.
    "
    "RULE: Avoid function names with suffixes like *Of, *At, ..."
    "RULE: Before designing or writing any Haskell module, READ ${qualified-import-post} and apply its pattern."
    "RULE: /tmp is tmpfs. Avoid deleting files and directories in /tmp with `rm`."
    ''
      RULE: After review findings arrive, do NOT implement changes.
      Present the planned change and ask the user for confirmation.
      Wait for the answer before editing.

      RULE: A review finding is actionable only if it points at current code and names
      a failing behaviour, a concrete deletion with a named replacement, or an explicit
      rule violation.
      If it is stale or wrong, say so and do not edit.
      At most two review rounds per change set unless a test is red.
      Known debt goes in the reply, not into another round.
    ''
    (builtins.readFile ./HASKELL_RULES.md)
  ];
in {
  opencode = concatStringsSep "\n\n" [
    common
    "RULE: Before writing ANY code, ALWAYS activate the `ponytail` skill."
    ''
      RULE: You must NEVER use the 'edit' or 'write' tools to modify code.
      These tools are permanently denied.
      All code modifications MUST go through the Serena MCP tools (serena_replace_symbol_body, serena_insert_after_symbol, serena_insert_before_symbol, serena_replace_content, serena_rename_symbol, serena_safe_delete_symbol).
      When you need to modify code:
      1. First read and understand the code semantically using serena_get_symbols_overview, serena_find_symbol, serena_read_memory.
      2. Then apply changes using the appropriate Serena symbol-level tool (replace_symbol_body, insert_after_symbol, etc.).
      3. For bulk or regex-based replacements across a file, use serena_replace_content.
      4. Never fall back to raw text editing. If a Serena tool cannot express the change cleanly, make a suggestion, but do not edit.
    ''
  ];
  omp = common;

  bashAsk = [
    "nix run *"
    "nix store *"
  ];

  bashAllow = [
    "awk *"
    "basename *"
    "bat *"
    "cabal *"
    "cargo *"
    "cat *"
    "comm *"
    "df *"
    "diff *"
    "dirname *"
    "du *"
    "echo *"
    "eza *"
    "fd *"
    "file *"
    "find *"
    "ghc --version *"
    "ghc-pkg describe *"
    "ghc-pkg list *"
    "ghci --version *"
    "git diff *"
    "git log *"
    "git show *"
    "git status *"
    "grep *"
    "head *"
    "jj diff *"
    "jj log *"
    "jj show *"
    "jq *"
    "ls *"
    "nix *"
    "nproc"
    "pre-commit run *"
    "pwd"
    "realpath *"
    "rg *"
    "runghc --version *"
    "sed *"
    "sort *"
    "stat *"
    "tail *"
    "timeout *"
    "treefmt *"
    "uname *"
    "uniq *"
    "wc *"
    "whereis *"
    "which *"
    "whoami"
  ];

  skills = {
    diataxis = "${agent-skills}/diataxis/SKILL.md";
    haskell-design = ''
      ---
      name: haskell-design
      description: Design Haskell modules and libraries for qualified import. Use when designing, adding, or refactoring Haskell code.
      ---

      # Designing Haskell for qualified import

      - Define a type in a module whose final component equals the type name (e.g. `Flags` in `...Trace.Flags`).
      - The components immediately before the final one form the namespace.
      - Put smart constructors, functions on the type, and related definitions in that module; export concise, unprefixed identifiers.
      - Dependents import twice, qualified: one exposing only the type (namespaced up to the penultimate component), one for the definitions (including the last component).
      - Exception: import infix operators unqualified.
      - Use `NoImplicitPrelude`.

      Full rationale: ${qualified-import-post}.
    '';
  };

  agents = {};
}
