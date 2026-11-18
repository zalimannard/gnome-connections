/* rdp-preferences-window.vala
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
    [GtkTemplate (ui = "/org/gnome/Connections/ui/rdp-preferences.ui")]
    private class RdpPreferencesWindow : Adw.PreferencesWindow {
        [GtkChild]
        private unowned Gtk.Entry connection_name_entry;
        [GtkChild]
        private unowned Gtk.Label host_address_label;
        [GtkChild]
        private unowned Adw.ComboRow display_mode;

        private const string[] MODES = {
            RdpConnection.RESIZE_DESKTOP,
            RdpConnection.FIT_WINDOW,
            RdpConnection.ORIGINAL_SIZE,
        };

        public RdpPreferencesWindow (RdpConnection connection) {
            set_transient_for (Application.application.main_window);

            connection.bind_property ("display_name",
                                      connection_name_entry, "text",
                                      BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
            connection.bind_property ("uri",
                                      host_address_label, "label",
                                      BindingFlags.SYNC_CREATE);
            connection.bind_property ("scale-mode", display_mode, "selected",
                                      BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE,
                                      (binding, from, ref to) => {
                                          var mode = from.get_string ();
                                          for (uint i = 0; i < MODES.length; i++) {
                                              if (MODES[i] == mode) {
                                                  to.set_uint (i);
                                                  return true;
                                              }
                                          }

                                          return false;
                                      },
                                      (binding, from, ref to) => {
                                          var index = from.get_uint ();
                                          if (index >= MODES.length)
                                              return false;

                                          to.set_string (MODES[index]);
                                          return true;
                                      });
        }
    }
}
