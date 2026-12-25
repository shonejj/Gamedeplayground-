# What the engine inside the browser version can do. Everything the game does not use stays out, which
# makes it load faster and use far less memory. Read by scons, see build_web_engine.sh.
# Something new does not work in the browser only? Then its part is probably missing here.
platform = "web"
production = "yes"
threads = "no"
deprecated = "no"

# Left out: physics, ways for enemies to walk, headsets, 2D nodes (menus still work), complex menus.
disable_physics_2d = "yes"
disable_physics_3d = "yes"
disable_navigation_2d = "yes"
disable_navigation_3d = "yes"
disable_xr = "yes"
disable_2d = "yes"
disable_advanced_gui = "yes"
brotli = "no"
minizip = "no"
accesskit = "no"

# Of the extra modules, only these.
modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"
module_basis_universal_enabled = "yes"  # surfaces
module_webp_enabled = "yes"  # small pictures
module_freetype_enabled = "yes"  # letters
module_text_server_fb_enabled = "yes"
module_ogg_enabled = "yes"  # sounds
module_vorbis_enabled = "yes"
module_noise_enabled = "yes"  # mentioned by weather.gd, used by the desktop version

# The game needs about this much at once. Growing in small steps would copy everything each time, and
# iPhones refuse a page that asks for the right to use 2 GB.
initial_memory = "96"
linkflags = "-sMAXIMUM_MEMORY=512MB"
