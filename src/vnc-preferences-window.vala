/* vnc-preferences-window.vala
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
    [GtkTemplate (ui = "/org/gnome/Connections/ui/vnc-preferences.ui")]
    private class VncPreferencesWindow : Adw.PreferencesWindow {
        [GtkChild]
        private unowned Gtk.Entry connection_name_entry;
        [GtkChild]
        private unowned Gtk.Label host_address_label;
        [GtkChild]
        private unowned Adw.SwitchRow scaling;
        [GtkChild]
        private unowned Adw.SwitchRow view_only;
        [GtkChild]
        private unowned Adw.SwitchRow show_local_pointer;
        [GtkChild]
        private unowned Adw.SwitchRow enable_audio;

        public VncPreferencesWindow (Connection connection) {
            set_transient_for (Application.application.main_window);

            connection.bind_property ("display_name",
                                      connection_name_entry, "text",
                                      BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
            connection.bind_property ("uri",
                                      host_address_label, "label",
                                      BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
            connection.bind_property ("scaling",
                                      scaling, "active",
                                      BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
            connection.bind_property ("view-only",
                                      view_only, "active",
                                      BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
            connection.bind_property ("enable_audio",
                                      enable_audio, "active",
                                      BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
            connection.bind_property ("show-local-pointer",
                                      show_local_pointer, "active",
                                      BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
        }
    }
}
