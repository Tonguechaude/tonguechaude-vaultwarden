# @summary Validates SMTP configuration (config is rendered in the env template).
#
# @api private
#
class vaultwarden::mail {
  assert_private()

  unless $vaultwarden::smtp_host {
    fail('vaultwarden: $smtp_host is required when $mail_ensure is present')
  }
  unless $vaultwarden::smtp_from {
    fail('vaultwarden: $smtp_from is required when $mail_ensure is present')
  }
}
