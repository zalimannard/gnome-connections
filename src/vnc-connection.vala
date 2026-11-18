/* vnc-connection.vala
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

using Vnc;

namespace Connections {
    private class VncConnection : Connection {
        private VncDisplay display;

        public override Gtk.Widget widget {
            get {
                return display as Gtk.Widget;
            }
        }

        protected override Gdk.Pixbuf? thumbnail {
            owned get {
                return Rdw.shot_widget (display);
            }
        }

        public override bool scaling {
            set {
                display.scaling = value;
            }

            get {
                return display.scaling;
            }
        }

        public bool view_only {
            set {
                display.read_only = value;
            }

            get {
                return display.read_only;
            }
        }

        public bool show_local_pointer {
            set {
                display.show_local_cursor = value;
            }

            get {
                return display.show_local_cursor;
            }
        }

        private bool _enable_audio = true;
        public bool enable_audio {
            set {
                _enable_audio = value;

                if (_enable_audio)
                    display.connection.audio_enable ();
                else
                    display.connection.audio_disable ();
            }

            get {
                return _enable_audio;
            }
        }

        public override int port { get; protected set; default = 5900; }

        construct {
            display = new VncDisplay ();

            display.connection.vnc_error.connect (on_connection_error_cb);
            display.connection.vnc_initialized.connect (() => { show (); });
            display.connection.vnc_auth_credential.connect (on_vnc_auth_credential_cb);
            display.connection.vnc_auth_failure.connect (on_vnc_auth_failure_cb);

            display.connection.set_audio_format (new Vnc.AudioFormat () {
                frequency = 44100,
                nchannels = 2
            });
            connection.set_audio (new Vnc.AudioPulse ());
            connection.audio_enable ();
            authentication_complete.connect (update_display_authenticated);
        }

        public VncConnection (string uuid) {
            this.uuid = uuid;
        }

        public VncConnection.from_uri (string uri) {
            this.uuid = Uuid.string_random ();
            this.uri = uri;
        }

        public VncConnection.from_vnc_file(string file_path) {
            var key_file = new KeyFile();

            try {
                key_file.load_from_file (file_path, GLib.KeyFileFlags.NONE);
            } catch (GLib.Error e) {
                warning (_ ("Couldn’t parse the file"));
                return;
            }

            try {
                this.host = key_file.get_string ("Connection", "Host");
            } catch (GLib.Error e) {
                // Translators: %s is a VNC file key
                info  ( _("VNC File is missing key “%s”".printf ("Host")));
            }
            try {
                this.port = key_file.get_integer ("Connection", "Port");
            } catch (GLib.Error e) {
                info  ( _ ("VNC File is missing key “%s”".printf ("Port")));
            }
            try {
                this.username = key_file.get_string ("Connection", "Username");
            } catch (GLib.Error e) {
                info  ( _ ("VNC File is missing key “%s”".printf ("Username")));
            }
            try {
                this.password = key_file.get_string ("Connection", "Password ");
            } catch (GLib.Error e) {
                info  ( _ ("VNC File is missing key “%s”".printf ("Password")));
            }

            this.uuid = Uuid.string_random ();
        }

        ~VncConnection () {
            debug ("Closing connection with %s", widget.name);

            disconnect_it ();
        }

        private void update_display_authenticated () {
            connect_it ();
        }

        public override void connect_it () {
            if (connected) {
                show ();

                return;
            }
            connected = true;

            display.connection.set_credential (ConnectionCredential.USERNAME, username);
            display.connection.set_credential (ConnectionCredential.PASSWORD, password);
            display.connection.set_credential (ConnectionCredential.CLIENTNAME, "connections");

            display.open_host (host, port);
        }

        public override void disconnect_it () {
            if (display.connection.is_open ())
                display.connection.shutdown ();
            connected = false;
        }

        public override void send_keys (uint[] keyvals) {
            display.send_keys (keyvals);
        }

        private void on_vnc_auth_credential_cb (ValueArray creds) {
            foreach (var cred in creds) {
                var credential = (ConnectionCredential) cred;

                switch (credential) {
                case ConnectionCredential.USERNAME:
                    need_username = true;
                    handle_auth ();
                    break;

                case ConnectionCredential.PASSWORD:
                    need_password = true;
                    handle_auth ();
                    break;

                case ConnectionCredential.CLIENTNAME:
                    break;

                default:
                    debug ("Unsupported credential: %s".printf (credential.to_string ()));
                    break;
                }
            }

            disconnect_it ();
        }

        private void on_vnc_auth_failure_cb (string reason) {
            debug ("Failed to authenticate %s", reason);

            auth_failed (reason);
        }
    }

     private class VncDisplay : RdwVnc.Display {
         public void open_host (string host, int port) {
             connection.open_host (host, port.to_string ());
         }
     }
}
