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
    private class DisplayView : Adw.Bin {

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
            var motion_controller = new Gtk.EventControllerMotion();
            motion_controller.motion.connect(on_motion);
            add_controller(motion_controller);

            var scroll_controller =  new Gtk.EventControllerScroll (Gtk.EventControllerScrollFlags.BOTH_AXES);
            scroll_controller.scroll.connect (on_scroll_event);
            add_controller (scroll_controller);
        }

        private void remove_display () {
            var widget = scroll_box.get_child ();
            if (widget != null)
                scroll_box.set_child (null);

            if (connection == null)
                return;

            connection.dispose_display ();
            connection = null;
        }

        public void replace_display (Connection connection) {
            if (scroll_box.get_child () == connection.widget)
                return;

            remove_display ();

            this.connection = connection;
            var display = connection.widget;

            scroll_box.set_child (display);
            scroll_box.show ();

            ulong draw_id = 0;
            //  draw_id = display.draw.connect (() => { TODO
            //      display.disconnect (draw_id);

            //      /*cursor_id = display.get_window ().notify["cursor"].connect (() => {
            //         scroll_box.get_window ().set_cursor (display.get_window ().cursor);
            //      });*/

            //      return false;
            //  });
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

        private bool on_scroll_event (double dx, double dy) {
            //  if (scroll_event.type == EventType.GRAB_BROKEN) TODO
            //      return false;

            //  if (scroll_box.get_child () != null) {
            //      if ((scroll_box.get_child ().get_events () & EventMask.SMOOTH_SCROLL_MASK) == 0) {
            //          if (dx >= 0.5)
            //              scroll_event.direction = ScrollDirection.RIGHT;
            //          else if (dx <= -0.5)
            //              scroll_event.direction = ScrollDirection.LEFT;

            //          if (dy >= 0.5)
            //              scroll_event.direction = ScrollDirection.DOWN;
            //          else if (dy <= -0.5)
            //              scroll_event.direction = ScrollDirection.UP;
            //      }

            //      scroll_box.get_child ().event (scroll_event);
            //  }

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

}
