/* collection-view.vala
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
    [GtkTemplate (ui = "/org/gnome/Connections/ui/collection-view.ui")]
    public class CollectionView : Gtk.Box {
        [GtkChild]
        private unowned Gtk.GridView gridview;
        [GtkChild]
        private unowned Gtk.PopoverMenu gridview_popover;
        [GtkChild]
        public unowned Gtk.SearchBar search_bar;
        [GtkChild]
        private unowned Gtk.SearchEntry search_entry;

        private Connections.ActionsPopover popover_wrapper;
        private ListModel model;
        private CollectionViewFilter filter;

        construct {
            popover_wrapper = new Connections.ActionsPopover ();
            this.insert_action_group ("connection", popover_wrapper.action_group);

            var factory = new Gtk.SignalListItemFactory ();
            factory.bind.connect (bind_cb);
            gridview.set_factory (factory);

            filter = new CollectionViewFilter ();
        }

        public void bind_model (ListModel model) {
            this.model = model;
            var filter_model = new Gtk.FilterListModel(model, filter);
            var no_select_model = new Gtk.NoSelection(filter_model);
            gridview.set_model (no_select_model);
        }

        public void bind_cb (Object object) {
            var item = (Gtk.ListItem) object;
            var conn = item.get_item ();
            var box = new CollectionViewChild (conn as Connection);
            box.child_click.released.connect (on_button_release_event);

            item.set_child(box);
        }

        private void on_button_release_event (Gtk.GestureClick source, int n_press, double x, double y) {
            var child = source.get_widget() as CollectionViewChild;

            if (child != null) {
                launch_context_popover_for_child (child);
            }
        }

        [GtkCallback]
        private void on_child_activated (uint position) {
            var item = model.get_item(position) as Connection;
            if (item == null)
                return;

            Application.application.open_connection (item);
        }

        internal bool launch_context_popover_for_child (CollectionViewChild child) {
            popover_wrapper.update_for_item (child.connection);
            Graphene.Rect rect;
            child.thumbnail.compute_bounds (this, out rect);
            gridview_popover.set_pointing_to ({ (int) rect.get_x(), (int) rect.get_y(), (int) rect.get_width(), (int) rect.get_height() });
            gridview_popover.show ();

            return true;
        }

        [GtkCallback]
        private void on_search_changed () {
            filter.change_filter(search_entry.text);
        }
    }
}
