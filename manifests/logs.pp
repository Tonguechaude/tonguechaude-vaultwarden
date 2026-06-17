# @summary Manages the log directory and the logrotate policy for file logging.
#
# @api private
#
class vaultwarden::logs {
  assert_private()

  $vw_user  = $vaultwarden::vw_user
  $vw_group = $vaultwarden::vw_group
  $log_file = $vaultwarden::log_file

  $_log_dir = dirname($log_file)

  # Same rule as for vw_path: the module only owns dedicated directories.
  if $_log_dir in ['/', '/var', '/var/log'] {
    fail("vaultwarden: \$log_file must live in a dedicated directory (e.g. /var/log/vaultwarden/vaultwarden.log), '${_log_dir}' is a shared system directory")
  }

  file { $_log_dir:
    ensure => 'directory',
    owner  => $vw_user,
    group  => $vw_group,
    mode   => '0750',
  }

  if $vaultwarden::manage_logrotate {
    include logrotate

    logrotate::rule { 'vaultwarden':
      path          => $log_file,
      rotate        => $vaultwarden::logrotate_rotate,
      rotate_every  => $vaultwarden::logrotate_frequency,
      su            => true,
      su_user       => $vw_user,
      su_group      => $vw_group,
      copytruncate  => true, # vaultwarden keeps the fd open and has no reopen signal
      missingok     => true,
      compress      => true,
      delaycompress => true,
      ifempty       => false,
      require       => File[$_log_dir],
    }
  }
}
