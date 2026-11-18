/* rdp-connection.vala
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
    private class RdpConnection : Connection {
        private GtkFrdp.Display display;
        public override Gtk.Widget widget {
            set {
                display = value as GtkFrdp.Display;
            }

            get {
                return display as Gtk.Widget;
            }
        }

        protected override Gdk.Pixbuf? thumbnail {
            owned get {
                var renderer = display.get_native ()?.get_renderer ();
                if (!connected || !display.get_mapped () || renderer == null)
                    return null;

                var width = display.get_width ();
                var height = display.get_height ();
                if (width <= 0 || height <= 0)
                    return null;

                var paintable = new Gtk.WidgetPaintable (display);
                var snapshot = new Gtk.Snapshot ();
                paintable.snapshot (snapshot, width, height);
                var node = snapshot.free_to_node ();
                if (node == null)
                    return null;

                return Gdk.pixbuf_get_from_texture (renderer.render_texture (node, null));
            }
        }

        public const string FIT_WINDOW = "fit-window";
        public const string ORIGINAL_SIZE = "original";
        public const string RESIZE_DESKTOP = "resize-desktop";

        private string display_mode = FIT_WINDOW;
        public string scale_mode {
            get { return display_mode; }
            set {
                switch (value) {
                    case ORIGINAL_SIZE:
                    case RESIZE_DESKTOP:
                        display_mode = value;
                        break;
                    default:
                        display_mode = FIT_WINDOW;
                        break;
                }

                update_display_mode ();
            }
        }

        // Read legacy saved profiles that stored a scaling toggle.
        public override bool scaling {
            get { return scale_mode == FIT_WINDOW; }
            set { scale_mode = value ? FIT_WINDOW : ORIGINAL_SIZE; }
        }

        public override int port { get; protected set; default = 3389; }
        private bool connecting;
        private bool disconnecting;
        private Cancellable? credential_lookup;
        private bool remember_credentials;

        construct {
            display = new GtkFrdp.Display ();
            display.hexpand = display.vexpand = true;
            display.notify["resize-supported"].connect (update_display_mode);

            display.rdp_error.connect (on_rdp_connection_error_cb);
            display.rdp_connected.connect (on_rdp_connection_connected_cb);
            display.rdp_disconnected.connect (on_rdp_connection_disconnected_cb);
            display.rdp_needs_authentication.connect (on_rdp_auth_credential_cb);
            display.rdp_needs_certificate_verification.connect (on_rdp_certificate_verification_cb);
            display.rdp_needs_certificate_change_verification.connect (on_rdp_certificate_change_verification_cb);
            display.rdp_auth_failure.connect ((reason) => {
                if (!disconnecting)
                    auth_failed (reason);
            });
        }

        private void update_display_mode () {
            var resize_desktop = scale_mode == RESIZE_DESKTOP;
            display.allow_resize = resize_desktop;
            display.scaling = scale_mode == FIT_WINDOW || (resize_desktop && !display.resize_supported);
        }

        public static Uri? parse_address (string address) {
            var text = address.strip ();
            if (!text.contains ("://"))
                text = "rdp://" + text;

            try {
                var uri = Uri.parse (text, UriFlags.NONE);
                if (uri.get_scheme () == "rdp" && uri.get_host () != null && uri.get_host () != "" &&
                    uri.get_port () != 0 && uri.get_port () <= 65535 && uri.get_userinfo () == null &&
                    (uri.get_path () == "" || uri.get_path () == "/") &&
                    uri.get_query () == null && uri.get_fragment () == null)
                    return uri;
            } catch (UriError error) {
                debug ("Invalid RDP address: %s", error.message);
            }

            return null;
        }

        public RdpConnection (string uuid) {
            this.uuid = uuid;
        }

        public RdpConnection.from_uri (string uri) {
            this.uuid = Uuid.string_random ();
            this.uri = uri;
        }

        ~RdpConnection () {
            debug ("Closing connection with %s", widget.name);

            disconnect_it ();
        }

        public override void connect_it () {
            if (connecting) {
                return;
            }

            if (connected) {
                show ();

                return;
            }

            connecting = true;
            credential_lookup = new Cancellable ();
            open_display.begin (credential_lookup);
        }

        private async void open_display (Cancellable cancellable) {
            if (username == null)
                yield load_auth_credentials (cancellable);
            if (cancellable.is_cancelled ())
                return;

            credential_lookup = null;
            display.username = username;
            display.password = password;
            display.domain = domain;
            display.open_host (host, (uint) port);
        }

        public override void disconnect_it () {
            if (credential_lookup != null) {
                credential_lookup.cancel ();
                credential_lookup = null;
                connecting = false;
                return;
            }

            if ((connected || connecting) && !disconnecting) {
                disconnecting = true;
                display.close ();
            }
        }

        public bool send_ctrl_alt (uint keyval) {
            return display.send_ctrl_alt (keyval);
        }

        private void on_rdp_auth_credential_cb () {
            var window = Application.application.main_window;
            if (disconnecting || window == null) {
                display.authenticate_finish (null, null, null);
                return;
            }

            window.connection_dialogs.authenticate (get_visible_name (), (name, secret, realm, remember) => {
                if (name != null) {
                    username = name;
                    password = secret;
                    domain = realm == "" ? null : realm;
                    remember_credentials = remember;
                } else {
                    disconnecting = true;
                }

                display.authenticate_finish (name, secret, name != null ? domain : null);
            });
        }

        private void on_rdp_certificate_verification_cb (string  host,
                                                         uint    port,
                                                         string? common_name,
                                                         string? subject,
                                                         string? issuer,
                                                         string? fingerprint,
                                                         uint    flags) {
            var window = Application.application.main_window;
            if (disconnecting || window == null) {
                display.certificate_verify_ex_finish (0);
                return;
            }

            window.connection_dialogs.verify_certificate (get_visible_name (), fingerprint, null, false, (accepted) => {
                if (!accepted)
                    disconnecting = true;
                display.certificate_verify_ex_finish (accepted ? 1 : 0);
            });
        }

        private void on_rdp_certificate_change_verification_cb (string  host,
                                                                uint    port,
                                                                string? common_name,
                                                                string? new_subject,
                                                                string? new_issuer,
                                                                string? new_fingerprint,
                                                                string? old_subject,
                                                                string? old_issuer,
                                                                string? old_fingerprint,
                                                                uint    flags) {
            var window = Application.application.main_window;
            if (disconnecting || window == null) {
                display.certificate_change_verify_ex_finish (0);
                return;
            }

            window.connection_dialogs.verify_certificate (get_visible_name (), new_fingerprint, old_fingerprint, true, (accepted) => {
                if (!accepted)
                    disconnecting = true;
                display.certificate_change_verify_ex_finish (accepted ? 1 : 0);
            });
        }

        private void on_rdp_connection_error_cb (string reason) {
            if (!disconnecting)
                on_connection_error_cb (reason);
        }

        private void on_rdp_connection_connected_cb () {
            if (disconnecting)
                return;

            connecting = false;
            connected = true;
            update_display_mode ();
            if (remember_credentials) {
                store_auth_credentials ();
                remember_credentials = false;
            }

            show ();
            display.grab_focus ();
        }

        private void on_rdp_connection_disconnected_cb () {
            connecting = false;
            disconnecting = false;
            connected = false;
            Application.application.main_window?.show_collection_view (this);
        }
    }
}
