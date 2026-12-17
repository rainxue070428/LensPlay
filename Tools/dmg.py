"""Settings loaded by dmgbuild. All input paths come from package.sh."""
import os

app = defines["app"]
format = "UDZO"
filesystem = "HFS+"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents", "Resources", "LensPlay.icns")
background = defines["background"]
window_rect = ((160, 160), (600, 360))
default_view = "icon-view"
icon_locations = {"LensPlay.app": (145, 170), "Applications": (455, 170)}
icon_size = 112
text_size = 14
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
