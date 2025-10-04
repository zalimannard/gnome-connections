/* display-view.vala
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

using Gtk;
using Gdk;

namespace Connections {
    [GtkTemplate (ui = "/org/gnome/Connections/ui/display-view.ui")]
    private class DisplayView : Bin {

        [GtkChild]
        private unowned Gtk.ScrolledWindow scroll_box;

        [GtkChild]
        private unowned Stack stack;

        [GtkChild]
        private unowned Label size_label;
        [GtkChild]
        private unowned Button escape_fullscreen_button;

        private Connection? connection;

        private ulong show_display_id;

        construct {
            event_box.set_events (EventMask.POINTER_MOTION_MASK |
                                  EventMask.SCROLL_MASK |
                                  EventMask.SMOOTH_SCROLL_MASK);
        }

        private void remove_display () {
            var widget = event_box.get_child ();
            if (widget != null)
                event_box.remove (widget);

            if (connection == null)
                return;

            connection.dispose_display ();
            connection = null;
        }

        public void replace_display (Connection connection) {
            if (event_box.get_child () == connection.widget)
                return;

            remove_display ();

            this.connection = connection;
            var display = connection.widget;

            display.set_events (display.get_events () & ~EventMask.POINTER_MOTION_MASK);
            event_box.add (display);
            event_box.show_all ();

            ulong draw_id = 0;
            draw_id = display.draw.connect (() => {
                display.disconnect (draw_id);

                /*cursor_id = display.get_window ().notify["cursor"].connect (() => {
                   event_box.get_window ().set_cursor (display.get_window ().cursor);
                });*/

                return false;
            });
        }

        public void connect_to (Connection connection) {
            stack.set_visible_child_name ("loading");
            switch_to (connection);
            connection.connect_it ();
        }

        public void switch_to (Connection connection) {
            if (show_display_id != 0) {
                this.connection.disconnect (show_display_id);
                show_display_id = 0;
            }

            this.connection = connection;
            scroll_box.set_child (connection.widget);

            show_display_id = connection.show.connect (show_display);
        }

        private void show_display () {
            stack.set_visible_child_name ("display");
        }

        [GtkCallback]
        private bool on_event_box_scroll_event (Gdk.EventScroll scroll_event) {
            if (scroll_event.type == EventType.GRAB_BROKEN)
                return false;

            if (event_box.get_child () != null) {
                if ((event_box.get_child ().get_events () & EventMask.SMOOTH_SCROLL_MASK) == 0) {
                    if (scroll_event.delta_x >= 0.5)
                        scroll_event.direction = ScrollDirection.RIGHT;
                    else if (scroll_event.delta_x <= -0.5)
                        scroll_event.direction = ScrollDirection.LEFT;

                    if (scroll_event.delta_y >= 0.5)
                        scroll_event.direction = ScrollDirection.DOWN;
                    else if (scroll_event.delta_y <= -0.5)
                        scroll_event.direction = ScrollDirection.UP;
                }

                event_box.get_child ().event (scroll_event);
            }

            return false;
        }

        [GtkCallback]
        private bool on_event_box_event (Gdk.Event event) {
            if (event.type == EventType.GRAB_BROKEN ||
                event.type == EventType.SCROLL)
                return false;

            if (event_box.get_child () != null)
                event_box.get_child ().event (event);

            return false;
        } 

        private uint size_label_timeout;
        private int width = -1;
        private int height = -1;
        public override void size_allocate (int width, int height, int baseline) {
            base.size_allocate (width, height, baseline);

            if (this.width == get_width() && this.height == get_height()) {
                return;
            }

            this.width = get_width();
            this.height = get_height();

            // Translators: Showing size of widget as WIDTH×HEIGHT here.
            size_label.label = _("%d×%d").printf (width, height);
            size_label.visible = true;

            if (size_label_timeout != 0) {
                Source.remove (size_label_timeout);
                size_label_timeout = 0;
            }

            size_label_timeout = Timeout.add_seconds (3, () => {
                size_label.visible = false;
                size_label_timeout = 0;
                return false;
            });
        }

        [GtkCallback]
        private void on_escape_fullscreen_button_clicked () {
            Application.application.main_window.fullscreened = false;
            escape_fullscreen_button.visible = false;
        }

        public void on_motion (double x, double y) {
            if (Application.application.main_window.fullscreened)
              escape_fullscreen_button.visible = (y < 40);
        }
    }

    private class Bin : Gtk.Widget {
        private Gtk.Widget _child;
        public Gtk.Widget child { get {
                return this._child;
            }
            set {
                value.set_parent (this);
                this._child = value;
            }
        }

        public override void measure (Gtk.Orientation orientation, int for_size, out int minimum, out int natural, out int minimum_baseline, out int natural_baseline) {
            this._child.measure (orientation, for_size, out minimum, out natural, out minimum_baseline, out natural_baseline);
        }

        private void compute_child_allocation (out Gtk.Allocation allocation) {
            allocation.x = 0;
            allocation.x = 0;
            allocation.width = this.get_width ();
            allocation.height = this.get_height ();
        }

        public override void size_allocate (int width, int height, int baseline) {
            Gtk.Allocation new_allocation;
            this.compute_child_allocation (out new_allocation);
            this._child.allocate_size (new_allocation, -1);
        }

        public override Gtk.SizeRequestMode get_request_mode () {
            return this._child.get_request_mode ();
        }

        public override void compute_expand_internal (out bool hexpand_p, out bool vexpand_p) {
            this._child.compute_expand_internal (out hexpand_p, out vexpand_p);
        }
    }

}
