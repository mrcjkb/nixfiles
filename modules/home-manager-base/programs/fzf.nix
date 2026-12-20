{...}: {
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    enableBashIntegration = true;
    enableNushellIntegration = false;
    tmux.enableShellIntegration = true;
    historyWidget.command = "";
  };
}
