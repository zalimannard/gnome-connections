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
        [GtkCallback]
        private void on_url_entry_changed () {
            create_button.sensitive = RdpConnection.parse_address (url_entry.text) != null;
        }

        [GtkCallback]
        private void on_create_connection_button_clicked () {
            var address = url_entry.text;
            url_entry.text = "";
            popdown ();
            Application.application.add_connection (address);
        }

        [GtkCallback]
        private void on_url_entry_activated () {
            if (create_button.sensitive)
                on_create_connection_button_clicked ();
        }
    }
}
