connections_sources = [
  'actions-popover.vala', 
  'assistant.vala',
  'auth-dialog.vala',
  'application.vala',
  'connection.vala',
  'collection-view.vala',
  'collection-view-child.vala',
  'collection-view-filter.vala',
  'database.vala',
  'display-view.vala',
  'main.vala',
  'dialogs.vala',
  'onboarding-dialog.vala',
  'onboarding-dialog-page.vala',
  'rdp-connection.vala',
  'rdp-preferences-window.vala',
  # 'vnc-connection.vala', TODO
  # 'vnc-preferences-window.vala',
  'window.vala',
]

# if spice_dep_found TODO
#   add_project_arguments('-D', 'HAS_SPICE', language: 'vala')

#   connections_sources += [
#     'spice-connection.vala',
#     'spice-preferences-window.vala',
#   ]
# endif

connections_sources += gnome.compile_resources('connections-resources',
  'connections.gresource.xml',
  c_name: 'connections'
)

c_args = [
    '-DGETTEXT_PACKAGE="gnome-connections"',
    '-w',
]

vala_args = [
  '--enable-experimental',
  '--disable-since-check',
  '--target-glib=2.66',
  '--vapidir=/app/share/vala/vapi', # for flatpak
  '--vapidir=' + meson.project_source_root () / 'subprojects' / 'vala-extra-vapis',
]
executable('gnome-connections', connections_sources,
  vala_args: vala_args,
  c_args: c_args,
  dependencies: connections_deps,
  install: true,
  install_rpath: join_paths (get_option ('prefix'), get_option ('libdir'), meson.project_name ())
)
