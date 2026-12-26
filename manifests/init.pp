# @summary Install and configure a vaultwarden server
#
# @param vw_user app user for vaultwarden
# @param vw_group group for the user above
# @param vw_path The directory owned by this module where vaultwarden source is
#   downloaded and compiled. Must be dedicated to vaultwarden: it is fully
#   managed (and removed on ensure => absent). Do not point it at a shared
#   system directory like /opt.
# @param data_dir Runtime data directory (database, attachments, web-vault, etc.)
# @param download_url Base URL for the software archive
# @param vw_version The tag of vaultwarden
# @param db_backend Database backend to compile and use (sqlite, mysql, postgresql)
# @param db_host Database server hostname (ignored for sqlite)
# @param db_port Database server port (defaults to 5432 for postgresql, 3306 for mysql)
# @param db_name Database name (ignored for sqlite)
# @param db_user Database user (ignored for sqlite)
# @param db_password Database password (ignored for sqlite)
# @param manage_db Set up the database server, database and user. This takes over
#   the whole DB server with default settings; on nodes with an existing managed
#   DB, leave it to false and create the database in your profile instead.
#   Soft dependency: requires puppetlabs/postgresql or puppetlabs/mysql to be
#   present in the environment (they are NOT declared in metadata.json).
# @param manage_dependencies Install build/runtime packages. Shared packages
#   (curl, git, openssl, ...) are declared with stdlib::ensure_packages so they
#   can coexist with declarations made elsewhere.
# @param purge_distro_rustup Remove the distribution 'rustup' package, which
#   conflicts with the per-user Rust toolchain installed by the module.
#   Set to false if you need the distro package for something else (compilation
#   will then likely fail). Only effective when manage_dependencies is true.
# @param ensure Whether vaultwarden is installed: present installs and runs
#   it, absent stops and removes the service, its unit file, the configuration (/etc/vaultwarden),
#   the sources (vw_path) and the vaultwarden user/group. The data directory
#   (data_dir: database, attachments, ...) is deliberately kept; remove it
#   manually once you have a backup.
# @param web_vault Whether to install or not the frontend
# @param wv_download_url Base URL for the frontend release
# @param wv_version The tag of vaultwarden frontend
# @param wv_ensure Whether to install or remove the frontend
# @param web_vault_dir Path served as WEB_VAULT_FOLDER (defaults to ${data_dir}/web-vault)
# @param vw_address Address vaultwarden binds to (ROCKET_ADDRESS). Defaults to
#   loopback: vaultwarden is meant to sit behind a TLS reverse proxy on the same
#   host. Set to '0.0.0.0' only if the proxy runs elsewhere.
# @param vw_port Port vaultwarden listens on (ROCKET_PORT)
# @param domain Public URL of the instance (DOMAIN); required for real (HTTPS) deployments
# @param signups_allowed Allow new account registration (SIGNUPS_ALLOWED)
# @param log_file Enable file logging (LOG_FILE) in addition to journald.
#   Must live in a dedicated directory (e.g. /var/log/vaultwarden/vaultwarden.log):
#   the module manages the parent directory. When unset (default), logs only go
#   to journald, which already handles rotation.
# @param log_level Log verbosity (LOG_LEVEL)
# @param manage_logrotate Manage rotation of $log_file with a logrotate::rule
#   (requires puppet/logrotate). The logrotate class is included with defaults;
#   declare it yourself in a profile if you need custom logrotate settings.
#   Only effective when $log_file is set.
# @param logrotate_rotate Number of rotated files to keep
# @param logrotate_frequency Rotation frequency
# @param admin_token Token enabling the /admin panel (unset = admin page disabled).
#   Accepts either a plain text token or a pre-generated Argon2 hash (recommended).
#   Generate a hash with: vaultwarden hash --preset owasp
# @param mail_ensure Enable or disable email features. When absent, signup verification
#   and device email OTP are explicitly disabled so the instance works without SMTP.
# @param smtp_host SMTP server hostname (required when mail_ensure is present)
# @param smtp_from Sender email address (required when mail_ensure is present)
# @param smtp_from_name Sender display name
# @param smtp_port SMTP port
# @param smtp_security SMTP connection security (starttls, force_tls, off)
# @param smtp_username SMTP authentication username
# @param smtp_password SMTP authentication password
# @param service_enable Enable the service at boot
# @param service_active Keep the service running
#
class vaultwarden (
  String[1] $vw_user                                    = 'vaultwarden',
  String[1] $vw_group                                   = 'vaultwarden',
  Stdlib::Absolutepath $vw_path                         = '/opt/vaultwarden',
  Stdlib::Absolutepath $data_dir                        = '/var/lib/vaultwarden',
  Stdlib::HTTPUrl $download_url                         = 'https://github.com/dani-garcia/vaultwarden/archive/refs/tags/',
  String[1] $vw_version                                 = '1.36.0',
  Enum['sqlite', 'mysql', 'postgresql'] $db_backend     = 'postgresql',
  String[1] $db_host                                    = 'localhost',
  Optional[Stdlib::Port] $db_port                       = undef,
  String[1] $db_name                                    = 'vaultwarden',
  String[1] $db_user                                    = 'vaultwarden',
  Optional[Sensitive[String[1]]] $db_password           = undef,
  Boolean $manage_db                                    = false,
  Boolean $manage_dependencies                          = true,
  Boolean $purge_distro_rustup                          = true,
  Enum['present', 'absent'] $ensure                     = 'present',
  Boolean $web_vault                                    = true,
  Stdlib::HTTPUrl $wv_download_url                      = 'https://github.com/dani-garcia/bw_web_builds/releases/download/',
  String[1] $wv_version                                 = 'v2026.4.1',
  Enum['present', 'absent'] $wv_ensure                  = 'present',
  Optional[Stdlib::Absolutepath] $web_vault_dir         = undef,
  Stdlib::Host $vw_address                              = '127.0.0.1',
  Stdlib::Port $vw_port                                 = 8080,
  Optional[Stdlib::HTTPUrl] $domain                     = undef,
  Boolean $signups_allowed                              = true,
  Optional[Stdlib::Absolutepath] $log_file              = undef,
  Enum['trace', 'debug', 'info', 'warn', 'error', 'off'] $log_level = 'info',
  Boolean $manage_logrotate                             = true,
  Integer[1] $logrotate_rotate                          = 14,
  Enum['daily', 'weekly', 'monthly'] $logrotate_frequency = 'daily',
  Optional[Sensitive[String[1]]] $admin_token           = undef,
  Enum['present', 'absent'] $mail_ensure                = 'absent',
  Optional[String[1]] $smtp_host                        = undef,
  Optional[Stdlib::Email] $smtp_from                    = undef,
  Optional[String[1]] $smtp_from_name                   = undef,
  Stdlib::Port $smtp_port                               = 587,
  Enum['starttls', 'force_tls', 'off'] $smtp_security   = 'starttls',
  Optional[String[1]] $smtp_username                    = undef,
  Optional[Sensitive[String[1]]] $smtp_password         = undef,
  Boolean $service_enable                               = true,
  Boolean $service_active                               = true,
) {
  if $manage_db and $db_backend != 'sqlite' and !$db_password {
    fail("vaultwarden: \$db_password is required when \$manage_db is true with the '${db_backend}' backend")
  }

  if $manage_db and $ensure == 'present' {
    case $db_backend {
      'postgresql': {
        include postgresql::server

        postgresql::server::db { $db_name:
          user     => $db_user,
          owner    => $db_user,
          password => postgresql::postgresql_password($db_user, $db_password.unwrap),
        }

        Postgresql::Server::Db[$db_name] -> Class['vaultwarden::service']
      }
      'mysql': {
        include mysql::server

        mysql::db { $db_name:
          user     => $db_user,
          password => $db_password.unwrap,
          host     => 'localhost',
          grant    => ['ALL'],
        }

        Mysql::Db[$db_name] -> Class['vaultwarden::service']
      }
      'sqlite': {
        # sqlite needs no server management youpiiii
      }
      default: {}
    }
  }

  if $ensure == 'present' and !$domain {
    warning('vaultwarden: $domain is not set. TOTP and WebAuthn/passkeys will not work correctly. Set $domain to the public HTTPS URL of your instance (e.g. https://vault.example.com).')
  }

  contain vaultwarden::install
  contain vaultwarden::service

  if $ensure == 'present' {
    if $web_vault {
      contain vaultwarden::web_vault
    }
    if $mail_ensure == 'present' {
      contain vaultwarden::mail
    }
    if $log_file {
      contain vaultwarden::logs
      Class['vaultwarden::install'] -> Class['vaultwarden::logs'] -> Class['vaultwarden::service']
    }

    Class['vaultwarden::install'] -> Class['vaultwarden::service']
    if $web_vault {
      Class['vaultwarden::install'] -> Class['vaultwarden::web_vault']
      Class['vaultwarden::web_vault'] -> Class['vaultwarden::service']
    }
    if $mail_ensure == 'present' {
      Class['vaultwarden::mail'] -> Class['vaultwarden::service']
    }
  } else {
    # Removal runs the other way around: stop and remove the service first,
    # then clean up sources, configuration and the user/group.
    Class['vaultwarden::service'] -> Class['vaultwarden::install']
  }
}
