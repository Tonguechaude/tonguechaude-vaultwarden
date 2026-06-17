# Complete vaultwarden deployment:
#   - PostgreSQL backend, server managed by this module
#   - /admin panel enabled, public signups disabled
#   - SMTP configured
#   - file logging with rotation
#
# Secrets are inline placeholders so the example stays self-contained.
# In real life pull them from an encrypted backend (hiera-eyaml) instead,
# and prefer an Argon2 hash for admin_token:
#   vaultwarden hash --preset owasp
#
# Run it with:
#   puppet apply --modulepath spec/fixtures/modules examples/full.pp

$server_name = $facts['networking']['fqdn']
$cert_dir    = '/etc/ssl/vaultwarden'
$cert        = "${cert_dir}/cert.pem"
$key         = "${cert_dir}/key.pem"

class { 'vaultwarden':
  domain          => "https://${server_name}",
  db_backend      => 'postgresql',
  manage_db       => true,
  db_password     => Sensitive('changeme-db-password'),
  admin_token     => Sensitive('changeme-admin-token'),
  signups_allowed => false,
  mail_ensure     => 'present',
  smtp_host       => 'smtp.example.com',
  smtp_from       => "vault@${server_name}",
  smtp_username   => "vault@${server_name}",
  smtp_password   => Sensitive('changeme-smtp-password'),
  log_file        => '/var/log/vaultwarden/vaultwarden.log',
  log_level       => 'info',
}
