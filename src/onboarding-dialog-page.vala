// This file is part of GNOME Boxes. License: LGPLv2+
using Gtk;

[CCode (cname = "gtk_css_provider_load_from_string")]
private extern void load_from_string (CssProvider provider, string data);

namespace Connections {
    [GtkTemplate (ui = "/org/gnome/Connections/ui/onboarding-dialog-page.ui")]
    private class OnboardingDialogPage : Adw.Bin {
        [GtkChild]
        private unowned Label title_label;
        [GtkChild]
        private unowned Label description_label;

        public string title {
            set {
                title_label.label = value;
            }
            get {
                return title_label.label;
            }
        }
        public string description {
            set {
                description_label.label = value;
            }
            get {
                return description_label.label;
            }
        }

        public string image { set; get; }

        [GtkCallback]
        private void load_css () {
            var provider = new CssProvider ();
            var css = """
              .onboarding-dialog-page {
                background-image: url("resource://%s");
              }
            """.printf (image);

            // FIXME: provider.load_from_string (css)
            load_from_string (provider, css);

            StyleContext.add_provider_for_display (get_display(), provider, STYLE_PROVIDER_PRIORITY_APPLICATION);
        }
    }
}
