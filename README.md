# tonguechaude-vaultwarden

Installs and configures a [Vaultwarden](https://github.com/dani-garcia/vaultwarden)
server (an alternative server implementation of the Bitwarden Client API),
compiled from source, with the prebuilt web-vault frontend.

## Table of Contents

1. [Description](#description)
1. [Setup](#setup)
    * [What tonguechaude-vaultwarden affects](#what-tonguechaude-vaultwarden-affects)
    * [Setup requirements](#setup-requirements)
    * [Beginning with tonguechaude-vaultwarden](#beginning-with-tonguechaude-vaultwarden)
1. [Usage](#usage)
    * [Full example](#full-example)
    * [Putting a TLS reverse proxy in front](#putting-a-tls-reverse-proxy-in-front)
    * [File logging and rotation](#file-logging-and-rotation)
    * [Removing vaultwarden](#removing-vaultwarden)
1. [Reference](#reference)
1. [Limitations](#limitations)
1. [Development](#development)

## Description

This module:

* downloads a vaultwarden release tarball and **compiles it from source** on
  the node (with a per-user Rust toolchain managed by
  [dp/rustup](https://forge.puppet.com/modules/dp/rustup)), with the database
  backend of your choice: `postgresql`, `mysql` or `sqlite`;
* installs the matching prebuilt
  [web-vault](https://github.com/dani-garcia/bw_web_builds) frontend;
* renders `/etc/vaultwarden/vaultwarden.env` and manages a hardened systemd
  service running as a dedicated `vaultwarden` system user;
* can optionally set up the database server (`manage_db`), configure SMTP,
  enable file logging with log rotation, and expose the `/admin` panel.

It deliberately does **not** manage the TLS reverse proxy, certificates or
firewall: those belong to your profile (see
[the example below](#putting-a-tls-reverse-proxy-in-front)).

## Setup

### What tonguechaude-vaultwarden affects

* a `vaultwarden` system user and group (with a home directory holding the
  Rust toolchain and cargo caches);
* `$vw_path` (default `/opt/vaultwarden`): sources and build artifacts;
* `$data_dir` (default `/var/lib/vaultwarden`): database (sqlite), attachments,
  icon cache and the web-vault;
* `/etc/vaultwarden/vaultwarden.env` (mode `0640`, contains secrets) and the
  `vaultwarden.service` systemd unit;
* build and runtime packages (`build-essential`, `clang`, `git`, `libssl-dev`,
  `curl`, ... declared with `stdlib::ensure_packages` so they can coexist with
  your profiles). **The distribution `rustup` package is removed by default**
  because it conflicts with the per-user toolchains; set
  `purge_distro_rustup => false` to keep it (compilation will then likely fail);
* with `manage_db => true`: the whole PostgreSQL/MySQL server (default
  settings) plus the vaultwarden database and role;
* with `log_file` set: a dedicated log directory and a `logrotate::rule`.

The first Puppet run downloads a Rust toolchain and compiles vaultwarden:
expect it to take **around ten minutes** and to install a full build
toolchain on the node. Subsequent runs are no-ops.

### Setup requirements

* Ubuntu 24.04 or 26.04 with OpenVox 7 or 8;
* hard dependencies: `puppetlabs/stdlib`, `puppet/archive`, `dp/rustup`,
  `puppet/systemd`, `puppet/logrotate`;
* soft dependencies (only needed with `manage_db => true`):
  `puppetlabs/postgresql` or `puppetlabs/mysql`. On an OS release newer than
  what `puppetlabs/postgresql` recognizes (e.g. Ubuntu 26.04 at the time of
  writing), it cannot auto-detect a default PostgreSQL version and fails
  with "No preferred version defined or automatically detected." Pin it
  yourself:
  ```puppet
  class { 'postgresql::globals':
    manage_package_repo => false,
    version             => '18', # whatever your distro packages
  }
  ```

### Beginning with tonguechaude-vaultwarden

Smallest useful deployment (sqlite backend, no external services):

```puppet
class { 'vaultwarden':
  domain     => 'https://vault.example.com',
  db_backend => 'sqlite',
}
```

`domain` must be the public **HTTPS** URL served by your reverse proxy;
without it TOTP and WebAuthn/passkeys will not work.

## Usage

### Full example

PostgreSQL (server managed by this module), admin panel, SMTP and file
logging:

```puppet
class { 'vaultwarden':
  domain          => 'https://vault.example.com',
  db_backend      => 'postgresql',
  manage_db       => true,
  db_password     => Sensitive(lookup('vaultwarden::db_password')),
  admin_token     => Sensitive(lookup('vaultwarden::admin_token')),
  signups_allowed => false,
  mail_ensure     => 'present',
  smtp_host       => 'smtp.example.com',
  smtp_from       => 'vault@example.com',
  smtp_username   => 'vault@example.com',
  smtp_password   => Sensitive(lookup('vaultwarden::smtp_password')),
  log_file        => '/var/log/vaultwarden/vaultwarden.log',
}
```

For `admin_token`, prefer a pre-generated Argon2 hash over a plain token:
`vaultwarden hash --preset owasp`.

### Putting a TLS reverse proxy in front

Vaultwarden binds to `127.0.0.1:8080` by default and expects to live behind a
TLS-terminating reverse proxy on the same host (set `vw_address => '0.0.0.0'`
if the proxy runs elsewhere). Example with
[puppetlabs/apache](https://forge.puppet.com/modules/puppetlabs/apache) —
this is the exact setup used by this module's acceptance tests:

```puppet
class { 'apache':
  default_vhost     => false,
  default_ssl_vhost => false,
}

include apache::mod::proxy
include apache::mod::proxy_http
include apache::mod::proxy_wstunnel
include apache::mod::headers

apache::vhost { 'vaultwarden-proxy':
  servername          => 'vault.example.com',
  port                => 443,
  docroot             => false,
  manage_docroot      => false,
  ssl                 => true,
  ssl_cert            => '/etc/ssl/certs/vault.example.com.pem',
  ssl_key             => '/etc/ssl/private/vault.example.com.key',
  proxy_preserve_host => true,
  request_headers     => ['set X-Forwarded-Proto "https"'],
  proxy_pass          => [
    {
      'path' => '/notifications/hub',
      'url'  => 'ws://127.0.0.1:8080/notifications/hub',
    },
    {
      'path'   => '/',
      'url'    => 'http://127.0.0.1:8080/',
      'params' => { 'Keepalive' => 'On', 'timeout' => '120' },
    },
  ],
}
```

The `ws://` rule keeps WebSocket notifications (live sync between clients)
working; `X-Forwarded-Proto` lets vaultwarden build correct HTTPS URLs.

### File logging and rotation

By default vaultwarden only logs to journald (which already rotates). Setting
`log_file` enables file logging in a dedicated directory managed by the
module, with a `logrotate::rule` (14 daily rotations, `copytruncate` — the
process keeps its file descriptor open and has no reopen signal):

```puppet
class { 'vaultwarden':
  # ...
  log_file            => '/var/log/vaultwarden/vaultwarden.log',
  log_level           => 'warn',
  logrotate_rotate    => 30,
  logrotate_frequency => 'weekly',
}
```

Set `manage_logrotate => false` to declare the rotation policy yourself.

### Removing vaultwarden

```puppet
class { 'vaultwarden':
  ensure => 'absent',
}
```

This stops and removes the service, the systemd unit, `/etc/vaultwarden`, the
sources and the `vaultwarden` user/group. **The data directory
(`/var/lib/vaultwarden`) and log files are deliberately kept**: remove them
manually once you have a backup. Installed packages are also kept, as they do
not belong to this module alone.

## Reference

See [REFERENCE.md](REFERENCE.md) for the full parameter documentation
(generated with puppet-strings).

## Limitations

* **Only Ubuntu 24.04 and 26.04 are supported and tested.**
* Vaultwarden is **compiled from source on the node**: long first run, build
  toolchain installed on the server. If you want prebuilt binaries or
  containers, this module is not the right tool.
* Downloaded archives (vaultwarden sources, web-vault) are fetched over HTTPS
  from GitHub but **without checksum pinning** yet.
* Secrets (database password, admin token, SMTP password) end up in
  `/etc/vaultwarden/vaultwarden.env` (root:vaultwarden, `0640`) and transit
  through the catalog: store them encrypted on the Puppet side (hiera-eyaml)
  and prefer an Argon2 hash for `admin_token`.
* The `mysql` backend compiles and is unit-tested, but acceptance tests
  currently only cover `postgresql`.

## Development

Pull requests are welcome on
[GitLab](https://gitlab.com/Tonguechaude/tonguechaude-vaultwarden).
