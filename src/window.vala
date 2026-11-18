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
    [GtkTemplate (ui = "/org/gnome/Connections/ui/theme-selector.ui")]
    private class ThemeSelector : Gtk.Box {
    }

    [GtkTemplate (ui = "/org/gnome/Connections/ui/window.ui")]
    private class Window : Adw.ApplicationWindow {

        [GtkChild]
        private unowned Adw.ToastOverlay toast_overlay;

        [GtkChild]
        private unowned Adw.NavigationView navigation_view;

        [GtkChild]
        private unowned Gtk.Stack collection_stack;
        [GtkChild]
        private unowned Adw.StatusPage empty_view;
        [GtkChild]
        public unowned CollectionView collection_view;

        [GtkChild]
        private unowned Adw.NavigationPage display_page;
        [GtkChild]
        private unowned Adw.ToolbarView remote_toolbar;
        [GtkChild]
        private unowned DisplayView display_view;
        [GtkChild]
        private unowned Gtk.MenuButton send_keys_button;

        [GtkChild]
        private unowned Gtk.MenuButton new_button;
        [GtkChild]
        public unowned Gtk.Button search_button;

        private Adw.Toast current_toast = null;

        public ConnectionDialogs connection_dialogs;

        public bool fullscreened_mode {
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
            {"send-keys", send_keys_activated, "s"},
        };

        public Window (Adw.Application app) {
            Object (application: app);

            var action_group = new GLib.SimpleActionGroup ();
            action_group.add_action_entries (action_entries, this);
            this.insert_action_group ("display", action_group);
            display_view.bind_property ("session-visible", send_keys_button, "sensitive", BindingFlags.SYNC_CREATE);

            empty_view.icon_name = "%s-symbolic".printf (app.application_id);

            bind_model (Application.application.model);
            Application.application.model.items_changed.connect (items_changed);

            connection_dialogs = new ConnectionDialogs (this);

            var style_provider = new Gtk.CssProvider ();
            style_provider.load_from_resource ("/org/gnome/Connections/ui/style.css");
            Gtk.StyleContext.add_provider_for_display (get_display (), style_provider,
                                                      Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
            notify["fullscreened"].connect (() => {
                remote_toolbar.reveal_top_bars = !is_fullscreen ();
            });

            search_button.bind_property ("active", collection_view.search_bar, "search_mode_enabled", BindingFlags.BIDIRECTIONAL);

            // add window actions
            var action = new GLib.SimpleAction ("toggle-search-mode", null);
            action.activate.connect (() => { collection_view.search_bar.search_mode_enabled = !collection_view.search_bar.search_mode_enabled; });
            add_action (action);

            action = new GLib.SimpleAction ("toggle-fullscreen", null);
            action.activate.connect (() => { fullscreened_mode = !fullscreened_mode; });
            add_action (action);

            action = new GLib.SimpleAction ("assistant-popdown", null);
            action.activate.connect (() => { show_new_popup (); });
            add_action (action);

            navigation_view.popped.connect ((page) => {
                if (page == display_page) {
                    connection_dialogs.dismiss ();
                    connection?.disconnect_it ();
                }
            });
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
            if (current_toast != null) {
                current_toast.dismiss ();
                current_toast = null;
            }

            show_display_view (connection);

            if (!connection.connected)
                display_view.connect_to (connection);
            else
                display_view.switch_to (connection);
        }

        public void show_collection_view (Connection? closed_connection = null) {
            if (closed_connection != null && connection != closed_connection)
                return;

            connection_dialogs.dismiss ();
            if (navigation_view.get_visible_page () == display_page)
                navigation_view.pop ();
            fullscreened_mode = false;
            items_changed ();
            set_title (_("Connections"));
        }

        public void show_preferences_window (Connection connection) {
            //  if (connection is VncConnection) TODO
            //      (new VncPreferencesWindow (connection)).present ();
            //  else
            if (connection is RdpConnection)
                (new RdpPreferencesWindow ((RdpConnection) connection)).present ();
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

        private void send_keys_activated (SimpleAction action, Variant? parameter) {
            var rdp = connection as RdpConnection;
            if (navigation_view.get_visible_page () != display_page || rdp == null || !rdp.connected)
                return;

            var keyval = Gdk.keyval_from_name (parameter.get_string ());
            if (!rdp.send_ctrl_alt (keyval))
                add_toast (new Adw.Toast (_("Could not send key combination")));
        }

        private void take_screenshot_activated () {
            if (connection != null)
                connection.take_screenshot.begin ();
        }

        private void fullscreen_activated () {
            Application.application.main_window.fullscreened_mode =
                !Application.application.main_window.fullscreened_mode;
        }

        [GtkCallback]
        public void disconnect_button_clicked () {
            connection?.disconnect_it ();
            show_collection_view ();
        }

        private void update_display_title () {
            display_page.title = connection.get_visible_name ();
        }

        public void show_display_view (Connection connection) {
            if (this.connection != connection) {
                if (this.connection != null) {
                    this.connection.disconnect (this.connection_notify_display_name);
                    this.connection.disconnect_it ();
                    connection_dialogs.dismiss ();
                }
                this.connection = connection;
                this.connection_notify_display_name = this.connection.notify["display-name"].connect (update_display_title);
                update_display_title ();
            }

            if (navigation_view.get_visible_page () != display_page) {
                navigation_view.push (display_page);
            }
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
            if (fullscreened_mode) {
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
