# @summary Installs and compiles vaultwarden from source.
#
# @api private
#
class vaultwarden::install {
  assert_private()

  $vw_user             = $vaultwarden::vw_user
  $vw_group            = $vaultwarden::vw_group
  $vw_path             = $vaultwarden::vw_path
  $data_dir            = $vaultwarden::data_dir
  $vw_version          = $vaultwarden::vw_version
  $db_backend          = $vaultwarden::db_backend
  $download_url        = $vaultwarden::download_url
  $manage_dependencies = $vaultwarden::manage_dependencies
  $purge_distro_rustup = $vaultwarden::purge_distro_rustup
  $ensure              = $vaultwarden::ensure

  $_src_dir           = "${vw_path}/vaultwarden-${vw_version}"
  $_tarball           = "${vw_path}/vaultwarden-${vw_version}.tar.gz"
  $_real_download_url = "${download_url}${vw_version}.tar.gz"

  if $ensure == 'present' {
    $_db_build_deps = $db_backend ? {
      'sqlite'     => [],
      'mysql'      => ['libmariadb-dev'],
      'postgresql' => ['libpq-dev'],
    }
    $_db_runtime_deps = $db_backend ? {
      'sqlite'     => [],
      'mysql'      => ['libmariadb3'],
      'postgresql' => ['libpq5'],
    }

    group { $vw_group:
      ensure => 'present',
    }

    user { $vw_user:
      ensure     => 'present',
      gid        => $vw_group,
      system     => true,
      managehome => true,
      shell      => '/usr/sbin/nologin',
      comment    => 'vaultwarden app user',
      require    => Group[$vw_group],
    }

    if $manage_dependencies {
      $_build_deps = ['build-essential', 'clang', 'git', 'libssl-dev', 'pkg-config', 'zlib1g-dev'] + $_db_build_deps
      $_runtime_deps = ['curl', 'ca-certificates', 'openssl'] + $_db_runtime_deps

      # ensure_packages: these are widely shared packages, a plain package
      # declaration would conflict with profiles managing them too.
      stdlib::ensure_packages($_build_deps, { 'before' => Exec['compile vaultwarden'] })
      stdlib::ensure_packages($_runtime_deps)

      if $purge_distro_rustup {
        package { 'rustup':
          ensure => 'absent',
          before => Rustup[$vw_user],
        }
      }
    }

    # purge_targets must stay false: with no explicit targets it would remove the
    # host target's std component, breaking compilation ("can't find crate for std").
    rustup { $vw_user:
      toolchains        => ['stable'],
      default_toolchain => 'stable',
      purge_toolchains  => true,
      purge_targets     => false,
      require           => User[$vw_user],
    }

    file { $vw_path:
      ensure => 'directory',
      owner  => 'root',
      group  => 0,
      mode   => '0755',
    }

    archive { $_tarball:
      ensure          => 'present',
      source          => $_real_download_url,
      extract         => true,
      extract_path    => $vw_path,
      creates         => $_src_dir,
      cleanup         => true,
      checksum_verify => false,
      require         => File[$vw_path],
    }

    file { $_src_dir:
      ensure  => 'directory',
      owner   => $vw_user,
      group   => $vw_group,
      mode    => '0755',
      require => [Archive[$_tarball], User[$vw_user], Group[$vw_group]],
    }

    exec { 'compile vaultwarden':
      command     => "cargo +stable build --release --features ${db_backend}",
      user        => $vw_user,
      path        => ["/home/${vw_user}/.cargo/bin", '/usr/bin', '/bin'],
      environment => [
        "CARGO_HOME=/home/${vw_user}/.cargo",
        "RUSTUP_HOME=/home/${vw_user}/.rustup",
        'DEBIAN_FRONTEND=noninteractive',
      ],
      cwd         => $_src_dir,
      creates     => "${_src_dir}/target/release/vaultwarden",
      timeout     => 0,
      require     => [File[$_src_dir], Rustup[$vw_user]],
    }

    file { $data_dir:
      ensure  => 'directory',
      owner   => $vw_user,
      group   => $vw_group,
      mode    => '0750',
      require => [Exec['compile vaultwarden'], User[$vw_user], Group[$vw_group]],
    }

    file { '/etc/vaultwarden':
      ensure  => 'directory',
      owner   => 'root',
      group   => $vw_group,
      mode    => '0750',
      require => Group[$vw_group],
    }
  } else {
    # Removal. $data_dir (database, attachments, ...) is deliberately kept,
    # and installed packages stay: they do not belong to this module alone.
    file { $vw_path:
      ensure => 'absent',
      force  => true,
    }

    file { '/etc/vaultwarden':
      ensure => 'absent',
      force  => true,
    }

    # The file logrotate::rule['vaultwarden'] renders when file logging is
    # enabled. Log files themselves are kept, like the data directory.
    file { '/etc/logrotate.d/vaultwarden':
      ensure => 'absent',
    }

    # managehome also removes /home/$vw_user (cargo caches, rust toolchains)
    user { $vw_user:
      ensure     => 'absent',
      managehome => true,
    }

    group { $vw_group:
      ensure  => 'absent',
      require => User[$vw_user],
    }
  }
}
