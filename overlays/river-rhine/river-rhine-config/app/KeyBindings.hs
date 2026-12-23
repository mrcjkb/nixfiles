module KeyBindings (table) where

import River.Rhine.Config (Config)
import River.Rhine.Config qualified as Config
import River.Rhine.Keybinding ((-->), (<+>))
import River.Rhine.Keybinding qualified as Keybinding
import River.Rhine.Keybinding.Binding (Binding, withDescription)
import River.Rhine.Keybinding.Modifier (Modifier (..))
import River.Rhine.Policy.Command qualified as Policy
import River.Rhine.Wm.Command qualified as Wm (Command (..))
import Prelude

table :: Config -> [Binding]
table config = Config.defaultBindings config <> custom
  where
    custom =
      [ withDescription "Launch a program" $
          Super <+> Keybinding.kO --> [Wm.Spawn "regisseur --mode drun"]
      , withDescription "Reload the outputs and the bar" $
          Super <+> Keybinding.kQ --> [Wm.Spawn reloadOutputs, Wm.Spawn "river-rhine-reload --bar"]
      , withDescription "Hot-swap the window manager and bar" $
          Super <+> Control <+> Keybinding.kQ --> [Wm.Spawn "river-rhine-reload"]
      , withDescription "Run a command" $
          Super <+> Shift <+> Keybinding.kO --> [Wm.Spawn "regisseur --mode run"]
      , withDescription "Power menu" $
          Super <+> Shift <+> Keybinding.kQ --> [Wm.Spawn "regisseur --mode power"]
      , withDescription "Clipboard history" $
          Super <+> Keybinding.kC --> [Wm.Spawn "cliphist list | regisseur --mode stdin | cliphist decode | wl-copy"]
      , withDescription "Paste the primary selection" $
          Super <+> Keybinding.kV --> [Wm.Spawn pasteSelection]
      , withDescription "Screenshot a region" $
          Keybinding.printScreen --> [Wm.Spawn screenshotSelection]
      , withDescription "Screenshot the screen" $
          Super <+> Keybinding.printScreen --> [Wm.Spawn screenshotScreen]
      , withDescription "Search Hoogle (ners)" $
          Super <+> Alt <+> Keybinding.kH --> [Wm.Spawn "regisseur --mode search --engine hoogle.ners"]
      , withDescription "Search Hoogle (IDA)" $
          Super <+> Alt <+> Keybinding.kI --> [Wm.Spawn "regisseur --mode search --engine hoogle.ida"]
      , withDescription "Toggle the notification center" $
          Super <+> Alt <+> Keybinding.kN --> [Wm.Spawn "crieur toggle"]
      , withDescription "Toggle fullscreen" $
          Super <+> Keybinding.kF --> [Wm.Apply Policy.ToggleFullscreen]
      , withDescription "Sink the window" $
          Super <+> Keybinding.kT --> [Wm.Apply Policy.Sink]
      , withDescription "Play or pause" $
          Keybinding.audioPlay --> [Wm.Spawn "playerctl play-pause"]
      , withDescription "Previous track" $
          Keybinding.audioPrevious --> [Wm.Spawn "playerctl previous"]
      , withDescription "Next track" $
          Keybinding.audioNext --> [Wm.Spawn "playerctl next"]
      , withDescription "Raise the volume" $
          Keybinding.audioRaiseVolume --> [Wm.Spawn volumeUp]
      , withDescription "Lower the volume" $
          Keybinding.audioLowerVolume --> [Wm.Spawn volumeDown]
      , withDescription "Mute the volume" $
          Keybinding.audioMute --> [Wm.Spawn "pactl set-sink-mute @DEFAULT_SINK@ toggle"]
      , withDescription "Raise the brightness" $
          Keybinding.brightnessUp --> [Wm.Spawn "brightnessctl set +10%"]
      , withDescription "Lower the brightness" $
          Keybinding.brightnessDown --> [Wm.Spawn "brightnessctl set 10%-"]
      , withDescription "Terminal with tmux" $
          Super <+> Shift <+> Keybinding.kA --> [Wm.Spawn "ghostty -e tmux"]
      , withDescription "File manager" $
          Super <+> Shift <+> Keybinding.kN --> [Wm.Spawn "ghostty -e yazi"]
      , withDescription "Browser" $
          Super <+> Shift <+> Keybinding.kB --> [Wm.Spawn "zen"]
      , withDescription "Keyboard layout card" $
          Super <+> Alt <+> Keybinding.kK --> [Wm.Spawn layoutCard]
      , withDescription "Warpd normal mode" $
          Super <+> Keybinding.kM --> [Wm.Spawn "warpd --normal"]
      , withDescription "Warpd hint mode" $
          Super <+> Shift <+> Keybinding.kM --> [Wm.Spawn "warpd --hint2"]
      , withDescription "Bluetooth manager" $
          Super <+> Alt <+> Keybinding.kB --> [Wm.Spawn "blueman-manager"]
      , withDescription "Volume control" $
          Super <+> Alt <+> Keybinding.kV --> [Wm.Spawn "pavucontrol"]
      , withDescription "Inkscape" $
          Super <+> Shift <+> Keybinding.kI --> [Wm.Spawn "inkscape"]
      , withDescription "Yubico Authenticator" $
          Super <+> Shift <+> Keybinding.kY --> [Wm.Spawn "yubioath-flutter"]
      , withDescription "Lock the session" $
          Super <+> Shift <+> Keybinding.kL --> [Wm.Spawn "systemctl start concierge-$(id -un).service"]
      ]

    reloadOutputs :: String
    reloadOutputs = "kanshictl reload >/tmp/kanshictl.log 2>&1"

    pasteSelection :: String
    pasteSelection =
      "wl-paste --primary | wl-copy && wtype -M shift -k Insert -m shift"

    screenshotSelection :: String
    screenshotSelection =
      "grim -g \"$(slurp)\" - | satty -f - -o \"/tmp/screenshot-$(date +%s).png\""
        <> " --copy-command wl-copy --actions-on-enter save-to-clipboard --save-after-copy"

    screenshotScreen :: String
    screenshotScreen =
      "grim - | satty -f - -o \"/tmp/screenshot-$(date +%s).png\""
        <> " --copy-command wl-copy --actions-on-enter save-to-clipboard --save-after-copy"

    layoutCard :: String
    layoutCard =
      "inkview $HOME/git/github/mrcjkb/keyboardio-atreus-firmware/"
        <> "atreus-layout-card.svg"

    volumeUp :: String
    volumeUp = "pactl set-sink-volume @DEFAULT_SINK@ +5%"

    volumeDown :: String
    volumeDown = "pactl set-sink-volume @DEFAULT_SINK@ -5%"
