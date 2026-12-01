# Connections

A remote desktop client for the GNOME desktop environment.

![A dark GNOME Connections window with the keyboard shortcut menu open during a local RDP session.](docs/screenshots/overview.png)

## Goals

Connections aims at replacing Vinagre as the remote desktop client for GNOME.

## Reporting Bugs

If you want to report bugs, please check if there isn't already one on:

 [Connections Issues](https://gitlab.gnome.org/GNOME/gnome-connections/issues)

If one does not exist already, please file a new one.

Please provide as much useful information as you can and have. This can
include

* steps to reproduce your problem
* the error message, if there is one (in the UI and on the console)
* a backtrace if the program crashes
* debug messages if it makes sense
* a fix if you have one (This greatly increases the chances of this issue
  getting fixed soon. See HACKING, section 2 for how to provide a good patch.

The determination of what is useful is your task. If you forget about
something important, someone will probably ask.

## GTK 4 RDP build

This branch combines Connections 51 with [Philipp Unger's GTK 4 port](https://gitlab.gnome.org/GNOME/gnome-connections/-/merge_requests/175) and the [gtk4-frdp widget maintained by mFat](https://github.com/mfat/gtk4-frdp). It currently supports RDP.

For a local build on Linux, install Meson, Ninja, Vala, GTK 4.14 or later, libadwaita 1.5 or later, FreeRDP 3.11 or later, and the development files for GLib, libxml2 and libsecret. Then run:

```sh
meson setup _build --prefix="$PWD/_build/install" -Dprofile=development -Dhelp=false
meson test -C _build
meson install -C _build
prefix="$PWD/_build/install"
GSETTINGS_SCHEMA_DIR="$prefix/share/glib-2.0/schemas" \
  XDG_DATA_DIRS="$prefix/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
  "$prefix/bin/gnome-connections"
```

The development profile uses its own application ID, settings and connection database. Meson fetches the pinned gtk4-frdp revision on the first build.
