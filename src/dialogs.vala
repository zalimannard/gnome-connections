/* dialogs.vala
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
 * Author: Marek Kasik <mkasik@redhat.com>
 *
 */

namespace Connections {
    private class ConnectionDialogs : Object {
        private weak Window window;
        private weak Adw.AlertDialog? current_dialog;

        public ConnectionDialogs (Window window) {
            this.window = window;
        }

        public delegate void CertificateResponse (bool accepted);
        public delegate void AuthenticationResponse (string? username, string? password, string? domain,
                                                      bool remember);

        public void dismiss () {
            current_dialog?.force_close ();
            current_dialog = null;
        }

        public void verify_certificate (string name, string? fingerprint, string? previous_fingerprint,
                                        bool changed, owned CertificateResponse complete) {
            string heading = changed ? _("Server Certificate Changed") : _("Verify Server Certificate");
            string body = changed
                ? _("The certificate for “%s” has changed. Check the new fingerprint with the server administrator before connecting.").printf (name)
                : _("Check the certificate fingerprint for “%s” before trusting this server.").printf (name);
            var dialog = new Adw.AlertDialog (heading, body);
            var fingerprints = new Gtk.Box (Gtk.Orientation.VERTICAL, 8);
            if (previous_fingerprint != null)
                append_fingerprint (fingerprints, _("Previous fingerprint"), previous_fingerprint);
            if (fingerprint != null)
                append_fingerprint (fingerprints, _("Server fingerprint"), fingerprint);

            dialog.extra_child = fingerprints;
            dialog.add_response ("cancel", _("Cancel"));
            dialog.add_response ("trust", _("Trust and Connect"));
            dialog.set_response_enabled ("trust", fingerprint != null && fingerprint != "");
            dialog.set_response_appearance ("trust", changed ? Adw.ResponseAppearance.DESTRUCTIVE
                                                            : Adw.ResponseAppearance.SUGGESTED);
            dialog.response.connect ((response) => {
                current_dialog = null;
                complete (response == "trust");
            });
            current_dialog = dialog;
            dialog.present (window);
        }

        private void append_fingerprint (Gtk.Box box, string title, string fingerprint) {
            var label = new Gtk.Label (title);
            label.xalign = 0;
            label.add_css_class ("heading");
            box.append (label);

            var bytes = fingerprint.up ().split (":");
            var lines = new StringBuilder ();
            for (int i = 0; i < bytes.length; i++) {
                if (i != 0)
                    lines.append (i % 8 == 0 ? ":\n" : ":");
                lines.append (bytes[i]);
            }

            var value = new Gtk.Label (lines.str);
            value.xalign = 0;
            value.wrap = true;
            value.wrap_mode = Pango.WrapMode.CHAR;
            value.max_width_chars = 48;
            value.selectable = true;
            value.add_css_class ("monospace");
            box.append (value);
        }

        public void authenticate (string name, owned AuthenticationResponse complete) {
            var dialog = new Adw.AlertDialog (_("Sign In"), _("Enter your credentials for “%s”.").printf (name));
            var entries = new Adw.PreferencesGroup ();
            var username = new Adw.EntryRow () { title = _("Username"), activates_default = true };
            var password = new Adw.PasswordEntryRow () { title = _("Password"), activates_default = true };
            var domain = new Adw.EntryRow () { title = _("Domain (optional)"), activates_default = true };
            var remember = new Adw.SwitchRow () { title = _("Remember password") };
            entries.add (username);
            entries.add (password);
            entries.add (domain);
            entries.add (remember);

            dialog.extra_child = entries;
            dialog.add_response ("cancel", _("Cancel"));
            dialog.add_response ("connect", _("Connect"));
            dialog.set_response_appearance ("connect", Adw.ResponseAppearance.SUGGESTED);
            dialog.set_response_enabled ("connect", false);
            dialog.default_response = "connect";
            username.changed.connect (() => {
                dialog.set_response_enabled ("connect", username.text.strip () != "");
            });
            dialog.response.connect ((response) => {
                current_dialog = null;
                if (response == "connect")
                    complete (username.text, password.text, domain.text, remember.active);
                else
                    complete (null, null, null, false);
            });
            current_dialog = dialog;
            dialog.present (window);
            username.grab_focus_without_selecting ();
        }
    }
}
