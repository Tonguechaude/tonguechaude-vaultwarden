# Changelog

All notable changes to this project will be documented in this file.

## Release 0.2.1 (2026-08-03)
* fix: metadata module name #4
* fix: replicate symlink system for webvault + fix psql errors version #5

## Release 0.2.0 (2026-07-27)
* feat: prepare module for release #2


## Release 0.1.0 (2026-07-04)

Initial release.

**Features**

* Compile vaultwarden from a pinned release tarball (default 1.36.0) with the
  database backend of your choice: `postgresql`, `mysql` or `sqlite`
  (per-user Rust toolchain via dp/rustup, no system-wide toolchain).
* Install the matching prebuilt web-vault frontend (bw_web_builds).
* Render `/etc/vaultwarden/vaultwarden.env` (secrets typed `Sensitive`,
  `DATABASE_URL` userinfo percent-encoded via the bundled
  `vaultwarden::url_encode()` function) and manage a hardened systemd unit
  (`ProtectSystem=strict`, `NoNewPrivileges`, dedicated system user).
* `manage_db`: optionally set up the PostgreSQL/MySQL server, database and
  role (soft dependency on puppetlabs/postgresql or puppetlabs/mysql).
* SMTP configuration (`mail_ensure` + `smtp_*` parameters); when disabled,
  email-dependent features are explicitly turned off so the instance works
  without a mail server.
* Optional `/admin` panel via `admin_token` (plain or Argon2 hash).
* Optional file logging (`log_file`, `log_level`) with logrotate policy
  (puppet/logrotate, `copytruncate`, rotation count/frequency parameters).
* `ensure => absent`: stops and removes the service, unit file, configuration,
  sources and user/group; deliberately keeps the data directory and logs.
* Shared packages declared with `stdlib::ensure_packages` to coexist with
  profiles; the module only manages its own dedicated directories.
* Acceptance-tested on Ubuntu 24.04 behind an Apache TLS reverse proxy
  (websocket notifications included); an equivalent production proxy example
  is provided in the README.

**Bugfixes**

* Free-form secrets (`admin_token`, `smtp_password`) are now quoted and
  escaped for systemd `EnvironmentFile` semantics: raw values containing
  backslashes or double quotes were silently mangled before reaching
  vaultwarden (e.g. SMTP auth failing with 535 despite correct credentials).

**Known Issues**

* Downloaded archives (vaultwarden sources, web-vault) are not
  checksum-pinned yet.
* Acceptance tests only cover the `postgresql` backend; `mysql` is
  unit-tested only.
* Only Ubuntu 24.04 is tested.
