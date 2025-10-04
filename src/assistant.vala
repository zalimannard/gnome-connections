/* assistant.vala
 *
 * Copyright (C) Red Hat, Inc
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 * Author: Felipe Borges <felipeborges@gnome.org>
 *
 */

namespace Connections {
    [GtkTemplate (ui = "/org/gnome/Connections/ui/assistant.ui")]
    private class Assistant : Gtk.Popover {
        [GtkChild]
        private unowned Gtk.Entry url_entry;
        [GtkChild]
        private unowned Gtk.Button create_button; 
        [GtkChild]
        private unowned Gtk.ToggleButton rdp_radio_button;
        [GtkChild]
        private unowned Gtk.ToggleButton vnc_radio_button;
        [GtkChild]
        private unowned Gtk.ToggleButton spice_radio_button;

        construct {
            spice_radio_button.visible = Config.HAS_SPICE;
        }

        private bool uri_has_supported_scheme (string uri) {
            return uri.has_prefix ("rdp://") || uri.has_prefix ("vnc://") || uri.has_prefix ("spice://");
        }

        [GtkCallback]
        private void on_url_entry_changed () {
            if (url_entry.text == "") {
                create_button.sensitive = false;

                return;
            }

            var address = url_entry.text;
            if (!uri_has_supported_scheme (address)) {
                if (rdp_radio_button.get_active ())
                    address = "rdp://" + address;
                else if (spice_radio_button.get_active ())
                    address = "spice://" + address;
                else
                    address = "vnc://" + address;
            }

            debug ("Attempting to add \"%s\"", address);
            try {
                var uri = Uri.parse (address, UriFlags.NONE);
                rdp_radio_button.set_active (uri.get_scheme () == "rdp");
                vnc_radio_button.set_active (uri.get_scheme () == "vnc");
                create_button.sensitive = uri.get_host () != null;
            } catch (GLib.Error e) {
                create_button.sensitive = false;
                debug ("Address \"%s\" is invalid", address);
                return;
            }

            rdp_radio_button.set_active (uri.scheme == "rdp");
            vnc_radio_button.set_active (uri.scheme == "vnc");
            spice_radio_button.set_active (uri.scheme == "spice");

            create_button.sensitive = uri.server != null;
        }

        [GtkCallback]
        private void on_create_connection_button_clicked () {
            var uri = url_entry.get_text ();

            // Prefixes the uri string with the selected protocol (when protocol isn't explicit)
            if (!uri_has_supported_scheme (uri)) {
                var scheme = rdp_radio_button.get_active () ? "rdp://" : spice_radio_button.get_active () ? "spice://" : "vnc://";
                uri = scheme + uri;
            }

            Application.application.add_connection (uri);

            url_entry.set_text ("");
            popdown ();
        }

        [GtkCallback]
        private void on_url_entry_activated () {
            if (create_button.sensitive)
                create_button.clicked ();
        }

        [GtkCallback]
        private void on_help_button_clicked () {
            var launcher = new Gtk.UriLauncher("help:gnome-connections/connect");
            launcher.launch.begin (Application.application.main_window, null, (obj, res) => {
                try {
                    launcher.launch.end(res);
                } catch (GLib.Error error) {
                    warning ("Failed to display help: %s", error.message);
                }
            });
        }
    }
}
