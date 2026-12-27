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
          before => Exec['install rust toolchain'],
        }
      }
    }

    # Official rustup installer, verified against its published sha256. It runs
    # once (creates), so nodes whose toolchain already exists are left untouched.
    $_cargo_home   = "/home/${vw_user}/.cargo"
    $_rustup_init  = "/home/${vw_user}/rustup-init"
    $_rustup_url   = "https://static.rust-lang.org/rustup/dist/${facts['os']['hardware']}-unknown-linux-gnu/rustup-init"
    $_rust_env     = [
      "CARGO_HOME=${_cargo_home}",
      "RUSTUP_HOME=/home/${vw_user}/.rustup",
    ]

    archive { $_rustup_init:
      ensure        => 'present',
      source        => $_rustup_url,
      checksum_url  => "${_rustup_url}.sha256",
      checksum_type => 'sha256',
      creates       => "${_cargo_home}/bin/cargo",
      require       => User[$vw_user],
    }

    # archive cannot set a mode; no ensure, so nothing is created once the
    # installer has been removed
    file { $_rustup_init:
      mode    => '0755',
      require => Archive[$_rustup_init],
    }

    exec { 'install rust toolchain':
      command     => "${_rustup_init} -y --profile minimal --default-toolchain stable --no-modify-path && rm -f ${_rustup_init}",
      provider    => 'shell',
      user        => $vw_user,
      environment => $_rust_env,
      creates     => "${_cargo_home}/bin/cargo",
      timeout     => 1800,
      require     => File[$_rustup_init],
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
      path        => ["${_cargo_home}/bin", '/usr/bin', '/bin'],
      environment => $_rust_env + ['DEBIAN_FRONTEND=noninteractive'],
      cwd         => $_src_dir,
      creates     => "${_src_dir}/target/release/vaultwarden",
      timeout     => 0,
      require     => [File[$_src_dir], Exec['install rust toolchain']],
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
