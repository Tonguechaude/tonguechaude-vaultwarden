# frozen_string_literal: true

require 'voxpupuli/acceptance/spec_helper_acceptance'

configure_beaker(modules: :fixtures)

RSpec.configure do |c|
  c.before(:suite) do
    # The web-vault requires a secure context (HTTPS) in the browser and
    # vaultwarden itself expects to live behind a TLS reverse proxy, so the
    # test environment provides one: Apache (puppetlabs-apache, pulled in via
    # .fixtures.yml) terminating TLS with a self-signed certificate and
    # proxying to vaultwarden on 127.0.0.1:8080.
    #
    # This setup is test-only and is applied once, before the suite. It is
    # intentionally NOT part of the vaultwarden module: in production the
    # reverse proxy belongs to the profile, not to this module.
    pp = <<~PUPPET
      $cert_dir = '/etc/ssl/vaultwarden'

      package { 'openssl':
        ensure => 'present',
      }

      file { $cert_dir:
        ensure => 'directory',
        owner  => 'root',
        group  => 'root',
        mode   => '0755',
      }

      exec { 'generate vaultwarden test certificate':
        command => "openssl req -x509 -newkey rsa:2048 -keyout ${cert_dir}/key.pem -out ${cert_dir}/cert.pem -days 365 -nodes -subj '/CN=localhost' -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1'",
        path    => ['/usr/bin', '/bin'],
        creates => ["${cert_dir}/cert.pem", "${cert_dir}/key.pem"],
        require => [File[$cert_dir], Package['openssl']],
        before  => Class['apache::service'],
      }

      class { 'apache':
        default_vhost     => false,
        default_ssl_vhost => false,
      }

      include apache::mod::proxy
      include apache::mod::proxy_http
      include apache::mod::proxy_wstunnel
      include apache::mod::headers

      apache::vhost { 'vaultwarden-proxy':
        servername          => 'localhost',
        port                => 443,
        docroot             => false,
        manage_docroot      => false,
        ssl                 => true,
        ssl_cert            => "${cert_dir}/cert.pem",
        ssl_key             => "${cert_dir}/key.pem",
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
    PUPPET

    apply_manifest_on(hosts, pp, catch_failures: true)
  end
end

POSTGRESQL_GLOBALS_PIN = <<~PUPPET
  if $facts['os']['release']['major'] == '26.04' {
    class { 'postgresql::globals':
      manage_package_repo => false,
      version             => '18',
    }
  }
PUPPET

Dir['./spec/support/acceptance/**/*.rb'].sort.each { |f| require f }
