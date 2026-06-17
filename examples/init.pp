# Minimal vaultwarden deployment: sqlite backend, no external services.
# The instance listens on 127.0.0.1:8080 and expects a TLS reverse proxy
# in front of it (see examples/full.pp and the README).
#
# Run it with:
#   puppet apply --modulepath spec/fixtures/modules examples/init.pp
class { 'vaultwarden':
  domain     => "https://${facts['networking']['fqdn']}",
  db_backend => 'sqlite',
}
