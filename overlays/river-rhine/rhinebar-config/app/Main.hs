module Main (main) where

import Data.Colour qualified as Colour
import Data.Colour.SRGB (sRGB24)
import Data.Default (def)
import Effectful (IOE, (:>))
import Graphics.Rendering.Pango qualified as Pango
import Rhinebar qualified
import Rhinebar.Clock qualified as Clock
import Rhinebar.Config (Config (..), Screen (..))
import Rhinebar.Config.Bar (Bar (..))
import Rhinebar.Heading (Heading (..))
import Rhinebar.Segment (Role (..))
import Rhinebar.Source (Source)
import Rhinebar.Theme (Theme (..))
import Rhinebar.Weather (Wttr (..))
import Prelude

main :: IO ()
main = Rhinebar.main config

config :: Config '[Source, IOE]
config =
  Config
    { screen = MainBarScreen mainBar
    , statusPath = Nothing
    , theme = barTheme
    }

mainBar :: (Source :> es, IOE :> es) => Bar es
mainBar =
  Bar
    { leading =
        [ Rhinebar.segment "\62227" Info
        , Rhinebar.segment "\59255" Accent
        ]
    , separator = " \57533 "
    , tabSeparator = " \57533 "
    , tabLayouts = ["Full", "Scroll"]
    , tabMinWidth = Nothing
    , title = TitleAndTabs
    , indicators =
        [ Clock.battery
        , Clock.date
        , Clock.volume
        , Clock.memory
        , Clock.network
        , Clock.weather $ Wttr "zurich"
        ]
    }

barTheme :: Theme
barTheme =
  def
    { font = Just "JetBrains Mono Nerd Font Mono"
    , fontWeight = Pango.WeightBold
    , info = Colour.opaque $ sRGB24 0x89 0xb4 0xfa
    }
