/* window.vala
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
    [GtkTemplate (ui = "/org/gnome/Connections/ui/window.ui")]
    private class Window : Adw.ApplicationWindow {

        [GtkChild]
        private unowned Adw.ToastOverlay toast_overlay;

        [GtkChild]
        private unowned Adw.NavigationView navigation_view;

        [GtkChild]
        private unowned Adw.NavigationPage collection_page;
        [GtkChild]
        private unowned Gtk.Stack collection_stack;
        [GtkChild]
        private unowned Adw.StatusPage empty_view;
        [GtkChild]
        public unowned CollectionView collection_view;

        [GtkChild]
        private unowned Adw.NavigationPage display_page;
        [GtkChild]
        private unowned Adw.HeaderBar display_headerbar;
        [GtkChild]
        private unowned DisplayView display_view;

        [GtkChild]
        private unowned Gtk.MenuButton new_button;
        [GtkChild]
        public unowned Gtk.Button search_button;

        private Adw.Toast current_toast = null;

        public DialogsWindow dialogs_window;

        public bool fullscreened {
            get { return is_fullscreen (); }
            set {
                if (value)
                    fullscreen ();
                else
                    unfullscreen ();
            }
        }
        private uint configure_id;
        private const uint configure_id_timeout = 100;  // 100ms

        private weak Connections.Connection connection;
        private ulong connection_notify_display_name;

        private const GLib.ActionEntry[] action_entries = {
            {"take_screenshot", take_screenshot_activated},
            {"fullscreen", fullscreen_activated},
            {"properties", properties_activated},
        };

        private const GLib.ActionEntry[] key_input_action_entries = {
            {"ctrl+alt+backspace", ctrl_alt_backspace_activated},
            {"ctrl+alt+del", ctrl_alt_del_activated},
            {"ctrl+alt+f1", ctrl_alt_fn_activated},
            {"ctrl+alt+f2", ctrl_alt_fn_activated},
            {"ctrl+alt+f3", ctrl_alt_fn_activated},
            {"ctrl+alt+f7", ctrl_alt_fn_activated},
        };

        [GtkChild]
        public Window (Adw.Application app) {
            Object (application: app);

            var action_group = new GLib.SimpleActionGroup ();
            action_group.add_action_entries (action_entries, this);
            this.insert_action_group ("display", action_group);

            var key_input_action_group = new GLib.SimpleActionGroup ();
            key_input_action_group.add_action_entries (key_input_action_entries, this);
            this.insert_action_group ("key", key_input_action_group);

            empty_view.icon_name = "%s-symbolic".printf (app.application_id);

            bind_model (Application.application.model);
            Application.application.model.items_changed.connect (items_changed);

            dialogs_window = new DialogsWindow ();
            dialogs_window.set_modal (true);
            dialogs_window.set_transient_for (this);

            try {
                var style_provider = new Gtk.CssProvider ();
                var file = File.new_for_uri ("resource:///org/gnome/Connections/ui/style.css");
                style_provider.load_from_file (file);

                Gtk.StyleContext.add_provider_for_display (Gdk.Display.get_default (),
                                                          style_provider,
                                                          Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
            } catch (GLib.Error error) {
                warning ("Failed to load CSS: %s", error.message);
            }

            search_button.bind_property ("active", collection_view.search_bar, "search_mode_enabled", BindingFlags.BIDIRECTIONAL);

            if (app.application_id == "org.gnome.Connections.Devel") {
                add_css_class ("devel");
            }

            // add window actions
            var action = new GLib.SimpleAction ("toggle-search-mode", null);
            action.activate.connect (() => { collection_view.search_bar.search_mode_enabled = !collection_view.search_bar.search_mode_enabled; });
            add_action (action);

            action = new GLib.SimpleAction ("toggle-fullscreen", null);
            action.activate.connect (() => { fullscreened = !fullscreened; });
            add_action (action);

            action = new GLib.SimpleAction ("assistant-popdown", null);
            action.activate.connect (() => { show_new_popup (); });
            add_action (action);

            close_request.connect (on_close);

            /* Restore window size */
            var size = Application.application.settings.get_value ("window-size");
            if (size.n_children () == 2) {
                set_default_size ((int) size.get_child_value (0), (int) size.get_child_value (1));
            }
        }

        public void add_toast (Adw.Toast toast) {
            if (current_toast != null)
                current_toast.dismiss ();

            current_toast = toast;
            toast_overlay.add_toast (toast);
        }

        public void bind_model (ListModel model) {
            collection_view.bind_model (model);

            model.items_changed.connect (() => {
                search_button.visible = model.get_n_items () > 0;
            });
        }

        public void items_changed () {
            if (Application.application.model.get_n_items () > 0)
                collection_stack.set_visible_child (collection_view);
            else
                collection_stack.set_visible_child (empty_view);
        }

        public void open_connection (Connection connection) {
            collection_stack.set_visible_child (display_view);
            show_display_view (connection);

            if (!connection.connected)
                display_view.connect_to (connection);
            else
                display_view.switch_to (connection);
        }

        public void show_collection_view () {
            collection_stack.set_visible_child (collection_view);
            set_title (_("Connections"));
        }

        public void show_preferences_window (Connection connection) {
            //  if (connection is VncConnection) TODO
            //      (new VncPreferencesWindow (connection)).present ();
            //  else
            if (connection is RdpConnection)
                (new RdpPreferencesWindow (connection)).present ();
            #if HAS_SPICE
            else if (connection is SpiceConnection)
                (new SpicePreferencesWindow (connection)).present ();
            #endif
            else
                debug ("Failed to launch preferences window for %s", connection.uri);
        }

        private bool on_close () {
            if (current_toast != null)
                current_toast.dismiss ();

            return false;
        }

        private void show_new_popup () {
            new_button.popup ();
        }

        private void properties_activated () {
            Application.application.main_window.show_preferences_window (connection);
        }

        private void take_screenshot_activated () {
            if (connection != null)
                connection.take_screenshot.begin ();
        }

        private void fullscreen_activated () {
            Application.application.main_window.fullscreened =
                !Application.application.main_window.fullscreened;
        }

        [GtkCallback]
        public void disconnect_button_clicked () {
            connection.disconnect_it ();

            Application.application.main_window.show_collection_view ();
        }

        private void update_display_title () {
            display_page.title = connection.get_visible_name ();
        }

        public void show_display_view (Connection connection) {
            if (this.connection != connection) {
                if (this.connection != null) {
                    this.connection.disconnect (this.connection_notify_display_name);
                }
                this.connection = connection;
                this.connection_notify_display_name = this.connection.notify["display-name"].connect (update_display_title);
                update_display_title ();
            }

            if (navigation_view.get_visible_page () != display_page) {
                navigation_view.push (display_page);
            }
        }

        private void ctrl_alt_backspace_activated () {
            uint[] keyvals = { Gdk.Key.Control_L, Gdk.Key.Alt_L, Gdk.Key.BackSpace };

            send_keys (keyvals);
        }

        private void ctrl_alt_del_activated () {
            uint[] keyvals = { Gdk.Key.Control_L, Gdk.Key.Alt_L, Gdk.Key.Delete };

            send_keys (keyvals);
        }

        private void ctrl_alt_fn_activated (GLib.SimpleAction action) {
            uint[] keyvals = { Gdk.Key.Control_L, Gdk.Key.Alt_L, 0 };

            if (action.name[action.name.length - 1] == '1')
                keyvals[2] = Gdk.Key.F1;
            else if (action.name[action.name.length - 1] == '2')
                keyvals[2] = Gdk.Key.F2;
            else if (action.name[action.name.length - 1] == '3')
                keyvals[3] = Gdk.Key.F3;
            else if (action.name[action.name.length - 1] == '7')
                keyvals[2] = Gdk.Key.F7;
            else {
                warn_if_reached ();

                return;
            }

            send_keys (keyvals);
        }

        private void send_keys (uint[] keyvals) {
            connection.send_keys (keyvals);
        }

        private void save_window_geometry () {
            int width, height;

            if (is_maximized())
                return;

            width = get_size (Gtk.Orientation.HORIZONTAL);
            height = get_size (Gtk.Orientation.VERTICAL);
            Application.application.settings.set ("window-size", "(ii)", width, height);
        }

        [GtkCallback]
        private void on_size_changed () {
            if (fullscreened) {
                return;
            }

            if (configure_id != 0) {
                GLib.Source.remove (configure_id);
            }

            configure_id = Timeout.add (configure_id_timeout, () => {
                configure_id = 0;
                save_window_geometry ();

                return false;
            });
        }
    }
}

