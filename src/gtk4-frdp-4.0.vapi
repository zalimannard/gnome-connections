/* SPDX-License-Identifier: GPL-3.0-or-later */
[CCode (cheader_filename = "gtk4-frdp.h", cprefix = "Frdp", lower_case_cprefix = "frdp_")]
namespace GtkFrdp {
    public class Display : Gtk.Widget {
        [CCode (type = "GtkWidget*")]
        public Display ();
        public void open_host (string host, uint port);
        public void close ();
        public bool send_ctrl_alt (uint keyval);
        public void authenticate_finish (string? username, string? password, string? domain);
        public void certificate_verify_ex_finish (uint verification);
        public void certificate_change_verify_ex_finish (uint verification);

        [NoAccessorMethod]
        public string? username { get; set; }
        [NoAccessorMethod]
        public string? password { set; }
        [NoAccessorMethod]
        public string? domain { get; set; }
        [NoAccessorMethod]
        public bool scaling { get; set; }
        [NoAccessorMethod]
        public bool allow_resize { get; set; }
        [NoAccessorMethod]
        public bool resize_supported { get; }

        public signal void rdp_connected ();
        public signal void rdp_disconnected ();
        public signal void rdp_error (string message);
        public signal void rdp_auth_failure (string message);
        public signal void rdp_needs_authentication ();
        public signal void rdp_needs_certificate_verification (string host, uint port,
            string? common_name, string? subject, string? issuer, string? fingerprint, uint flags);
        public signal void rdp_needs_certificate_change_verification (string host, uint port,
            string? common_name, string? new_subject, string? new_issuer, string? new_fingerprint,
            string? old_subject, string? old_issuer, string? old_fingerprint, uint flags);
    }
}
