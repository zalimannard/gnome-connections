/* connection.vala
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
    private abstract class Connection : GLib.Object {
        public string uuid;

        public signal void show ();

        public abstract Gtk.Widget widget { get; protected set; }
        public abstract bool scaling { get; set; }

        private Secret.Schema secret_auth_schema
                = new Secret.Schema (Config.APPLICATION_ID,
                                     Secret.SchemaFlags.NONE,
                                     "gnome-connections-connection-uuid", Secret.SchemaAttributeType.STRING);

        public bool connected;

        public string uri {
            owned get {
                return GLib.Uri.join (UriFlags.NONE, protocol, null, host, port, "", null, null);
            }

            set {
                try {
                    var address = GLib.Uri.parse (value, UriFlags.NONE);
                    protocol = address.get_scheme ();
                    host = address.get_host ();
                    port = (address.get_port () != -1) ? address.get_port () : port;
                } catch (UriError e) {
                    warning ("Failed to parse URI: %s (%s)", value, e.message);
                }
            }
        }

        public string host { get; protected set; }
        public abstract int port { get; protected set; }
        public string protocol { get; protected set; }
        public string display_name { get; set; default = ""; }

        public abstract Gdk.Pixbuf? thumbnail { owned get; }

        public async void take_screenshot () {
            var image = thumbnail;
            var pictures = Environment.get_user_special_dir (GLib.UserDirectory.PICTURES);
            if (image == null || pictures == null)
                return;

            try {
                var timestamp = new GLib.DateTime.now_local ().format ("%Y-%m-%d %H-%M-%S");

                // Translators: %s => the timestamp of when the screenshot was taken.
                var filename = _("Screenshot from %s").printf (timestamp);
                var path = Path.build_filename (pictures, filename);
                image.save (path + ".png", "png");
                Application.application.latest_screenshot = path;

                var message = _("Screenshot taken");

                var toast = new Adw.Toast(message);
                // Translators: Open is a verb
                toast.set_button_label(_("Open"));
                toast.set_action_name("app.open-screenshot");
                Application.application.main_window.add_toast(toast);
                flash_display ();
            } catch (GLib.Error error) {
                warning ("Failed to take screenshot %s", error.message);
                Application.application.main_window.add_toast (new Adw.Toast (_("Could not save screenshot")));
            }
        }

        private void flash_display () {
            var widget = widget.get_parent ();
            widget.add_css_class ("flash");
            Timeout.add (200, () => {
                widget.remove_css_class ("flash");

                return false;
            });
        }

        protected string? username;
        protected string? password;
        protected string? domain;

        protected async void load_auth_credentials (Cancellable cancellable) {
            try {
                var credentials = yield Secret.password_lookup (secret_auth_schema, cancellable,
                                                                "gnome-connections-connection-uuid", uuid);
                if (credentials == null || cancellable.is_cancelled ())
                    return;

                var values = Variant.parse (VariantType.VARDICT, credentials);
                values.lookup ("username", "s", out username);
                values.lookup ("password", "s", out password);
                values.lookup ("domain", "s", out domain);
            } catch (Error error) {
                debug ("Connection credentials unavailable: %s", error.message);
            }
        }

        public async void delete_auth_credentials () {
            if (uuid == null) {
                return;
            }

            try {
                yield Secret.password_clear (secret_auth_schema, null,
                                             "gnome-connections-connection-uuid", uuid);
            } catch (GLib.Error error) {
                debug ("Failed to delete credentials for connection %s: %s", uuid, error.message);
            }
        }

        protected void on_connection_error_cb (string reason) {
            connected = false;
            Application.application.main_window.add_toast(new Adw.Toast(reason));
            Application.application.main_window.show_collection_view (this);
        }

        protected void auth_failed (string reason) {
            disconnect_it ();

            delete_auth_credentials.begin ();
            username = password = domain = null;

            var message = _("Authentication failed: %s").printf (reason);
            Application.application.main_window.show_collection_view (this);
            Application.application.main_window.add_toast(new Adw.Toast(message));
        }

        construct {
            notify.connect (save);
        }

        public void save (GLib.ParamSpec? pspec = null) {
            if (uuid != null && pspec != null)
                Database.get_default ().save_property (this, pspec.name);
        }

        protected void store_auth_credentials () {
            if (this.password == "" || this.password == null)
                return;

            var builder = new GLib.VariantBuilder (GLib.VariantType.VARDICT);

            if (this.username != null)
                builder.add ("{sv}", "username", new GLib.Variant ("s", this.username));

            if (this.domain != null)
                builder.add ("{sv}", "domain", new GLib.Variant ("s", this.domain));

            builder.add ("{sv}", "password", new GLib.Variant ("s", this.password));

            var credentials_str = builder.end ().print (true);

            var label = ("GNOME Connections credentials for '%s'").printf (uuid);
            Secret.password_store.begin (secret_auth_schema,
                                         Secret.COLLECTION_DEFAULT,
                                         label,
                                         credentials_str,
                                         null,
                                         (obj, res) => {
                try {
                    Secret.password_store.end (res);
                } catch (GLib.Error error) {
                    warning ("Failed to store password for '%s' in the keyring: %s", uuid, error.message);
                }
            }, "gnome-connections-connection-uuid", uuid);
        }

        public string get_visible_name () {
            if (display_name != null && display_name != "")
                return display_name;

            return uri;
        }

        public abstract void connect_it ();
        public abstract void disconnect_it ();
    }
}
