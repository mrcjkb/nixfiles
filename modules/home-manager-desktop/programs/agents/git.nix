{pkgs, ...}: {
  programs.git.package = pkgs.callPackage ./git-gud {};
}
