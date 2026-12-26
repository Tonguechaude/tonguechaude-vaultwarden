# @summary Manages the vaultwarden configuration file and systemd service.
#
# @api private
#
class vaultwarden::service {
  assert_private()

  $_env_file = '/etc/vaultwarden/vaultwarden.env'

  if $vaultwarden::ensure == 'present' {
    file { $_env_file:
      ensure    => 'file',
      owner     => 'root',
      group     => $vaultwarden::vw_group,
      mode      => '0640',
      content   => epp('vaultwarden/vaultwarden.env.epp'),
      show_diff => false, # the file holds unwrapped secrets, keep them out of logs/reports
      require   => File['/etc/vaultwarden'],
      notify    => Systemd::Unit_file['vaultwarden.service'],
    }

    systemd::unit_file { 'vaultwarden.service':
      content => epp('vaultwarden/vaultwarden.service.epp'),
      enable  => $vaultwarden::service_enable,
      active  => $vaultwarden::service_active,
      require => File[$_env_file],
    }
  } else {
    # Stops and disables the service, then removes the unit. The env file is
    # not declared here: install.pp removes /etc/vaultwarden recursively (and
    # declaring both would create a dependency cycle with the reversed
    # service -> install ordering used on removal).
    systemd::unit_file { 'vaultwarden.service':
      ensure => 'absent',
      enable => false,
      active => false,
    }
  }
}
