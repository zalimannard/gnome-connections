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

            flags |= ApplicationFlags.HANDLES_COMMAND_LINE | ApplicationFlags.HANDLES_OPEN;

            settings = new GLib.Settings ("org.gnome.Connections");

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
            var launcher = new Gtk.UriLauncher ("help:gnome-connections");
            launcher.launch.begin (main_window, null);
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

            Adw.StyleManager.get_default ().color_scheme = PREFER_DARK;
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
            var connection = Database.get_default ().add_connection (uri);
            if (connection == null)
                return;

            model.insert (0, connection);

            open_connection (connection);
        }

        public void add_connection_from_file (string file_path) {
            Connection? connection = null;
            var mime_type = GLib.ContentType.guess(file_path, null, null);

            switch (mime_type) {
                //  case "application/x-vnc": TODO
                //      connection = new VncConnection.from_vnc_file (file_path);
                //      break;
                default:
                    warning ( _ ("Couldn’t open file of unknown mime type %s".printf (mime_type)));
                    break;
            }

            if (connection == null)
                return;

            model.insert (0, connection);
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

        public override void open(File[] files, string hint)
        {
            activate();

                foreach (var file in files) {
                    add_connection_from_file(file.get_path());
                }
        }

        public override void shutdown () {
            base.shutdown ();

            for (int idx = 0; idx < model.get_n_items (); idx++) {
                var connection = (Connection)model.get_item (idx);

                if (connection.connected)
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
        static string opt_file_import_uri;
        const OptionEntry[] options = {
            { "", 0, 0, GLib.OptionArg.STRING_ARRAY, ref opt_uris, N_ ("URL to connect"), null },
            { "file", 'F', 0, GLib.OptionArg.FILENAME, ref opt_file_import_uri, N_ ("Open .vnc or .rdp file at the given PATH"), N_ ("PATH") },
            { "fullscreen", 'f', 0, GLib.OptionArg.NONE, ref opt_fullscreen, N_("Open in full screen"), null },
            { null }
        };
        public override int command_line (GLib.ApplicationCommandLine cmdline) {
            opt_uris = null;
            opt_file_import_uri = null;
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

                // TODO: throw a notification if this fails.
                add_connection (uri);
            }

            if (opt_file_import_uri != null) {
                add_connection_from_file (opt_file_import_uri);
            }

            main_window.fullscreened = opt_fullscreen;

            return 0;
        }
    }
}
