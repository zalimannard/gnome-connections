/* application.vala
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

using Config;

namespace Connections {
    private class Application : Adw.Application {
        public static Application application;

        public ListStore model;

        private List<Connections.Window> windows;
        public unowned Window main_window {
            get { return (windows.length () > 0) ? windows.data : null; }
        }

        public GLib.Settings settings;
        private bool first_run {
            get { return settings.get_boolean ("first-run"); }
            set { settings.set_boolean ("first-run", value); }
        }

        private Connection pending_connection = null;
        public string latest_screenshot;

        construct {
            application_id = Config.APPLICATION_ID;
            windows = new List<Connections.Window> ();
            model = new GLib.ListStore (typeof (Connections.Connection));
        }

        public Application () {
            application = this;

            flags |= ApplicationFlags.HANDLES_COMMAND_LINE;

            settings = new GLib.Settings (Config.APPLICATION_ID);

            var action = new GLib.SimpleAction ("help", null);
            action.activate.connect (show_help);
            add_action (action);

            action = new GLib.SimpleAction ("about", null);
            action.activate.connect (show_about_dialog);
            add_action (action);

            action = new GLib.SimpleAction ("quit", null);
            action.activate.connect (quit_app);
            add_action (action);

            set_accels_for_action("app.help", { "F1" });
            set_accels_for_action("app.quit", { "<Control>q" });
            set_accels_for_action("win.toggle-fullscreen", { "F11" });
            set_accels_for_action("win.toggle-search-mode", { "<Control>f" });
            set_accels_for_action("win.assistant-popdown", { "<Control>n" });

            action = new GLib.SimpleAction ("undo-delete", null);
            action.activate.connect (() =>
            {
                debug ("Connection deletion cancelled by user. Re-adding to view");
                var conn = pending_connection;
                pending_connection = null;
                if (conn != null)
                {
                    Application.application.model.insert (0, conn);
                }
            });
            add_action (action);

            action = new GLib.SimpleAction ("open-screenshot", null);
            action.activate.connect (() =>
            {
                debug ("Opening screenshot file");
                var launcher = new Gtk.FileLauncher (File.new_for_path (latest_screenshot + ".png"));
                launcher.launch.begin (main_window, null);
            });
            add_action (action);
        }

        private void show_help () {
            var dialog = new Adw.AlertDialog (_("Help"), null) { content_width = 480 };
            var guide = new Gtk.Box (Gtk.Orientation.VERTICAL, 16);
            guide.append (help_topic (_("Connect to another computer"),
                _("Enable RDP on the remote computer. Select +, enter the host name or IP address, and select Connect.")));
            guide.append (help_topic (_("Resize the remote desktop"),
                _("Open Properties in the connection menu. Under Display, choose Resize desktop if the server supports it.")));
            guide.append (help_topic (_("Appearance"),
                _("Use the buttons at the top of the menu to follow the system style or choose light or dark.")));

            var manual = new Gtk.LinkButton.with_label ("https://help.gnome.org/connections/index.html",
                                                        _("GNOME Connections Manual"));
            manual.halign = Gtk.Align.START;
            guide.append (manual);
            dialog.extra_child = guide;
            dialog.add_response ("close", _("Close"));
            dialog.default_response = "close";
            dialog.present (main_window);
        }

        private Gtk.Widget help_topic (string title, string description) {
            var topic = new Gtk.Box (Gtk.Orientation.VERTICAL, 4);
            var heading = new Gtk.Label (title) { xalign = 0, wrap = true };
            heading.add_css_class ("heading");
            topic.append (heading);
            topic.append (new Gtk.Label (description) { xalign = 0, wrap = true });
            return topic;
        }

        private void show_about_dialog () {
            string[] developers = {
                "Felipe Borges <felipeborges@gnome.org>"
            };
            string[] designers = {
                "Jakub Steiner <jsteiner@redhat.com>"
            };

            var about = new Adw.AboutWindow() {
              designers = designers,
              developers = developers,
              translator_credits = _("translator-credits"),
              copyright = "\xc2\xa9 2020 Red Hat, Inc.",
              license_type = Gtk.License.GPL_3_0,
              application_name = _("Connections"),
              application_icon = application_id,
              version = Config.VERSION
            };
            about.set_transient_for (Application.application.main_window);
            about.present ();
        }

        public override void startup () {
            set_resource_base_path ("/org/gnome/Connections/");
            base.startup ();

            Environment.set_prgname (application_id);
            Gtk.Window.set_default_icon_name (application_id);

            add_action (settings.create_action ("color-scheme"));
            settings.changed["color-scheme"].connect (update_color_scheme);
            update_color_scheme ();
        }

        private void update_color_scheme () {
            var style_manager = get_style_manager ();
            switch (settings.get_string ("color-scheme")) {
                case "light":
                    style_manager.color_scheme = Adw.ColorScheme.FORCE_LIGHT;
                    break;
                case "dark":
                    style_manager.color_scheme = Adw.ColorScheme.FORCE_DARK;
                    break;
                default:
                    style_manager.color_scheme = Adw.ColorScheme.DEFAULT;
                    break;
            }
        }

        public override void activate () {
            base.activate ();

            if (main_window != null) {
                main_window.present ();
                return;
            }

            add_new_window ();

            if (first_run) {
                (new OnboardingDialog (main_window)).present ();

                first_run = !first_run;
            }

            load_connections ();
        }

        public Window add_new_window () {
            var window = new Connections.Window (this);

            windows.append (window);
            window.present ();

            return window;
        }

        public void add_connection (string uri) {
            var address = RdpConnection.parse_address (uri);
            if (address == null) {
                main_window.add_toast (new Adw.Toast (_("Invalid RDP address")));
                return;
            }

            var port = address.get_port () == -1 ? 3389 : address.get_port ();
            for (uint idx = 0; idx < model.get_n_items (); idx++) {
                var existing = (Connection) model.get_item (idx);
                if (existing.protocol == address.get_scheme () && existing.host != null &&
                    existing.host.ascii_casecmp (address.get_host ()) == 0 && existing.port == port) {
                    open_connection (existing);
                    return;
                }
            }

            var connection = new RdpConnection.from_uri (address.to_string ());
            model.insert (0, connection);
            open_connection (connection);
        }

        public void remove_connection (Connection connection) {
            pending_connection = connection;

            for (int i = 0; i < model.get_n_items (); i++) {
                if ((model.get_item (i) as Connection) == connection) {
                    model.remove (i);

                    break;
                }
            }

            var message = _("Connection to “%s” has been deleted").printf (connection.display_name != "" && connection.display_name != null ?
                                                                           connection.display_name : connection.uri);

            var toast = new Adw.Toast(message);
            toast.set_button_label(_("Undo"));
            toast.set_action_name("app.undo-delete");
            toast.dismissed.connect(() =>
            {
                var conn = pending_connection;
                if (conn != null)
                {
                    debug ("User did not cancel deletion. Deleting now...");
                    connection.disconnect_it ();
                    connection.delete_auth_credentials.begin ();
                    Database.get_default ().delete_connection (connection);
                }
            });
            main_window.add_toast(toast);
        }

        public void load_connections () {
            var db = new Database ();
            foreach (var connection in db.get_connections ()) {
                model.append (connection);
            }
        }

        public void open_connection (Connection connection) {
            main_window.open_connection (connection);
        }

        public override void shutdown () {
            base.shutdown ();

            for (int idx = 0; idx < model.get_n_items (); idx++) {
                var connection = (Connection)model.get_item (idx);

                connection.disconnect_it ();
            }
        }

        public void quit_app () {
            foreach (var window in windows)
                window.hide ();

            quit ();
        }

        static bool opt_fullscreen;
        static string[] opt_uris;
        const OptionEntry[] options = {
            { "", 0, 0, GLib.OptionArg.STRING_ARRAY, ref opt_uris, N_ ("URL to connect"), null },
            { "fullscreen", 'f', 0, GLib.OptionArg.NONE, ref opt_fullscreen, N_("Open in full screen"), null },
            { null }
        };
        public override int command_line (GLib.ApplicationCommandLine cmdline) {
            opt_uris = null;
            opt_fullscreen = false;

            var parameter_string = _("A remote desktop client for the GNOME desktop environment");
            var opt_context = new OptionContext ("— " + parameter_string);
            opt_context.add_main_entries (options, null);

            try {
                string[] args1 = cmdline.get_arguments ();
                unowned string[] args2 = args1;
                opt_context.parse (ref args2);
            } catch (GLib.OptionError error) {
                cmdline.printerr ("%s\n", error.message);

                return 1;
            }

            if (opt_uris != null && opt_uris.length > 1) {
                cmdline.printerr (_("Too many command-line arguments specified.\n"));

                return 1;
            }
            activate ();

            if (opt_uris != null) {
                var uri = opt_uris[0];

                add_connection (uri);
            }

            main_window.fullscreened_mode = opt_fullscreen;

            return 0;
        }
    }
}
