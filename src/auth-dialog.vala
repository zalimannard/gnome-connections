/* auth-widget.vala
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

    [GtkTemplate (ui = "/org/gnome/Connections/ui/auth-dialog.ui")]
    private class AuthDialog : Adw.MessageDialog {

        [GtkChild]
        public unowned Adw.EntryRow username;

        [GtkChild]
        public unowned Adw.PasswordEntryRow password;

        [GtkCallback]
        private void on_username_entry_activated () {
            username.grab_focus ();
        }

        [GtkCallback]
        private void on_password_entry_activated () {
            this.activate_action ("default.activate", null);
        }

        public AuthDialog (Window parent) {
            Object (transient_for: parent);
        }

    }
}
